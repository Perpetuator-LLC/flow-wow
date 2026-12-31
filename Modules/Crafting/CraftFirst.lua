-------------------------------------------------------------------------------
-- Flow - Crafting/CraftFirst.lua
-- Can it be made now, and if not, what comes first: one answer and one way to say it (26.53.107).
--
-- "Flow's telling me to cook 3 goblin deviled clams, but they're in my bank. But most of my quests are telling me go down to
-- Booty Bay, so it should just tell me to go to Booty Bay, get them out of the bank, and then do it."
--
-- Everything that names a craft (the professions line and its drawer, the arrow, the minimap, Flow's buttons, the
-- profession window) asks here, for every profession:
--   CF.Now(g)     how many can be made from your bags this moment (nil: Flow can't tell what it takes)
--   CF.Text(g)    a step's words: its own while it can be made, else what comes first:
--                 "Bank in Booty Bay: take out 3 Tangy Clam Meat, then cook 3 Goblin Deviled Clams"
-- The bank step itself (CraftBank.lua) is said by the same CF.BankWords.
-------------------------------------------------------------------------------

local _, ns = ...
local CF = {}
ns.craftFirst = CF

CF.TOWN = 400    -- yards: an inn this near names the town a bank is in
CF.NAMED = 2     -- things to take out, and crafts, that are named; the rest is counted

-------------------------------------------------------------------------------
-- The answer (pure)
-------------------------------------------------------------------------------
-- How many the step makes.
function CF.Count(g) return math.max(1, tonumber(g.makeCount) or tonumber(g.planned) or 1) end

-- g: a craft step (reagents, makeCount); bagsOf / bankOf(id) -> count
-- -> nil: not a craft whose materials Flow knows; else { state, want, now, rows }
--   state  "now": your bags have it all; "bank": the bank has the rest; "get": something is still to be got
--   now    how many your bags make; rows: CraftBank.lua's CB.Takes ({ id, need, bags, bank, short })
function CF.Of(g, bagsOf, bankOf)
    if type(g) ~= "table" or g.kind ~= "craft" or type(g.reagents) ~= "table" or not next(g.reagents) then return nil end
    local want, now, short = CF.Count(g), nil, false
    local rows, banked = ns.craftBank.Takes(g, ns.craftBank.Stock(bagsOf, bankOf))
    if #rows == 0 then return nil end
    for _, r in ipairs(rows) do
        local can = math.floor(r.bags / (r.need / want) + 1e-9)
        now = now and math.min(now, can) or can
        short = short or r.short > 0
    end
    return { state = now >= want and "now" or short and "get" or banked and "bank" or "get", want = want, now = now, rows = rows }
end

-------------------------------------------------------------------------------
-- The words (pure)
-------------------------------------------------------------------------------
-- "cook 3 Goblin Deviled Clams", "smelt 6 Copper", "make 4 Silk Bandage"
function CF.Do(g, n)
    n = n or CF.Count(g)
    local what = tostring(g.recipe or g.title or "it")
    local metal = what:match("^Smelt (.+)$")
    if metal then return string.format("smelt %d %s", n, metal) end
    return string.format("%s %d %s", g.station == "fire" and "cook" or "make", n, what)
end
-- "a", "a and b", "a, b and 2 more"
local function list(parts)
    if #parts <= CF.NAMED then return table.concat(parts, " and ") end
    return table.concat(parts, ", ", 1, CF.NAMED) .. string.format(" and %d more", #parts - CF.NAMED)
end
-- town: where the bank is (nil: not known); things: { "3 Tangy Clam Meat" }; dos: { "cook 3 Goblin Deviled Clams" }
function CF.BankWords(town, things, dos)
    -- (One verb for several in a row: "cook 3 of this and 32 of that".)
    local short, last = {}, nil
    for i, d in ipairs(dos) do
        local verb, rest = d:match("^(%a+) (.+)$")
        short[i] = verb and verb == last and rest or d
        last = verb
    end
    dos = short
    return string.format("Bank%s: take out %s", town and (" in " .. town) or "", list(things)) .. (#dos > 0 and (", then " .. list(dos)) or "")
end
-- What's said of a craft that can't be made yet. st: CF.Of's; nameOf(id) -> name
function CF.FirstWords(g, st, town, nameOf)
    local bank, get = {}, {}
    for _, r in ipairs(st.rows) do
        if r.bank > 0 then bank[#bank + 1] = string.format("%d %s", r.bank, nameOf(r.id)) end
        if r.short > 0 then get[#get + 1] = string.format("%d %s", r.short, nameOf(r.id)) end
    end
    if #get > 0 then return string.format("Get %s first, then %s", list(get), CF.Do(g, st.want)) end
    return CF.BankWords(town, bank, { CF.Do(g, st.want) })
end

-------------------------------------------------------------------------------
-- Now
-------------------------------------------------------------------------------
function CF.Look(g)
    local CB = ns.craftBank
    local ok, st = pcall(CF.Of, g, CB.BagsOf, CB.BankOf)
    return ok and st or nil
end
function CF.Now(g)
    local st = CF.Look(g)
    return st and st.now or nil
end
-- Pure: are its own words right? st: CF.Of's. With nothing to wait for it could be made as the steps were gathered, so what
-- your bags lack now you've just made it of: the next look counts anew, and the line doesn't jump at every dish.
function CF.OwnWords(g, st)
    if not st or st.state == "now" or #(g.deps or {}) == 0 and not g.blockedBy then return true end
    if st.now == 0 then return false end
    for _, d in ipairs(g.deps or {}) do if d == ns.craftBank.ALL then return false end end
    return true
end
-- What a step says, in every place that names it.
function CF.Text(g)
    if type(g) ~= "table" then return nil end
    local own = g.text or g.title
    if g.kind ~= "craft" or ns.Paused() then return own end   -- (in a dungeon nothing is counted)
    local st = CF.Look(g)
    if CF.OwnWords(g, st) then return own end
    return CF.FirstWords(g, st, ns.craftBank.town, ns.craftBank.ItemName)
end

-- The town a spot is in, by the inn beside it, else the city or zone it's in (nil: not known).
function CF.TownAt(pt)
    local N = ns.nav
    if not pt then return nil end
    local cont, wx, wy = pt.cont, pt.wx, pt.wy
    if not wx and pt.map and N.ToWorld then cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y) end
    local ok, town = pcall(ns.dungeons.TownNear, cont, wx, wy, CF.TOWN)
    if ok and town then return town end
    local zone = pt.map and (N.ZoneOf(pt.map) or pt.map)
    return zone and N.ZoneNameOf(zone) or nil
end

-- For the diagnostics: which craft each place names now, and what it waits for.
function CF.Lines()
    local out, N = {}, ns.nav
    local function add(where, g)
        if not g then return end
        local st = CF.Look(g)
        local what = "not a craft"
        if st then
            local bits = {}
            for _, r in ipairs(st.rows) do
                bits[#bits + 1] = string.format("%s: %d of %d in your bags, %d from your bank, %d short", ns.craftBank.ItemName(r.id), r.bags, r.need, r.bank, r.short)
            end
            what = string.format("%s, %d of %d now (%s)", ({ now = "can be made", bank = "the bank comes first", get = "something is still to be got" })[st.state],
                st.now, st.want, table.concat(bits, "; "))
        end
        out[#out + 1] = string.format("    %s: \"%s\" [%s]: %s", where, tostring(CF.Text(g)), tostring(g.key), what)
    end
    add("the arrow", N.current and N.current.goal)
    add("the professions' line", N.profChoice and N.profChoice.goal)
    for _, l in ipairs({ { "on the route", N:Goals() }, { "beside the route", N.profGoals } }) do
        for _, g in ipairs(l[2] or {}) do
            if g.kind == "craft" and #out < 14 then add(l[1], g) end
        end
    end
    if #out == 0 then out[1] = "    no craft is named anywhere now" end
    return out
end
