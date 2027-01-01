-------------------------------------------------------------------------------
-- Flow - Gear/KeepSets.lua
-- "Keep set for": a tick for each of your specs, under your bags
-- (0.35.342).
--
-- "At the top of my bag it should have check marks ... let me check if I
-- should keep the gear set for tanking, for feral, or for resto. If I uncheck
-- them, just sell those items that I don't need because I'm not keeping that
-- set. And if those are checked, it should build those into the gear sets
-- that are built into the game itself."
--
--   * A spec that's ticked: gear that's better for it than what its set has
--     is kept ("better for Tank"), and so is what's in its set.
--   * A spec that isn't: neither is a reason to keep anything, so that gear
--     goes by the usual rules (sold, auctioned or disenchanted), unless
--     another ticked spec wants it. The spec you level as is always kept.
--   * "Build sets" (and ticking a spec that has no set yet) makes the game's
--     own equipment sets, one a ticked spec, named after the spec. The game
--     can only save a set from what you're wearing, so Flow puts the spec's
--     set on, then what's better for it from your bags, saves it, and puts
--     your own gear back on (SetBuild.lua). Out of a fight only.
--
-- The choice is per character (ns.db.gear.keepSet). Before 0.35.342 there
-- was one switch for all other specs (/flow gear offspec): a spec you haven't
-- ticked or unticked still goes by it.
--
-- (26.53.181) These ticks are the one place for the choice: "perhaps we just show the ones the user selects?"
-- What's ticked is what's kept, what has an icon under a piece of gear, and what an upgrade is looked for
-- (K.CountRoles). And the ticks can be dragged: "if the user is a main focus of tank, then they can prioritize that in
-- some way? perhaps we allow ordering them". The order says whose upgrade is picked first, nothing else.
-------------------------------------------------------------------------------

local _, ns = ...
local G = ns.gear
local K = {}
ns.keepSets = K

-- Under the bag window, below its money line (0.35.349: "move it to be below
-- the bag instead of on top where the Flow Banker tab is ... right below
-- where it shows my money"). It was above the top edge, over Flow's tabs.
K.Y = -2            -- the row hangs this far under the bag's bottom edge
K.STEP = 0.4        -- seconds between two pieces going on
K.SETTLE = 1.2      -- and after the last one, before the set is saved
K.MIN_DIFF = ns.UPGRADE_STEP    -- "better" (as the keep rules have it)
K.autoBuild = true  -- ticking a spec with no set builds it (the tests turn this off)

-------------------------------------------------------------------------------
-- The ticks
-------------------------------------------------------------------------------

-- Pure: is this spec's gear kept? saved: your ticks ({ [role] = bool });
-- offspec: the old switch for every other spec; main: the spec you level as.
-- (26.53.179: a class's second kind of damage only once you ticked it. A druid who never thought of Balance keeps no gear for it.)
-- known == false (26.53.181): your class has no such spec, nor have you a set for it: only when you ticked it.
function K.Kept(role, saved, offspec, main, known)
    if role == main then return true end
    local v = saved and saved[role]
    if v ~= nil then return v and true or false end
    if ns.roles.Second(role) or known == false then return false end
    return offspec ~= false
end
-- Does your class have this spec, or you a set for it all the same (a hunter's own "Tank" set)?
local function known(role)
    local d = ns:ClassData()
    return not (d and d.specs) or d.specs[role] ~= nil or (G.sets ~= nil and G.sets:Has(role))
end
function K.Keeps(role)
    local g = ns.db and ns.db.gear or {}
    return K.Kept(role, g.keepSet, g.keepOffspec, ns:LevelingRole(), known(role))
end
-- A spec's name in a few letters: "Bear" of "Feral (Bear)".
function K.Short(role) return ns.dungeonBosses.ShortName(role) end

-------------------------------------------------------------------------------
-- The order of the ticks (26.53.181). Kept for each character as SetOrder.lua keeps the sets' (its rules, a list of its
-- own: a spec needn't have a set). Nothing placed: the spec you play first, then whichever gains most.
-------------------------------------------------------------------------------
ns:PerCharacter("gear.specOrder")

-- Pure: the specs with a tick, as the ticks stand. all: your class's roles; has(role): is it one of yours; order: what you placed
function K.RowOf(all, has, order)
    local row, full, seen = {}, {}, {}
    for _, r in ipairs(all) do if has(r) then row[#row + 1] = r end end
    if not order then return row end
    for _, list in ipairs({ order, all }) do
        for _, r in ipairs(list) do if not seen[r] then seen[r] = true; full[#full + 1] = r end end
    end
    return ns.setOrder.Sort(row, full)
end
function K.Order()
    local o = ns.db and ns.db.gear and ns.db.gear.specOrder
    return type(o) == "table" and #o > 0 and o or nil
end
function K.Row()
    local saved = ns.db and ns.db.gear and ns.db.gear.keepSet or {}
    return K.RowOf(ns.roles.Mine(), function(r) return known(r) or saved[r] == true end, K.Order())
end
-- Pure: the roles of a list that are kept. keeps(role) -> bool.
function K.KeptOf(roles, keeps)
    local out = {}
    for _, r in ipairs(roles or {}) do if keeps(r) then out[#out + 1] = r end end
    return out
end

-- (26.52.123) The specs an upgrade counts for: the one you level as, first, then every other you keep a set for. "I
-- noticed that I had a bear upgrade, but it didn't take that item ... I think we should consider it an upgrade if
-- it's an upgrade to any one of my sets." Asked wherever Flow says "that's an upgrade": quest rewards, loot rolls,
-- vendors, what you can make, weapon skills to train, a dungeon's drops. Not where it means "put it on now": that goes
-- by the spec you play. (26.53.181) It's every ticked one: until then a spec you had neither ticked nor unticked was
-- shown as ticked and its gear was kept, but an upgrade for it counted only once it had a saved set.
-- Pure. row: the specs with a tick, as they stand; keeps(role) -> ticked; placed: you put them in order yourself
--   -> the roles, the first to look for an upgrade for first. main: the one you play; placed; row: the same as the ticks stand
function K.Counting(main, row, keeps, placed)
    local out, found = { main = main, placed = placed and true or nil, row = {} }, false
    for _, r in ipairs(row) do
        if r == main or keeps(r) then out.row[#out.row + 1] = r; found = found or r == main end
    end
    if not found then table.insert(out.row, 1, main) end
    if not placed then out[1] = main end
    for _, r in ipairs(out.row) do if placed or r ~= main then out[#out + 1] = r end end
    return out
end
-- Asked for every thing in your bags: made once a frame (ns.roles.Forget: a tick, your role or the order changed just now).
local counted, countedAt, countedGen
function K.CountRoles()
    local now, gen = GetTime(), ns.roles.gen
    if counted and countedAt == now and countedGen == gen and not ns.roles.aside then return counted end
    counted, countedAt, countedGen = K.Counting(ns:LevelingRole() or "dps", K.Row(), K.Keeps, K.Order() ~= nil), now, gen
    return counted
end
-- Pure: the spec a piece is an upgrade for: the first of the roles when it's one for it, else the one of the others that
-- gains most; or, when you placed them yourself, the first in your order that it's an upgrade for. The gains may be held
-- against each other: every spec's weights count its own main stat as 1.
--   diffs: G:Compare's; roles: K.CountRoles', or one role -> role, gain (nil: an upgrade for none)
function K.BestGain(diffs, roles)
    if type(roles) == "string" then roles = { roles } end
    local best
    for i, r in ipairs(roles or {}) do
        local d = diffs and diffs[r]
        if d and ns.SpecTrend(d) == "up" then
            if i == 1 or roles.placed then return r, d end
            if not best or d > diffs[best] then best = r end
        end
    end
    return best, best and diffs[best]
end
-- Pure: "" for the spec you play, " for Feral (Bear)" for another you keep a set for.
function K.ForText(role, roles)
    if not role or role == (type(roles) == "table" and (roles.main or roles[1]) or roles) then return "" end
    return " for " .. tostring(ns:RoleName(role))
end
-- Pure: why that spec's upgrade is the one picked, to go after the gain: ", the spec you play", " (you put Bear first)",
-- " (nothing for Cat)" when the one that goes first has none.
function K.PickWhy(role, roles)
    local first = type(roles) == "table" and roles[1] or roles
    if role ~= first then return string.format(" (nothing for %s)", K.Short(first)) end
    return type(roles) == "table" and roles.placed and string.format(" (you put %s first)", K.Short(first)) or ", the spec you play"
end
-- Pure: a gain said: "+6".
function K.Plus(gain) return string.format("+%d", math.floor((gain or 0) + 0.5)) end
-- Pure: "your sets", or the one spec: nothing was an upgrade for...
function K.NoneText(roles)
    return "no upgrade for " .. (type(roles) == "table" and #roles > 1 and "your sets" or K.Short(type(roles) == "table" and roles[1] or roles))
end

-- (26.52.121) Why gear that none of your kept specs wants goes, when a spec you don't keep would want it. "Not better
-- than your gear for any role" was said of an Inventor's League Ring out of the saved Restoration set, unticked.
K.TICK_WORDS = "\"Keep set for\" on your bags"
-- Pure: sets: the unkept specs whose set it's in; better: those it's better for; others: your
-- sets that are no spec's, so have no tick (names) -> the words, or nil
function K.NotKeptText(sets, better, others)
    if #(sets or {}) > 0 then
        return string.format("in your %s set, which you don't keep (%s)", table.concat(sets, " / "), K.TICK_WORDS)
    elseif #(others or {}) > 0 then
        return string.format("in your %s set, which Flow doesn't keep gear for", table.concat(others, " / "))
    elseif #(better or {}) > 0 then
        return string.format("better only for %s, which you don't keep gear for (%s)", table.concat(better, " / "), K.TICK_WORDS)
    end
    return nil
end
-- The same for an item. diffs: G:Compare's (nil: only its sets are looked at).
function K.NotKept(link, diffs)
    if not (link and G.sets) then return nil end
    local d = ns:ClassData()
    local sets, better = {}, {}
    for _, role in ipairs(G.sets:RolesContaining(link)) do
        if not K.Keeps(role) then sets[#sets + 1] = ns:RoleName(role) end
    end
    for _, role in ipairs(G.ROLES) do
        if d and d.specs and d.specs[role] and not K.Keeps(role) and (diffs and diffs[role] or 0) >= K.MIN_DIFF then
            better[#better + 1] = ns:RoleName(role)
        end
    end
    local SC, others = ns.setCopies, {}
    for _, name in ipairs(SC and SC.SetsOf(ns.db.gear and ns.db.gear.setCopies, tonumber(link:match("item:(%d+)"))) or {}) do
        local kept, role = K.SetKept(name)   -- (26.53.229: a fourth spec you've unticked is a spec too)
        if not role then others[#others + 1] = name
        elseif not kept and #sets == 0 then sets[1] = ns:RoleName(role) end
    end
    return K.NotKeptText(sets, better, others)
end

local function refreshed()
    ns.roles.Forget()
    if ns.disposition then ns.disposition:Invalidate() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    -- (A vendor's page or a quest's rewards, open beside your bags.)
    if MerchantFrame and MerchantFrame:IsShown() and ns.merchantMarks then ns.merchantMarks._update() end
    if QuestFrame and QuestFrame:IsShown() and ns.questRewards then ns.questRewards.Again("ticks") end
end

local function saveOrder(order, why)
    ns.db.gear.specOrder = order
    ns:Log("gear", "order of the specs: " .. (order and table.concat(order, ", ") or "the usual one") .. " (" .. why .. ")")
    refreshed()
    K:Refresh()
end
-- The tick at one place goes to another. -> true when it moved
function K.MoveTo(from, to)
    local order = ns.setOrder.Moved(K.Row(), from, to)
    if not order then return false end
    saveOrder(order, order[to] .. " to place " .. to)
    return true
end
function K.Move(role, by)
    local at = ns.setOrder.At(K.Row(), role)
    return at ~= nil and K.MoveTo(at, at + by)
end
function K.UsualOrder() saveOrder(nil, "put back") end

-- (26.53.229) The specs a game set is for, by its name: a fourth spec you've unticked too, whose set is no spec's otherwise.
function K.RolesOfSet(name)
    local out = {}
    for _, role in ipairs(G.ROLES) do
        local s = G.sets:GameSet(role)
        if s and s.name == name then out[#out + 1] = role end
    end
    if #out > 0 then return out end
    for _, role in ipairs(ns.roles.Mine()) do
        if (ns.db.gear.setRoles and ns.db.gear.setRoles[role] or K.SetName(ns:RoleName(role))) == name then out[#out + 1] = role end
    end
    return out
end
-- Does a game set count, for the marks on your bags and the row of set icons? "I would expect balance to not show at all unless
-- it's selected." One that's a spec's: while a spec it's for is ticked. Any other (Fishing, your own) always.
--   -> true or false; that spec (nil: no spec's) and its place among the ticks
function K.SetKept(name)
    local roles = K.RolesOfSet(name)
    if #roles == 0 then return true end
    for place, kept in ipairs(K.CountRoles().row) do
        for _, role in ipairs(roles) do if role == kept then return true, role, place end end
    end
    return false, roles[1]
end

-- (0.35.573) A spec's set that was deleted and Flow has a copy of: its name, or nil.
-- ("If they deleted it and it was checked, I'm not sure how we handle that.")
-- (26.53.229: not one Flow built for a tick and took out again with it: the next tick builds it anew.)
function K.DeletedCopy(role)
    local name = (ns.db.gear.setRoles and ns.db.gear.setRoles[role]) or K.SetName(ns:RoleName(role))
    local copies = ns.db.gear.setCopies
    local c = copies and copies[name]
    return (c and c.gone and not (c.off and not c.own)) and name or nil
end
-- Pure: a spec's set as the tick shows it: "set" (it has one), "deleted" (Flow has its
-- copy), "none". hasSet, deletedName: what's known.
function K.SetState(hasSet, deletedName)
    if hasSet then return "set" end
    if deletedName then return "deleted" end
    return "none"
end
-- Makes a spec's set where there's none: its deleted set back from Flow's copy when there
-- is one (the pieces you chose), else built from your bags. done(ok, text); o: K:Build's
function K:MakeSet(role, done, o)
    local name = K.DeletedCopy(role)
    if name and ns.setCopies and ns.setCopies.Restore then return ns.setCopies.Restore(name, done, o and o.finished) end
    return K:Build(role, done, o)
end
-- A tick was set or taken off. noBuild: don't make the game's set for it, nor take out the one Flow made (TickSets.lua).
function K:Tick(role, on, noBuild)
    ns.db.gear.keepSet = ns.db.gear.keepSet or {}
    ns.db.gear.keepSet[role] = on and true or false
    refreshed()
    K:Refresh()
    if ns.roles.Second(role) then G.sets:Refresh() end   -- (a set named for it counts from now on, or no longer)
    if ns.setIcons then ns.setIcons.Refresh() end        -- (its set's icon comes and goes with the tick)
    if ns.banker and ns.banker.GridAgain then ns.banker.GridAgain() end
    if not noBuild and K.autoBuild and G.sets:HasEquipmentManager() then ns.tickSets.Ticked(role, on) end
end

-------------------------------------------------------------------------------
-- The game's equipment sets
-------------------------------------------------------------------------------

-- Pure: the set's name (the game allows 16 letters).
function K.SetName(specName) return tostring(specName or "Flow"):sub(1, 16) end

-------------------------------------------------------------------------------
-- What a click on a spec's set puts on beside its pieces, and what stays (26.52.126)
--
-- "I'm clicking on my bear or cat equipment set button in my backpack from Flow, and I still see items that are
-- upgrades for that. So like cat, I would expect all my best cat gear to be put on, and it's not."
-- A ring worth 10g was better for both and held back, for Flow asks before it binds real gold: the bags called it an
-- upgrade, the click skipped it, and nothing said so. And one piece went on for each kind of thing: of two better
-- rings one, of a robe and a vest both, one after the other.
-- One list now, for the click, the icon's tooltip, the count in the diagnostics and the arrows in your bags:
--   K.Plan(role)  what goes on, each with its slot, and what's better and stays behind, each with why:
--     "ask" Flow asks you first (SellNotWear.lua), "slot" the set leaves that slot alone, "bank", "train" a weapon
--     skill, "level", "yours" you chose to sell it, "off" sets don't keep up (your setting: SetChange.lua says that one)
-------------------------------------------------------------------------------

-- Pure: fills the slots with the best there is, the biggest gain first, each held against what's there by then: so two
-- better rings both go on, a third must beat those, and of a robe and a vest only the better one goes.
--   cands: { { link, slots, ... } }; at: { [slot] = link } what's there now
--   judge(cand, linkOf) -> gain, slot, empty (it fills an empty slot), clears (a slot it empties: a two-hander's off hand)
--   -> the ones that go on (copies, with diff, slot, empty), the biggest gain first; and what's in each slot then
--   breathe: called before each look, for a plan made over frames (26.53.182)
function K.Fill(cands, at, judge, breathe)
    local now, picks, left, known = {}, {}, {}, {}
    for s, l in pairs(at or {}) do now[s] = l end
    for i, c in ipairs(cands or {}) do left[i] = c end
    local function linkOf(s) return now[s] end
    local function hand(s) return s == 16 or s == 17 end
    while true do
        local best, bestAt
        for i, c in ipairs(left) do
            local j = known[c]
            if not j then
                if breathe then breathe() end
                local diff, slot, empty, clears = judge(c, linkOf)
                j = { diff = diff or -1, slot = slot, empty = empty and true or false, clears = clears }
                known[c] = j
            end
            -- (empty: it would fill a slot the spec has nothing in, 0.35.388: a relic scores 0 and is still worth wearing.)
            if j.slot and (j.diff >= K.MIN_DIFF or (j.empty and j.diff >= 0)) then
                local b = best and known[best]
                if not b or j.diff > b.diff or (j.diff == b.diff and tostring(c.link) < tostring(best.link)) then best, bestAt = c, i end
            end
        end
        if not best then break end
        local j, p = known[best], {}
        for k, v in pairs(best) do p[k] = v end
        p.diff, p.slot, p.empty = j.diff, j.slot, j.empty
        table.remove(left, bestAt)
        now[j.slot], picks[j.slot] = best.link, p
        if j.clears then now[j.clears], picks[j.clears] = nil, nil end
        for _, c in ipairs(left) do
            for _, s in ipairs(c.slots or {}) do if s == j.slot or (hand(s) and hand(j.slot)) then known[c] = nil end end
        end
    end
    local out = {}
    for _, p in pairs(picks) do out[#out + 1] = p end
    table.sort(out, function(a, b)
        if a.diff ~= b.diff then return a.diff > b.diff end
        return tostring(a.link) < tostring(b.link)
    end)
    return out, now
end

-- Gear in your bank as Flow saw it last: links ({} when the bank was never open).
local bankOf, bankGear
function K.BankGear()
    local bank = ns.db.bank
    if bank == bankOf and bankGear then return bankGear end
    local out = {}
    for _, link in ipairs(bank and bank.gear or {}) do out[#out + 1] = link end
    bankOf, bankGear = bank, out
    return out
end

-- The judge for a spec: Flow's one comparison (G:RoleDiff), against what's in the slots by then.
local function describe(link) return G:Describe(link) end
local function judgeFor(role)
    return function(c, linkOf)
        local ok, diff = pcall(G.RoleDiff, G, c.item, role, c.scores, linkOf)
        if not ok then return nil end
        local slot = G:WeakerSlot(c.item, role, linkOf) or c.slots[1]
        local empty = G.EmptySlot(c.item, linkOf, describe) and true or false
        local clears
        if c.loc == "INVTYPE_2HWEAPON" then clears = 17
        elseif slot == 17 then
            local main = linkOf(16)
            local it = main and G:Describe(main)
            if it and it.equipLoc == "INVTYPE_2HWEAPON" then clears = 16 end
        end
        return diff, slot, empty, clears
    end
end

-- What a thing is and scores, worked out once a frame: the diagnostics ask for each set twice over.
-- seen: a list of its own, for a plan made over frames (26.53.182).
local weighed, weighedAt, weighedBy = {}, nil, nil
local function weigh(link, seen)
    if not seen and (weighedAt ~= GetTime() or weighedBy ~= G.Weigh) then weighed, weighedAt, weighedBy = {}, GetTime(), G.Weigh end
    local by = seen or weighed
    if by[link] == nil then
        local ok, g = pcall(G.Weigh, G, link)
        by[link] = ok and g or false
    end
    return by[link]
end

K.WHYS = { "ask", "slot", "bank", "train", "level", "yours" }   -- (the order they're said in)
-- -> { what goes on }, { what stays, each with why } : { link, id, loc, slot, diff, empty, bag, bagSlot, wornSlot, why, worth, level, skill }
--   opts: linkOf(slot) -> what's there (nil: the spec's set, else what you wear); skip(bag, slot) -> a thing that won't be
--   in your bags; worn: { { link, slot } } things that will be (SetChange.lua); onOnly: what stays isn't asked for;
--   pace (26.53.182): { breathe, seen } of a job over frames: it may rest before each thing, so never inside a pcall
function K.Plan(role, opts)
    local D, SN = ns.disposition, ns.sellNotWear
    if not (D and D.EachBagItem) then return {}, {} end
    opts = opts or {}
    local breathe, seen = opts.pace and opts.pace.breathe, opts.pace and opts.pace.seen
    local level = UnitLevel("player") or 1
    local gs = G.sets:GameSet(role)
    local ignored, inSet, own = gs and gs.ignored or {}, {}, {}
    for s, id in pairs(gs and gs.items or {}) do
        if type(id) == "number" and id > 1 then
            inSet[id] = true
            if not opts.linkOf and not ignored[s] then own[id] = (own[id] or 0) + 1 end
        end
    end
    -- (The set's own pieces, held against the set, are in it already: a ring of its own isn't one for its other finger.)
    for s = 1, next(own) and 19 or 0 do
        local id = G.IdOf(G.WornLink(s))
        if id and own[id] then own[id] = own[id] > 1 and own[id] - 1 or nil end
    end
    local free, held = {}, {}
    local function add(link, bag, bagSlot, wornSlot, banked)
        if breathe then breathe() end
        local g = weigh(link, seen)
        local item = g and g.item
        if not (item and item.slots and g.scores and (g.canUse or g.needsTraining)) then return end
        local c = { link = link, id = tonumber(tostring(link):match("item:(%d+)")), loc = item.equipLoc, scores = g.scores, item = item,
            slots = item.slots, bag = bag, bagSlot = bagSlot, wornSlot = wornSlot }
        if g.needsTraining then c.why, c.skill = "train", g.skill
        elseif (item.minLevel or 0) > level then c.why, c.level = "level", item.minLevel
        elseif bag and SN then c.why, c.worth = SN.NotToWear(bag, bagSlot, link) end   -- (26.52.76: one you sell, or Flow asks about first)
        if banked then
            if c.why then return end
            c.why = "bank"
        end
        -- (26.52.83: never in a slot the set leaves alone.)
        local open = {}
        for _, s in ipairs(item.slots) do if not ignored[s] then open[#open + 1] = s end end
        if #open == 0 then c.why = c.why or "slot"
        elseif #open < #item.slots then c.slots, c.item = open, setmetatable({ slots = open }, { __index = item }) end
        if not c.why then free[#free + 1] = c
        elseif not opts.onOnly then
            held[c.why] = held[c.why] or {}
            table.insert(held[c.why], c)
        end
    end
    D:EachBagItem(function(bag, slotNo, link)
        if opts.skip and opts.skip(bag, slotNo) then return end
        local id = next(own) and tonumber(tostring(link):match("item:(%d+)"))
        if id and own[id] then own[id] = own[id] > 1 and own[id] - 1 or nil return end
        add(link, bag, slotNo)
    end)
    for _, w in ipairs(opts.worn or {}) do add(w.link, nil, nil, w.slot) end
    if not opts.onOnly then
        for _, link in ipairs(K.BankGear()) do
            if not inSet[tonumber(tostring(link):match("item:(%d+)"))] then add(link, nil, nil, nil, true) end
        end
    end
    if #free == 0 and not next(held) then return {}, {} end
    local at, judge = {}, judgeFor(role)
    for s = 1, 19 do
        if breathe then breathe() end
        at[s] = (opts.linkOf or function(slot) return G:CompareLink(role, slot) end)(s)
    end
    local on, now = K.Fill(free, at, judge, breathe)
    local stay = {}
    for _, why in ipairs(K.WHYS) do
        for _, p in ipairs(held[why] and K.Fill(held[why], now, judge, breathe) or {}) do stay[#stay + 1] = p end
    end
    return on, stay
end
-- Only what goes on.
function K.Wants(role, opts)
    local o = { onOnly = true }
    for k, v in pairs(opts or {}) do o[k] = v end
    return (K.Plan(role, o))
end

-- What a click on a spec's set would put on beside its own pieces, and what would stay: the icon's own list
-- (SetChange.lua plays the click through). For a spec without a set in the game: against what you wear.
-- pace: K.Plan's, for who works it out over frames.
function K.View(role, pace)
    local gs = G.sets:GameSet(role)
    if not (gs and ns.setChange) then return K.Plan(role, pace and { pace = pace }) end
    local rows, stay = ns.setChange.For({ id = gs.id, name = gs.name, worn = K.IsOn(gs.id) }, pace)
    local on = {}
    for _, r in ipairs(rows) do if r.up and r.state == "on" then on[#on + 1] = r end end
    return on, stay or {}
end

-- The same for the arrows in your bags: { ["bag:slot"] = entry, id = { [item ID] = entry }, at = { ["bag:slot"] = item ID },
-- one = { [item ID] = the slot of the only one, false: several } }, entry: { state = "up" or "wait", piece }. Kept until
-- your gear, your sets or a choice changes: loot is none of those.
-- (26.53.182) Worked out beside the painting, a few ms a frame: the first slot painted after a change made a whole plan for
-- each spec, 30 ms apiece, in that slot's turn ("bags: marks on the slots" took 50 ms in one frame). A slot asks and never
-- waits: the last list stands until the new one is there, and then the slots are painted again if it says something else.
K.MARKS_FOR = 60      -- seconds at most (a price can change by itself)
K.MARKS_PERF = "bags: which spec each thing is for"
K.MARKS_ROUNDS = 3    -- your bags changed meanwhile: begun anew, at most this often (the next paint asks again)
K.viewGen = 0
K.marks, K.asked = {}, {}
local sigGen, sig
local gearId = {}
function K.IsGear(id)
    if gearId[id] == nil then
        local ok, loc = pcall(function() return (select(4, (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id))) end)
        gearId[id] = ok and type(loc) == "string" and loc ~= "" and loc:find("^INVTYPE_") ~= nil and not loc:find("NON_EQUIP") or false
    end
    return gearId[id]
end
local function signature()
    local D = ns.disposition
    if sigGen == D.gen .. ":" .. K.viewGen then return sig end
    sigGen = D.gen .. ":" .. K.viewGen
    local t = { K.viewGen, UnitLevel("player") or 0, tostring(K.FollowOn()), tostring(ns.db.bank) }
    for s = 1, 19 do t[#t + 1] = G.WornLink(s) or "-" end
    D:EachBagItem(function(bag, slot, link)
        local id = tonumber(tostring(link):match("item:(%d+)"))
        if id and K.IsGear(id) then t[#t + 1] = bag .. ":" .. slot .. link .. tostring(D.Choice(id)) end
    end)
    sig = table.concat(t, ";")
    return sig
end
function K.ForgetMarks() K.viewGen = K.viewGen + 1 end
-- The list for a spec as known now (nil: none yet), and whether it's sure: nothing it goes by has changed since. It costs
-- nothing to ask: a new one is asked for and comes frames later.
function K.Marks(role)
    local m = K.marks[role]
    local sure = m ~= nil and m.sig == signature()
    if not sure or GetTime() - m.at >= K.MARKS_FOR then K.AskMarks(role) end
    return m and m.list, sure
end
local function readMarks(role, pace)
    local list = { id = {}, at = {}, one = {} }
    ns.disposition:EachBagItem(function(bag, slot, link)
        local id = G.IdOf(link)
        if id and K.IsGear(id) then
            local key = bag .. ":" .. slot
            list.at[key] = id
            list.one[id] = list.one[id] == nil and key   -- (a second one: false)
        end
    end)
    local ok, on, stay = ns.perf.Try(K.View, role, pace)
    if not ok then ns:Log("gear", "marks: " .. tostring(on)); on, stay = {}, {} end
    local function put(p, state)
        local e = { state = state, piece = p }
        if p.bag then list[p.bag .. ":" .. p.bagSlot] = e end
        if p.id and not list.id[p.id] then list.id[p.id] = e end
    end
    for _, p in ipairs(on) do put(p, "up") end
    for _, p in ipairs(stay) do put(p, p.why == "off" and "up" or "wait") end
    return list
end
-- Pure: a thing's state by a list: "up", "wait" or "same"; false: this list can't say. sure: nothing changed since it was made.
--   key: "bag:slot" (nil: by item, Flow Banker's grids). Not sure: what it said of this thing, where it lay or where it was
--   moved from, and nothing of one it never saw, nor of one of several alike that moved.
function K.StateOf(list, sure, key, id)
    if not list then return false end
    local e
    if not key then
        e = list.id[id]
        if not (e or sure) and list.one[id] == nil then return false end
    elseif sure or list.at[key] == id then e = list[key]
    elseif list.one[id] then e = list[list.one[id]]
    else return false end
    return e and e.state or "same"
end
-- Pure: where the new list says something else of a thing than what was shown by the old one. owed: a mark was left out for now.
--   out: { slots = { ["bag:slot"] = true }, grid = true (a thing by its item, in Flow Banker's grids) }, added to -> out
function K.MarksDiffer(old, new, owed, out)
    local function other(key, id)
        local was = K.StateOf(old, false, key, id)
        if was == false then return owed end
        return was ~= K.StateOf(new, true, key, id)
    end
    for key, id in pairs(new.at) do
        if other(key, id) then out.slots[key] = true end
        if other(nil, id) then out.grid = true end
    end
    return out
end
local function nextAsked()
    for _, role in ipairs(K.CountRoles()) do if K.asked[role] then return role end end
    return (next(K.asked))
end
-- Every list asked for, one after the other. -> what shows something that's no longer so (K.MarksDiffer's)
local function makeMarks(breathe)
    local other = { slots = {} }
    local role = nextAsked()
    while role do
        K.asked[role] = nil
        for _ = 1, K.MARKS_ROUNDS do
            local s = signature()
            local list = readMarks(role, { breathe = breathe, seen = {} })
            if signature() == s then
                local m = K.marks[role]
                K.MarksDiffer(m and m.list, list, K.owed, other)
                K.marks[role] = { sig = s, at = GetTime(), list = list }
                break
            end
        end
        breathe()
        role = nextAsked()
    end
    K.owed = nil
    return other
end
-- A new list for a spec, made over the next frames. -> its job (Perf.lua, P.Spread)
function K.AskMarks(role)
    K.asked[role] = true
    if not K.marksJob or K.marksJob.over then
        K.marksJob = ns.perf.Spread(K.MARKS_PERF, makeMarks, function(ok, other)
            if ok and next(other.slots) then ns.bagIcons.SlotsAgain(other.slots) end
            if ok and other.grid then ns.banker.GridAgain() end
        end)
        K.marksJob.hand = true   -- (the bag is open)
    end
    return K.marksJob
end
ns:Register("testAside", "the arrows in your bags", { of = function() return K end, none = { "marksJob", "owed" }, empty = { "marks", "asked" } })
-- The arrows on one of your things: where it's better for a spec, "up" when a click puts it on, "wait" when it stays
-- behind, "same" when something else you have is better still, false when that isn't worked out yet: no arrow until it is.
-- key: "bag:slot" (nil: by item, Flow Banker's grids)
--   -> { [role] = state }, or nil: better for none
function K.MarkStates(diffs, key, id)
    local out
    for _, role in ipairs(K.CountRoles()) do
        if ns.SpecTrend(diffs and diffs[role]) == "up" then
            out = out or {}
            local list, sure = K.Marks(role)
            out[role] = K.StateOf(list, sure, key, id)
            if out[role] == false then K.owed = true end
        end
    end
    return out
end
-- One of your things that waits: which specs it's better for and why it isn't put on, for its tooltip. (nil: it doesn't)
function K.WaitText(id, diffs)
    if not id or ns.api.Count(id) < 1 then return nil end
    local names, first = {}, nil
    for _, role in ipairs(K.CountRoles()) do
        local list = ns.SpecTrend(diffs and diffs[role]) == "up" and K.Marks(role) or nil
        local e = list and list.id[id]
        if e and e.state == "wait" and (not first or e.piece.why == first.why) then
            first = first or e.piece
            names[#names + 1] = ns:RoleName(role)
        end
    end
    if not first or first.why == "level" then return nil end   -- (the level has its own words)
    return string.format("|cff%sWaits|r: better for %s, but %s%s", ns.theme.even.hex, table.concat(names, " and "), K.WhyText(first),
        first.why == "ask" and ". Choose in Flow Improvements" or "")
end
ns:On("EQUIPMENT_SETS_CHANGED", function() K.ForgetMarks() end)

-------------------------------------------------------------------------------
-- What stays, in words
-------------------------------------------------------------------------------
-- Pure: why a better piece isn't put on.
function K.WhyText(p)
    local why = p.why
    if why == "ask" then
        return p.worth and "it binds when worn, and sells for " .. ns.sellNotWear.AboutText(p.worth) or "it binds when worn, and may be worth more sold"
    elseif why == "yours" then return "you chose to sell it"
    elseif why == "slot" then return "the set leaves that slot alone (right-click its icon, Pieces)"
    elseif why == "bank" then return "take it out of your bank first"
    elseif why == "train" then return "you haven't trained " .. tostring(p.skill or "that weapon") .. " (a weapon master teaches it)"
    elseif why == "level" then return "it needs level " .. tostring(p.level or "?")
    elseif why == "off" then return "\"Gear sets keep up with your upgrades\" is off (right-click Flow Banker's title bar)" end
    return "it didn't go on"
end
-- Pure: the chat line after a click. link: how it's named; choose: the link that opens the choice (or nil)
function K.StayText(label, p, link, choose)
    return string.format("%s is better for %s, but it stays in your %s: %s.%s", tostring(link), tostring(label), p.why == "bank" and "bank" or "bags", K.WhyText(p),
        p.why == "ask" and " Choose in Flow Improvements" .. (choose and ", or here: " .. choose or "") .. "." or "")
end
-- Said once a session for each thing, spec and reason. What you chose yourself isn't said back to you.
K.saidStay = {}
function K.SayStay(role, stay)
    local n = 0
    for _, p in ipairs(stay or {}) do
        local key = role .. ":" .. tostring(p.id) .. ":" .. tostring(p.why)
        if p.why ~= "yours" and p.why ~= "off" and not K.saidStay[key] then
            K.saidStay[key] = true
            n = n + 1
            ns:Print(K.StayText(ns:RoleName(role), p, p.link, p.why == "ask" and ns.sellNotWear.ChooseLink(p.id) or nil))
        end
    end
    return n
end

local CE = C_EquipmentSet
local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName

-- The spec whose set you're wearing now (the game says which set is on);
-- with none on, the one you level as.
function K.WornRole()
    if CE and CE.GetEquipmentSetInfo then
        for _, role in ipairs(G.ROLES) do
            local s = G.sets:GameSet(role)
            if s then
                local ok, _, _, _, isOn = pcall(CE.GetEquipmentSetInfo, s.id)
                if ok and isOn then return role end
            end
        end
    end
    return ns:LevelingRole()
end

-- Saves what you're wearing as this spec's set in the game (a new set named after the spec, or the one the spec already
-- has). changed: the slots of the set that got something new ({ [slot] = true }); (26.53.1) every other piece of a set
-- it has must be on you, or nothing is saved. by: what changed it, for "Back to how it was". -> the set's name, or nil and why.
function K.Save(role, changed, by)
    if not G.sets:HasEquipmentManager() then return nil, "this game has no equipment sets" end
    if InCombatLockdown() then return nil, "in a fight" end
    local has = G.sets:GameSet(role)
    local shared = K.SharedWith(role)
    if shared then return nil, string.format("%s and %s go by the same set, %s", ns:RoleName(role), ns:RoleName(shared), has.name) end
    local name = has and has.name or K.SetName(ns:RoleName(role))
    local ok, err
    if has then ok, err = ns.setEdit.SaveOver(has, changed or {}, by)
    else
        -- A spec's set gets its spec's picture (0.35.375: "feral cat should have a cat icon"), else your chest's.
        -- (0.35.376: or the default you set for sets of that name.)
        local specIcon = ns.setRecipes and ns.setRecipes.GameIcon((ns.setRecipes.DefaultFor(name, ns:RoleIconPath(role)))) or nil
        local icon = specIcon or (GetInventoryItemTexture and (GetInventoryItemTexture("player", 5) or GetInventoryItemTexture("player", 16))) or 134400
        ok, err = ns.setEdit.Create(name, icon)
    end
    if not ok then
        ns:Log("gear", string.format("saving the %s set failed: %s", name, tostring(err)))
        return nil, tostring(err)
    end
    ns.db.gear.setRoles[role] = name
    G.sets:Refresh()
    refreshed()
    ns:Log("gear", string.format("%s the game's set '%s' for %s from what you wear", has and "updated" or "made", name, role))
    return name
end
-- Another spec whose set is this spec's too (you can name one set for both): saved for one, it's the other's no longer.
function K.SharedWith(role)
    local s = G.sets:GameSet(role)
    for _, r in ipairs(G.ROLES) do
        local o = r ~= role and s and G.sets:GameSet(r)
        if o and o.id == s.id then return r end
    end
    return nil
end

-- A spec's set as a job for SetBuild.lua: the set it has goes on first, then what's better for it; a spec without one
-- starts from your own gear. -> the job, or nil and why not
function K.Job(role)
    if not G.sets:HasEquipmentManager() then return nil, "This game has no equipment sets to build." end
    G.sets:Refresh()
    local has, label = G.sets:GameSet(role), ns:RoleName(role)
    if not has and K.DeletedCopy(role) then return ns.setCopies.RestoreJob(K.DeletedCopy(role)) end
    local shared = K.SharedWith(role)
    if shared then return nil, string.format("Your %s set isn't built: %s goes by the same set, %s, so it would take the other's place. Give it its own: /flow gear set.", label, ns:RoleName(shared), has.name) end
    local ignored, pieces = has and ns.setChange.Ignored(has.id) or {}, nil
    if has then
        pieces = {}
        for s, id in pairs(ns.setChange.Items(has.id)) do if not ignored[s] then pieces[s] = id end end
    end
    return { label = label, role = role, pieces = pieces, use = has and has.id, ignored = ignored, keep = not has and "No " .. label .. " set was made" or nil,
        plan = function() return K.Plan(role, { linkOf = G.WornLink }) end,
        save = function(changed)
            if has and not next(changed) then return has.name end   -- (it holds just this already)
            return K.Save(role, changed, "Build sets")
        end,
        text = function(res)
            K.SayStay(role, res.stay)
            local links = {}
            for i, w in ipairs(res.on) do links[i] = w.link end
            if not has then
                return string.format("Made your %s set (the game's set '%s') from what you wear%s.", label, tostring(res.name),
                    #links > 0 and " and what's better for it in your bags: " .. table.concat(links, ", ") or "")
            end
            return #links > 0 and string.format("Your %s set now has %s, better for it.", label, table.concat(links, ", "))
                or string.format("Your %s set is up to date: nothing in your bags goes on for it.", label)
        end }
end

-- Makes (or brings up to date) the game's set for a spec. done(ok, text) when it's saved, or why it isn't; your own gear
-- then goes back on. o: { made = fn(name) the game has a new set by it, finished = fn() your own gear is back on }
function K:Build(role, done, o)
    done = done or function(_, text) if text then ns:Print(text) end end
    if InCombatLockdown() then return done(false, "Flow builds gear sets out of a fight.") end
    local job, why = K.Job(role)
    if not job then return done(false, why) end
    if o and o.made and not (G.sets:GameSet(role) or K.DeletedCopy(role)) then
        local save = job.save
        job.save = function(changed)
            local name, err = save(changed)
            if name then o.made(name) end
            return name, err
        end
    end
    local ok, no = ns.setBuild.Run({ job }, done, o and o.finished)
    if not ok then done(false, no) end
end

-- Every ticked spec, one after the other: the one you wear first. Then the other sets Flow can build (Fishing).
function K:BuildAll()
    local worn, jobs = K.WornRole(), {}
    local function add(role)
        local job, why = K.Job(role)
        if job then jobs[#jobs + 1] = job else ns:Print(why) end
    end
    if K.Keeps(worn) then add(worn) end
    for _, role in ipairs(ns.roles.Now()) do
        if role ~= worn and K.Keeps(role) then add(role) end
    end
    for _, job in ipairs(ns.setRecipes and ns.setRecipes.OfferedJobs() or {}) do jobs[#jobs + 1] = job end
    if #jobs == 0 then return 0 end
    local ok, no = ns.setBuild.Run(jobs, function(_, text) if text then ns:Print(text) end end)
    if not ok then ns:Print(no) return 0 end
    return #jobs
end


-------------------------------------------------------------------------------
-- A spec's set keeps up with your upgrades (0.35.385)
--
-- "I click that gear set and it puts on some hammer I have. It's inferior to
-- the Staff of Orgrimmar ... then Flow starts to say we have a better
-- upgrade. Why is the gear set not optimized?" Because the game's set is a
-- snapshot: it held the hammer from the day it was built, and nothing brought
-- it up to date when the staff went on later. Two things now do:
--   * you click a spec's set icon: the set goes on, then Flow puts on
--     whatever in your bags is better for that spec (the same judgment as the
--     upgrade on your Flow key) and saves the set (K:TopUp);
--   * you put on an upgrade while in a spec's set, by the Flow key or by
--     hand: the set is saved with it (K.Follow). Only when nothing in your
--     bags is better for that spec than what you now wear, so taking a piece
--     off, or swapping to something worse, never rewrites the set.
-- "Gear sets keep up with your upgrades" in Flow Settings turns both off.
-------------------------------------------------------------------------------
function K.FollowOn() return not (ns.db and ns.db.gear and ns.db.gear.setFollow == false) end

-- The spec a game set belongs to (by its name), or nil: a set of another kind.
function K.RoleOfSet(name)
    if not name then return nil end
    for _, role in ipairs(G.ROLES) do
        local s = G.sets:GameSet(role)
        if s and s.name == name then return role end
    end
    -- (0.35.573: and a set the game no longer has, by the name Flow saved it under: a deleted one.)
    for role, n in pairs(ns.db.gear and ns.db.gear.setRoles or {}) do if n == name then return role end end
    return nil
end

-- Is a game set on whole? (the game says)
function K.IsOn(id)
    if not (id and CE and CE.GetEquipmentSetInfo) then return false end
    local ok, _, _, _, isOn = pcall(CE.GetEquipmentSetInfo, id)
    return ok and isOn and true or false
end
-- The game set you're wearing every piece of now (its name), or nil.
function K.SetOn()
    if not (CE and CE.GetEquipmentSetIDs and CE.GetEquipmentSetInfo) then return nil end
    local ok, ids = pcall(CE.GetEquipmentSetIDs)
    for _, id in ipairs(ok and ids or {}) do
        local okI, name, _, _, isOn = pcall(CE.GetEquipmentSetInfo, id)
        if okI and isOn then return name end
    end
    return nil
end

-- Pure: the chat line after a set was topped up.
function K.TopUpText(label, links)
    return string.format("Your %s set was behind: put on %s (better for it) and saved the set with %s.", tostring(label),
        table.concat(links or {}, ", "), #(links or {}) == 1 and "it" or "them")
end

-- (26.52.126) What each click on a set did, for the diagnostics: { at, set, own = { names }, up, failed, stay = { words }, saved }
K.CLICKS = 8
function K.CanEquip() return equip ~= nil end
function K.After(secs, fn) C_Timer.After(secs, fn) end   -- (the tests stand in for the waiting)
ns:PerCharacter("gear.setClicks")
local function nameOf(p) return tostring(p.link):match("%[(.-)%]") or ns.itemName.Say(p.id) end
function K.NoteClick(rec)
    local g = ns.db.gear
    g.setClicks = g.setClicks or {}
    table.insert(g.setClicks, rec)
    while #g.setClicks > K.CLICKS do table.remove(g.setClicks, 1) end
    return rec
end
local function stayWords(stay)
    local out = {}
    for _, p in ipairs(stay or {}) do out[#out + 1] = string.format("%s (+%d): %s", nameOf(p), math.floor((p.diff or 0) + 0.5), K.WhyText(p)) end
    return out
end
K.StayWords = stayWords
-- Pure: a click in one line.
function K.ClickText(r, when)
    local function list(l, none) return l and #l > 0 and table.concat(l, ", ") or none end
    return string.format("%s %s: its own pieces on: %s; better ones: %s%s; stayed: %s; %s", tostring(when), tostring(r.set), list(r.own, "none"), list(r.up, "none"),
        r.failed and #r.failed > 0 and ("; didn't go on: " .. table.concat(r.failed, ", ")) or "", r.stay and #r.stay > 0 and table.concat(r.stay, " | ") or "nothing",
        tostring(r.saved or "not looked at after"))
end

-- Pure: the pieces that are on now and those that aren't. linkOf(slot) -> what's on
function K.WentOn(wants, linkOf)
    local on, not_ = {}, {}
    for _, w in ipairs(wants or {}) do
        local id = G.IdOf(linkOf(w.slot))
        local list = id ~= nil and id == w.id and on or not_
        list[#list + 1] = w
    end
    return on, not_
end
-- The slots those pieces change (a hand: both).
local function slotsOf(wants)
    local out = {}
    for _, w in ipairs(wants) do
        out[w.slot] = true
        if w.slot == 16 or w.slot == 17 then out[16], out[17] = true, true end
    end
    return out
end
-- A piece of the set that isn't on you, but for the slots given: saved now, the set would lose it, and have what you wear
-- there instead, another spec's (26.53.1: whatever keeps it off, not only the bank). -> item ID and "bank" or "gone", or nil
local function notOn(role, but)
    local gs = G.sets:GameSet(role)
    if not gs then return nil end
    local p = ns.setEdit.NotOn(gs.items, gs.ignored, ns.setChange.Worn(), but)[1]
    if not p then return nil end
    return p.id, ns.skillPlan and ns.skillPlan.BankCount(p.id) > 0 and "bank" or "gone"
end
-- What's in a slot, for a click on a spec's set: a piece of the set that lies in your bank still counts as there, so nothing
-- weaker takes its place in the set.
local function wornOrBanked(role)
    local gs = G.sets:GameSet(role)
    return function(slot)
        local worn, id = G.WornLink(slot), gs and not (gs.ignored and gs.ignored[slot]) and gs.items and gs.items[slot]
        if id and id > 1 and tonumber(tostring(worn):match("item:(%d+)")) ~= id and ns.skillPlan and ns.skillPlan.BankCount(id) > 0
            and ns.api.Count(id) < 1 then
            return G.sets:Link(role, slot)
        end
        return worn
    end
end

-- Puts on everything in your bags that's better for this spec than what you wear, and saves the spec's set. For right
-- after its set went on. What's better and stays behind is said, with why (K.SayStay). rec: the click's note. done(ok, text).
function K:TopUp(role, done, rec)
    done = done or function(_, text) if text then ns:Print(text) end end
    rec = rec or {}
    if InCombatLockdown() or ns.setEdit.Busy() or not K.CanEquip() then rec.saved = "a fight, or Flow was still swapping gear" return done(false) end
    local wants, stay = K.Plan(role, { linkOf = wornOrBanked(role) })
    rec.stay = stayWords(stay)
    if #wants == 0 then     -- (nothing better goes on: the set is as good as your bags allow)
        rec.saved = "nothing to save"
        done(true)
        K.SayStay(role, stay)
        return
    end
    K.topping = role
    for i, w in ipairs(wants) do
        K.After((i - 1) * K.STEP, function()
            if K.topping == role and not InCombatLockdown() then ns.setEdit.Equip(w.link, w.slot) end   -- (its slot: the weaker ring, as the tooltip said)
        end)
    end
    ns:Log("gear", string.format("topping up the %s set: putting on %d piece(s)", role, #wants))
    K.After((#wants - 1) * K.STEP + K.SETTLE, function()
        K.topping = nil
        if InCombatLockdown() then
            rec.saved = "not saved: a fight started"
            return done(false, "A fight started while Flow was bringing your " .. ns:RoleName(role) .. " set up to date: it isn't saved.")
        end
        local label = ns:RoleName(role)
        local on, off = K.WentOn(wants, G.WornLink)
        local links = {}
        rec.up, rec.failed = {}, {}
        for i, w in ipairs(on) do links[i], rec.up[i] = w.link, nameOf(w) end
        for i, w in ipairs(off) do rec.failed[i] = nameOf(w) end
        local off1, where = notOn(role, slotsOf(on))
        local name, why
        if #on > 0 and not off1 then name, why = K.Save(role, slotsOf(on), nameOf(on[1]) .. (#on > 1 and " and " .. (#on - 1) .. " more" or "") .. " went in") end
        rec.saved = name and "saved" or off1 and (where == "bank" and "not saved: a piece of it is in your bank" or "not saved: " .. nameOf({ id = off1 }) .. ", a piece of it, isn't on you") or #on == 0 and "nothing to save" or ("not saved: " .. tostring(why))
        K:Refresh()
        if ns.setIcons then ns.setIcons.Refresh() end
        if name then done(true, K.TopUpText(label, links))
        elseif off1 and #on > 0 then
            local piece = ns.setChange.Name({ id = off1 })
            done(false, string.format("Put on %s (better for %s). The set isn't saved with it: %s", table.concat(links, ", "), label, where == "bank"
                and piece .. " of it is in your bank, and it would lose it. Take that out, then click the set again."
                or piece .. ", a piece of it, isn't on you, and what you wear there would take its place. Right-click its icon, Pieces, to change that slot."))
        elseif #on > 0 then done(false, "Couldn't save your " .. label .. " set: " .. tostring(why))
        else done(false) end
        if #off > 0 then
            local names = {}
            for i, w in ipairs(off) do names[i] = w.link end
            ns:Print(string.format("%s: better for %s, but the game hasn't put it on. If it asks whether to bind it, say yes: the set is then saved with it.", table.concat(names, ", "), label))
        end
        K.SayStay(role, stay)
    end)
end

-- A set's icon was clicked and the set asked for (SetIcons.lua): which spec
-- you're in now, and its set brought up to date once the pieces are on.
-- rows, stay: what the icon said the click would change (SetChange.lua), for the diagnostics.
function K.Clicked(setName, rows, stay)
    local role = K.RoleOfSet(setName)
    local rec
    if rows then
        rec = K.NoteClick({ at = time(), set = setName, own = {}, stay = stayWords(stay) })
        for _, r in ipairs(rows) do if r.state == "on" and not r.up then rec.own[#rec.own + 1] = nameOf(r) end end
        if not role then rec.saved = "not a spec's set" elseif not K.FollowOn() then rec.saved = "left as it was saved (your setting)" end
    end
    ns.db.gear.onRole = role      -- (nil for a set that isn't a spec's: Fishing)
    K.clicks = (K.clicks or 0) + 1   -- (a later click, or a test, calls off an earlier one's top-up)
    local mine = K.clicks
    if not (role and K.FollowOn()) then return false end
    K.After(K.SETTLE, function()
        if K.clicks == mine and ns.db.gear.onRole == role then K:TopUp(role, nil, rec) end
    end)
    return true
end

-- You chose to wear a thing Flow had asked about (SellNotWear.lua): it goes on now when it's better for the spec you're
-- in, and the set is saved with it as with any upgrade (K.Follow). Each other spec's set takes it at its next click, for
-- it isn't held back any more. -> the spec it went on for (or nil), and the names of the other specs whose set takes it;
-- (26.53.40) in a fight, or while Flow swaps gear, it goes on after that (Gear/AfterFight.lua): then also when, in words
function K.WantOf(role, id)
    for _, w in ipairs(role and K.Wants(role, { linkOf = G.WornLink }) or {}) do if w.id == id then return w end end
    return nil
end
function K.WearLater(id, name)
    local W = ns.gearWait
    return W.Until(W.Want("wear" .. id, { what = name,
        act = function()
            if ns.disposition.Choice(id) ~= "wear" then return "you chose otherwise" end
            local w = K.WantOf(ns.db.gear.onRole or K.WornRole(), id)
            if not w then return "nothing better by then", name .. " wasn't put on: it isn't in your bags, or what you wear is as good by now." end
            ns.setEdit.Equip(w.link, w.slot)
        end,
        on = function()
            for _, w in pairs(ns.setChange.Worn()) do if w.id == id then return true end end
            return false, name
        end }))
end
function K.WearChosen(id)
    local here = ns.db.gear.onRole or K.WornRole()
    local forRole, others, later, inGame = nil, {}, nil, not (ns.setEdit.InFight() or ns.setEdit.Busy())
    for _, role in ipairs(K.CountRoles()) do
        if role == here then
            local w = K.WantOf(role, id)
            if w and not inGame then later = K.WearLater(id, nameOf(w))
            elseif w and ns.setEdit.Equip(w.link, w.slot) then forRole = role end
        elseif G.sets:GameSet(role) and K.FollowOn() then
            for _, w in ipairs((K.View(role))) do if w.id == id then others[#others + 1] = ns:RoleName(role) break end end
        end
    end
    ns:Log("gear", string.format("wear it: item %d %s; at their next click: %s", id, forRole and ("goes on for " .. forRole) or later and "goes on " .. later or "isn't put on now", #others > 0 and table.concat(others, ", ") or "none"))
    return forRole, others, later
end

-- Pure: after your gear changed, save the spec's set with what you wear?
--   role: the spec you're in (nil: none); setOn: a game set is fully on (then
--   nothing changed about it); better: how many things in your bags are
--   better for the spec than what you now wear; busy: Flow is swapping gear.
--   worse (0.35.489): how many places you now wear something worse for the
--   spec than the set's own piece (K.WornWorse). "My easy button shows to
--   equip the Staff of Orgrimmar, I hit it, then it says equip Wind Rider
--   Staff ... they both seem to be comparing themselves to the fishing pole."
--   `better` only counts what's better than the SET's piece, and the staff you
--   just took off IS the set's piece (no better than itself): so putting a
--   fishing pole on in your cat set saved the set with the pole, and from then
--   on every staff was an upgrade over the set, in turn, for ever.
function K.FollowPlan(role, setOn, better, busy, on, worse)
    if on == false or busy or not role or setOn then return nil end
    if (better or 0) > 0 then return nil end      -- (you took a piece off, or put on something worse)
    if (worse or 0) > 0 then return nil end       -- (what went on is worse than the set's own piece: a fishing pole)
    return "save"
end

-- Pure: in how many places is what you wear worse than the set's piece?
-- rows: { { set = score, worn = score } }, the two weapon hands as one row.
function K.WorseCount(rows)
    local n = 0
    for _, r in ipairs(rows or {}) do
        if r.pole or (r.worn or 0) < (r.set or 0) - 0.01 then n = n + 1 end
    end
    return n
end
-- The rows for a spec's set against what you wear now (only where they differ).
function K.WornRows(role)
    local s = G.sets:GameSet(role)
    local rows = {}
    if not (s and s.items) then return rows end
    local function score(link)
        if not link then return 0 end
        local ok, item = pcall(G.Describe, G, link)
        if not (ok and item) then return 0 end
        local okS, scores = pcall(G.Score, G, item)
        return okS and scores and scores[role] or 0
    end
    local hands = { set = 0, worn = 0 }
    for slot = 1, 19 do
        local id = s.items[slot]
        local has = id ~= nil and id > 1
        local wornId = GetInventoryItemID("player", slot)
        if slot == 16 or slot == 17 then
            hands.set = hands.set + (has and score(G.sets:Link(role, slot)) or 0)
            hands.worn = hands.worn + score(GetInventoryItemLink("player", slot))
            if (has and wornId ~= id) or (not has and wornId) then hands.differs = true end
            -- (A fishing pole is never a spec's weapon, whatever it scores.)
            if slot == 16 and wornId and ns.actions and ns.actions.IsPole and ns.actions.IsPole(wornId) then hands.pole = true end
        elseif has and wornId ~= id then
            rows[#rows + 1] = { slot = slot, set = score(G.sets:Link(role, slot)), worn = score(GetInventoryItemLink("player", slot)) }
        end
    end
    if hands.differs or hands.pole then rows[#rows + 1] = hands end
    return rows
end
function K.WornWorse(role)
    local ok, rows = pcall(K.WornRows, role)
    return ok and K.WorseCount(rows) or 0
end

-- Pure: are you wearing a set, give or take the one piece you just changed?
function K.MostlyOn(items, wearing)
    return (items or 0) > 0 and (wearing or 0) >= items - 1
end

-- Your role changed by itself (0.35.408). Since 0.35.405 the role you level as
-- follows your talents, so a paladin with most points in Protection goes from
-- DPS to Tank at the first login after the update. Gear that was "yours" is
-- then gear for another role, which Flow sells unless that role's set is
-- kept. So the role you just left is ticked under "Keep set for" (untick it
-- if you really are done with it), and Flow says what happened.
-- Pure: the role to start keeping, or nil. last, now: the roles; kept: is
-- `last` kept already.
function K.RoleChanged(last, now, kept)
    if not last or not now or last == now or kept then return nil end
    return last
end
K.ROLE_LOOKS = 3   -- looks, 5 s apart
function K.WatchRole()
    if not (ns.db and ns.db.gear and ns.LevelingRole) then return end
    local now = ns:LevelingRole()
    local last = ns.db.gear.lastRole
    -- (A new role counts once it has held for K.ROLE_LOOKS looks: at login the
    -- talents aren't read for a few seconds and the role is the class's for a moment.)
    if last ~= nil and now ~= last then
        if K.roleSeen == now then K.roleLooks = (K.roleLooks or 0) + 1 else K.roleSeen, K.roleLooks = now, 1 end
        if K.roleLooks < K.ROLE_LOOKS then return end
    end
    K.roleSeen, K.roleLooks = nil, 0
    if last ~= now and (ns.roles.Second(now) or ns.roles.Second(last)) then G.sets:Refresh() end   -- (its set is looked for now)
    if last ~= nil and last ~= now then   -- (the spec you play is always kept: its set's icon and marks are there now)
        refreshed()
        if ns.setIcons then ns.setIcons.Refresh() end
    end
    local keep = K.RoleChanged(last, now, last ~= nil and K.Keeps(last))
    if keep then
        K:Tick(keep, true, true)
        ns:Print(string.format("Your role is now %s (it was %s). Flow keeps your %s gear too, so none of it is sold: untick it under your bags (Keep set for) if you're done with it.",
            ns:RoleName(now), ns:RoleName(keep), ns:RoleName(keep)))
    end
    ns.db.gear.lastRole = now
end
if C_Timer and C_Timer.NewTicker then
    ns.perf.NewTicker(5, function() if not InCombatLockdown() then pcall(K.WatchRole) end end)
end
ns:PerCharacter("gear.lastRole")

-- (26.53.1) Whose gear is it? Another spec's set you have more of on you than this one's: this one isn't saved with it.
-- Pure. sets: { [role] = { [slot] = id } }; worn: { [slot] = { id } } -> that spec, or nil
function K.Nearer(role, sets, worn)
    local have = {}
    for _, w in pairs(worn or {}) do have[w.id] = true end
    local function count(r)
        local n = 0
        for _, id in pairs(sets[r] or {}) do if type(id) == "number" and id > 1 and have[id] then n = n + 1 end end
        return n
    end
    local mine = count(role)
    for _, r in ipairs(G.ROLES) do if r ~= role and sets[r] and count(r) > mine then return r end end
    return nil
end
local function setItems()
    local out = {}
    for _, r in ipairs(G.ROLES) do local s = G.sets:GameSet(r); out[r] = s and s.items end
    return out
end
-- The slots where you wear something else than the spec's set has, and the first of those pieces. A slot the set has nothing
-- for counts only when what's there is worth something to the spec or is no other spec's.
function K.NewSlots(role)
    local s = G.sets:GameSet(role)
    local out, first = {}, nil
    if not s then return out, nil end
    local worn = ns.setChange.Worn()
    for slot = 1, 19 do
        local w, id = worn[slot], s.items and s.items[slot]
        if id and id <= 1 then id = nil end
        if w and w.id ~= id and not (s.ignored and s.ignored[slot]) then
            local mine = id ~= nil
            if not mine then
                local ok, item = pcall(G.Describe, G, w.link)
                local okS, scores = pcall(G.Score, G, ok and item)
                mine = okS and scores and (scores[role] or 0) >= K.MIN_DIFF or #G.sets:RolesContaining(w.link) == 0
            end
            if mine then
                out[slot] = true
                first = first or w
                if slot == 16 and ns.setChange.Two(w) then out[17] = true end
                if slot == 17 and not worn[16] then out[16] = true end
            end
        end
    end
    return out, first
end

function K.Follow()
    if not (ns.db and ns.db.gear) or InCombatLockdown() or not G.sets:HasEquipmentManager() then return end
    local busy = ns.setEdit.Busy()
    local on = K.SetOn()
    if on and not busy then ns.db.gear.onRole = K.RoleOfSet(on) end   -- (a set went on whole: that's where you are)
    local role = ns.db.gear.onRole
    -- (Never clicked a set this session: the spec you level as, when Flow keeps its set.)
    -- (0.35.408: only while you're wearing all but one piece of that set. Your
    -- role can now change by itself, from your talents: without this, the new
    -- role's set was saved over with whatever the old role had on.)
    if not role then
        local main = ns:LevelingRole()
        local s = main and K.Keeps(main) and G.sets:GameSet(main) or nil
        if s and CE and CE.GetEquipmentSetInfo then
            local okI, _, _, _, _, items, wearing = pcall(CE.GetEquipmentSetInfo, s.id)
            if okI and K.MostlyOn(tonumber(items), tonumber(wearing)) then role = main end
        end
    end
    if not (role and G.sets:GameSet(role)) then return end
    local worse = K.WornWorse(role)
    if worse > 0 and not on and not busy and K.heldFor ~= role then
        K.heldFor = role
        ns:Log("gear", string.format("the %s set is left as it was: what you put on is worse for it in %d place(s)", tostring(role), worse))
    elseif worse == 0 then
        K.heldFor = nil
    end
    if K.FollowPlan(role, on ~= nil, #K.Wants(role), busy and true or false, K.FollowOn(), worse) == "save" then
        local other = K.Nearer(role, setItems(), ns.setChange.Worn())
        if other then
            if K.heldFor ~= other then ns:Log("gear", string.format("the %s set is left as it was: you wear more of the %s set", tostring(role), other)) end
            K.heldFor = other
            return
        end
        local changed, new = K.NewSlots(role)
        if not new then return end
        local name = K.Save(role, changed, nameOf(new) .. " went in")
        if name then
            ns:Print(string.format("Your %s set now has what you're wearing (you put on something better for it).", ns:RoleName(role)))
            if ns.setIcons then ns.setIcons.Refresh() end
        end
    end
end

do
    local pending = false
    ns:On("PLAYER_EQUIPMENT_CHANGED", function()
        if pending then return end
        pending = true
        C_Timer.After(1.5, function()
            pending = false
            -- (26.53.3: on the list of problems too: it failed at every change of gear, and only the log had it.)
            local ok, err = ns.problems.Call(K.Follow)
            if not ok then ns:Log("gear", "set follow: " .. tostring(err)); ns.problems.Caught(err) end
        end)
    end)
end
ns:PerCharacter("gear.onRole")

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "gear", label = "Gear sets keep up with your upgrades",
        tip = "When you click a spec's set icon on your bags, Flow also puts on anything in your bags that's better for that spec and saves the set. "
            .. "And when you put on an upgrade while in a spec's set, the set is saved with it. Off: a set stays exactly as it was last built.",
        get = function() return K.FollowOn() end,
        set = function(on) ns.db.gear.setFollow = on and true or false end }
end

-------------------------------------------------------------------------------
-- The row on your bags
-------------------------------------------------------------------------------
K.FRAMES = { "ContainerFrameCombinedBags", "ContainerFrame1" }
local bars = {}   -- [frame path] = the row

function K.On() return not (ns.db and ns.db.gear and ns.db.gear.keepBar == false) end

local function makeBar(frame)
    local win = ns.gameButtons.Window(frame)
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetHeight(20)
    bar:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 4, K.Y)
    bar:SetFrameLevel(math.min((win:GetFrameLevel() or 1) + 520, 9990))
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    local c = ns.theme.BAR
    bar.bg:SetColorTexture(c[1], c[2], c[3], c[4])
    bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bar.label:SetPoint("LEFT", 6, 0)
    bar.label:SetText("Keep set for:")
    local x = 6 + (bar.label:GetStringWidth() or 70) + 4
    bar.left = x
    bar.ticks, bar.rows = {}, {}
    -- (26.53.181) Drag a tick to another place: a gold line shows where. (The bag window is the game's: nothing here moves it.)
    ns.ui.DragRows(bar, { rows = bar.rows, across = true, still = true,
        item = function(cb) return cb.place end,
        name = function(place) return K.Short(K.Row()[place]) end,
        onMove = function(from, to) K.MoveTo(from, to) end })
    function bar.Tick(role)   -- (one made when it's first needed: a set of your own may give your class another)
        local cb = CreateFrame("CheckButton", nil, bar, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb.role = role
        cb.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.label:SetPoint("LEFT", cb, "RIGHT", 0, 0)
        cb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        cb:SetScript("OnClick", function(self, button)
            if button == "RightButton" then
                self:SetChecked(K.Keeps(self.role))   -- (the game's box turns at any click)
                GameTooltip:Hide()
                ns.menu:Open(K.OrderItems(self.role))
                return
            end
            if self.role == ns:LevelingRole() then self:SetChecked(true) return end   -- (the spec you level as is always kept)
            K:Tick(self.role, self:GetChecked() and true or false)
        end)
        cb:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOPLEFT")
            GameTooltip:AddLine("Keep set for " .. ns:RoleName(self.role), 1, 1, 1)
            if self.role == ns:LevelingRole() then
                GameTooltip:AddLine("The spec you level as: always kept (/flow spec changes it).", 0.8, 0.8, 0.8, true)
            else
                GameTooltip:AddLine("Ticked: gear that's better for this spec is kept and has its icon, and so is what's in its set.", 0.8, 0.8, 0.8, true)
                GameTooltip:AddLine("Unticked: no icon, and that gear is sold, auctioned or disenchanted like any other you don't need. A set Flow built for the tick leaves the game again.", 0.8, 0.8, 0.8, true)
            end
            for _, l in ipairs(K.OrderLines(K.CountRoles())) do GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
            local name, from = G.sets:SetFor(self.role)
            local deleted = not name and K.DeletedCopy(self.role)
            GameTooltip:AddLine(name and ("Its set: " .. name .. " (" .. tostring(from) .. ").")
                or (deleted and ("Its set " .. deleted .. " was deleted (orange). Ticked, Build sets brings it back from Flow's copy; ticking it does too.")
                or "It has no set yet (grey). Ticking it builds one from your bags; so does Build sets."), 1, 0.82, 0, true)
            local stays = ns.tickSets.TipText(self.role)
            if stays then GameTooltip:AddLine(stays, 1, 0.82, 0, true) end
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bar.ticks[role] = cb
        bar.rows[#bar.rows + 1] = cb
        ns.ui.DragRow(bar, cb)
        return cb
    end
    bar.build = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    bar.build:SetText("Build sets")
    bar.build:SetSize(math.max(70, ((bar.build:GetFontString() and bar.build:GetFontString():GetStringWidth()) or 60) + 18), 20)
    bar.build:SetScript("OnClick", function() K:BuildClick() end)
    bar.build:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine("Build sets", 1, 1, 1)
        GameTooltip:AddLine("Makes the game's own equipment set for each ticked spec (character window, Equipment Manager), named after the spec.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Each spec's set goes on, then what's better for it from your bags; Flow saves it and puts your own gear back on. A spec without a set starts from what you wear. If a piece doesn't go on, or a fight starts, that set stays as it was. Out of a fight only.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    bar.build:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar:SetScript("OnShow", function() K:Refresh() end)
    return bar
end
-- Pure: what a tick's tooltip says of the order. roles: K.CountRoles'
function K.OrderLines(roles)
    if #roles < 2 then return {} end
    return { roles.placed and string.format("Your order: an upgrade for %s is picked first. It doesn't change the spec you play, nor what you wear now.", K.Short(roles[1]))
        or "An upgrade for the spec you play is picked first, then the one that gains most. Drag the ticks to choose the order yourself; it changes neither the spec you play nor what you wear now.",
        roles.placed and "Drag to change it. Right-click: the usual order again." or "Right-click: the same without dragging." }
end
-- A tick's right-click: the order without dragging.
function K.OrderItems(role)
    local out = { { text = K.Short(role) .. ": whose upgrade is picked first", title = true } }
    local function step(text, by)
        local function can() local row = K.Row() local at = ns.setOrder.At(row, role) return at ~= nil and row[at + by] ~= nil end
        out[#out + 1] = { text = text, stay = true, disabled = not can(), refresh = function(it) it.disabled = not can() end, func = function() K.Move(role, by) end }
    end
    step("Move left", -1)
    step("Move right", 1)
    out[#out + 1] = { text = "The usual order", stay = true, disabled = K.Order() == nil, tip = "The spec you play first, then the one that gains most.",
        refresh = function(it) it.disabled = K.Order() == nil end, func = function() K.UsualOrder() end }
    for _, it in ipairs(ns.tickSets.MenuItems(role)) do out[#out + 1] = it end
    return out
end
-- The ticks side by side, as they stand.
local function layout(bar)
    local row, x, n = K.Row(), bar.left, 0
    for _, cb in pairs(bar.ticks) do cb.place = nil end
    for i, role in ipairs(row) do
        local cb = bar.ticks[role] or bar.Tick(role)
        cb.place = i
        cb:ClearAllPoints()
        cb:SetPoint("LEFT", x, 0)
        -- (Four in short, "Cat" and "Bear": the row stays as wide as it was with three. In your own order each ticked one has its number.)
        if K.Keeps(role) then n = n + 1 end
        cb.label:SetText((K.Order() and K.Keeps(role) and "|cffffd200" .. n .. "|r " or "") .. (#row > 3 and K.Short(role) or ns:RoleName(role)))
        local w = cb.label:GetStringWidth() or 50
        cb:SetHitRectInsets(0, -w, 0, 0)   -- (its name is as good to click and drag)
        x = x + 20 + w + 8
    end
    for _, cb in pairs(bar.ticks) do cb:SetShown(cb.place ~= nil); cb.label:SetShown(cb.place ~= nil) end
    bar.build:ClearAllPoints()
    bar.build:SetPoint("LEFT", x, 0)
    bar:SetWidth(x + bar.build:GetWidth() + 6)
end

function K:BuildClick()
    if InCombatLockdown() then ns:Print("Flow builds gear sets out of a fight.") return 0 end
    return K:BuildAll()
end

-- The ticks as they stand.
function K:Refresh()
    local on = K.On()
    for _, bar in pairs(bars) do
        bar:SetShown(on)
        layout(bar)
        for role, cb in pairs(bar.ticks) do
            cb:SetChecked(K.Keeps(role))
            -- (0.35.573) Its set at a glance: white with one, grey with none, orange when deleted.
            local state = K.SetState(G.sets:GameSet(role) ~= nil, K.DeletedCopy(role))
            cb.setState = state
            if state == "deleted" then cb.label:SetTextColor(1, 0.6, 0.2)
            elseif state == "none" then cb.label:SetTextColor(0.6, 0.6, 0.6)
            else cb.label:SetTextColor(1, 1, 1) end
        end
        bar.build:SetEnabled(G.sets:HasEquipmentManager())
    end
end

function K:Attach()
    if not (ns.db and ns.db.gear and ns.gameButtons) then return end
    for _, path in ipairs(K.FRAMES) do
        if not bars[path] then
            local frame = ns.gameButtons.Resolve(path)
            if frame then
                local ok, bar = pcall(makeBar, frame)
                if ok then bars[path] = bar else ns:Log("gear", "keep-set row: " .. tostring(bar)) end
            end
        end
    end
    K:Refresh()
end
K._Bars = function() return bars end   -- (tests)

ns:On("ADDON_LOADED", function() K:Attach() end)
ns:On("PLAYER_ENTERING_WORLD", function() K:Attach() end)
ns:OnLoad(function(saved)
    saved.gear = saved.gear or {}
    saved.gear.keepSet = saved.gear.keepSet or {}
end)
ns:PerCharacter("gear.keepSet")

-- A test starts with the usual ticks and the usual order, whatever yours are: what it knows of marks and picks is for those.
ns:Register("testAside", "specs ticked", {
    take = function()
        local g = ns.db.gear
        local had = { g.keepSet, g.specOrder, g.keepOffspec }
        g.keepSet, g.specOrder, g.keepOffspec = {}, nil, true
        ns.roles.Forget()
        return had
    end,
    back = function(had)
        local g = ns.db.gear
        g.keepSet, g.specOrder, g.keepOffspec = had[1], had[2], had[3]
        ns.roles.Forget()
    end,
})

-- /flow keepsets: how it stands (also in the diagnostics).
-- Pure: how the game answers for a slot with nothing in it: "nothing at all" isn't nil (G.WornLink).
-- ask(unit, slot) -> what it gives for that slot
function K.EmptyAnswer(ask, unit)
    for slot = 1, 19 do
        if select("#", ask(unit, slot)) == 0 then return string.format("nothing at all (slot %d)", slot) end
        if (ask(unit, slot)) == nil then return string.format("nil (slot %d)", slot) end
    end
    return "you wear something everywhere"
end
function K.Lines()
    local out = { "Keep set for (ticks on your bags" .. (K.On() and "" or ", row off") .. "):" }
    local roles = K.CountRoles()
    out[#out + 1] = "  an upgrade counts for: " .. table.concat(roles, ", ") .. (roles.placed and " (your own order)" or " (the spec you play, then the biggest gain)")
    for _, role in ipairs(ns.roles.Now()) do
        local name, from = G.sets:SetFor(role)
        local okW, wants, stay = pcall(K.View, role)
        local names = {}
        for i, w in ipairs(okW and wants or {}) do names[i] = nameOf(w) end
        out[#out + 1] = string.format("  %s: %s; set: %s; better for it in your bags: %s", ns:RoleName(role),
            K.Keeps(role) and "kept" or "not kept", name and (name .. " (" .. tostring(from) .. ")") or "none",
            okW and (#wants .. (#wants > 0 and " (" .. table.concat(names, ", ") .. ")" or "")) or "?")
        for _, words in ipairs(okW and stayWords(stay) or {}) do out[#out + 1] = "    stays behind: " .. words end
    end
    for _, role in ipairs(ns.roles.Now()) do
        local okW, rows = pcall(K.WornRows, role)
        for _, r in ipairs(okW and rows or {}) do
            if r.pole or (r.worn or 0) < (r.set or 0) - 0.01 then
                out[#out + 1] = string.format("  %s: you wear something worse than its set in %s (%.1f against %.1f%s): the set isn't saved with it",
                    tostring(role), r.slot and ("slot " .. r.slot) or "your hands", r.worn or 0, r.set or 0, r.pole and ", a fishing pole" or "")
            end
        end
    end
    for _, l in ipairs(ns.tickSets.Lines()) do out[#out + 1] = l end
    out[#out + 1] = "  an empty slot, asked of the game: " .. K.EmptyAnswer(GetInventoryItemLink, "player")
    out[#out + 1] = "  wearing: " .. tostring(K.WornRole()) .. "; rows on: " .. (function()
        local n = {}
        for path in pairs(bars) do n[#n + 1] = path end
        table.sort(n)
        return #n > 0 and table.concat(n, ", ") or "no bag window yet"
    end)()
    return out
end
ns.commands.keepsets = function(arg)
    arg = (arg or ""):lower()
    if arg == "build" then K:BuildClick() return end
    for i, l in ipairs(K.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow keepsets build")
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "gear",
        label = "\"Keep set for\" ticks on your bags",
        note = "(a tick for each spec)",
        tip = "A row under your bags with a tick for each of your specs. Unticked: gear that's only good for that spec is sold like any other you don't need. "
            .. "Build sets makes the game's own equipment sets for the ticked ones. Off: the row is hidden; your ticks stay as they are.",
        get = function() return K.On() end,
        set = function(on) ns.db.gear.keepBar = on and true or false; K:Refresh() end,
    })
end
