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
--     can only save a set from what you're wearing, so for a spec you aren't
--     wearing Flow puts on what's better for it from your bags, saves the
--     set, and puts your own gear back on. Out of a fight only.
--
-- The choice is per character (ns.db.gear.keepSet). Before 0.35.342 there
-- was one switch for all other specs (/flow gear offspec): a spec you haven't
-- ticked or unticked still goes by it.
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
function K.Kept(role, saved, offspec, main)
    if role == main then return true end
    local v = saved and saved[role]
    if v ~= nil then return v and true or false end
    return offspec ~= false
end
function K.Keeps(role)
    local g = ns.db and ns.db.gear or {}
    return K.Kept(role, g.keepSet, g.keepOffspec, ns:LevelingRole())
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
-- by the spec you play. Nor what's kept in your bags (K.Keeps): that takes a spec you never ticked or unticked too.
-- Pure. specs: your class's ({ [role] = ... }; nil: every role); saved, offspec: as K.Kept's; hasSet(role): it has a
-- saved set. A spec you neither ticked nor unticked counts once it has a set, so with none it's your levelling spec only.
function K.Counting(main, roles, specs, saved, offspec, hasSet)
    local out = { main }
    for _, r in ipairs(roles or {}) do
        if r ~= main and (not specs or specs[r]) and K.Kept(r, saved, offspec, main)
            and ((saved and saved[r]) or hasSet(r)) then
            out[#out + 1] = r
        end
    end
    return out
end
function K.CountRoles()
    local g, d = ns.db and ns.db.gear or {}, ns:ClassData()
    return K.Counting(ns:LevelingRole() or "dps", G.ROLES, d and d.specs, g.keepSet, g.keepOffspec,
        function(r) return G.sets ~= nil and G.sets:Has(r) end)
end
-- Pure: the spec a piece is an upgrade for: the first of the roles (yours) when it's one for it, else the one of the
-- others that gains most. The gains may be held against each other: every spec's weights count its own main stat as 1.
--   diffs: G:Compare's; roles: K.CountRoles', or one role -> role, gain (nil: an upgrade for none)
function K.BestGain(diffs, roles)
    if type(roles) == "string" then roles = { roles } end
    local best
    for i, r in ipairs(roles or {}) do
        local d = diffs and diffs[r]
        if d and ns.SpecTrend(d) == "up" then
            if i == 1 then return r, d end
            if not best or d > diffs[best] then best = r end
        end
    end
    return best, best and diffs[best]
end
-- Pure: "" for your own spec (the first role), " for Feral (Bear)" for another you keep a set for.
function K.ForText(role, roles)
    if not role or role == (type(roles) == "table" and roles[1] or roles) then return "" end
    return " for " .. tostring(ns:RoleName(role))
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
        if not K.RoleOfSet(name) then others[#others + 1] = name end
    end
    return K.NotKeptText(sets, better, others)
end

local function changed()
    if ns.disposition then ns.disposition:Invalidate() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
end

-- (0.35.573) A spec's set that was deleted and Flow has a copy of: its name, or nil.
-- ("If they deleted it and it was checked, I'm not sure how we handle that.")
function K.DeletedCopy(role)
    local name = (ns.db.gear.setRoles and ns.db.gear.setRoles[role]) or K.SetName(ns:RoleName(role))
    local copies = ns.db.gear.setCopies
    local c = copies and copies[name]
    return (c and c.gone) and name or nil
end
-- Pure: a spec's set as the tick shows it: "set" (it has one), "deleted" (Flow has its
-- copy), "none". hasSet, deletedName: what's known.
function K.SetState(hasSet, deletedName)
    if hasSet then return "set" end
    if deletedName then return "deleted" end
    return "none"
end
-- Makes a spec's set where there's none: its deleted set back from Flow's copy when there
-- is one (the pieces you chose), else built from your bags. done(ok, text).
function K:MakeSet(role, done)
    local name = K.DeletedCopy(role)
    if name and ns.setCopies and ns.setCopies.Restore then return ns.setCopies.Restore(name, done) end
    return K:Build(role, done)
end
-- A tick was set. noBuild: don't make the game's set for it.
function K:Tick(role, on, noBuild)
    ns.db.gear.keepSet = ns.db.gear.keepSet or {}
    ns.db.gear.keepSet[role] = on and true or false
    changed()
    K:Refresh()
    if on and not noBuild and K.autoBuild and G.sets:HasEquipmentManager() and not G.sets:GameSet(role) then
        -- (0.35.573: said, so a tick that makes a set isn't a surprise: "if you click keep set
        -- for, then it will build the set. So that's not intuitive.")
        local label = ns:RoleName(role)
        ns:Print(K.DeletedCopy(role) and string.format("Keeping %s: its set was deleted, so Flow brings it back from its copy.", label)
            or string.format("Keeping %s: it has no gear set yet, so Flow builds one from your bags.", label))
        K:MakeSet(role)
    end
end

-------------------------------------------------------------------------------
-- The game's equipment sets
-------------------------------------------------------------------------------

-- Pure: the set's name (the game allows 16 letters).
function K.SetName(specName) return tostring(specName or "Flow"):sub(1, 16) end

-- Pure: of things in your bags that are better for a spec, the best one a
-- kind of slot. cands: { { link, loc, diff } } -> the picks, best first.
function K.Best(cands, min)
    local byLoc, out = {}, {}
    for _, c in ipairs(cands or {}) do
        -- (empty: it would fill a slot the spec has nothing in, 0.35.388: a relic scores 0 and is still worth wearing.)
        if c.link and c.loc and ((c.diff or 0) >= (min or K.MIN_DIFF) or (c.empty and (c.diff or 0) >= 0)) then
            local cur = byLoc[c.loc]
            if not cur or c.diff > cur.diff then byLoc[c.loc] = c end
        end
    end
    for _, c in pairs(byLoc) do out[#out + 1] = c end
    table.sort(out, function(a, b)
        if a.diff ~= b.diff then return a.diff > b.diff end
        return tostring(a.link) < tostring(b.link)
    end)
    return out
end

-- Pure (26.52.83): the slot a piece goes in: the weaker of its two, but never one the set leaves alone.
-- -> slot, or nil when the set leaves all of its slots alone
function K.SlotFor(slots, weaker, ignored)
    if weaker and not (ignored and ignored[weaker]) then return weaker end
    for _, s in ipairs(slots or {}) do if not (ignored and ignored[s]) then return s end end
    return nil
end
-- What's in your bags that you can wear now and is better for this spec: { { link, loc, diff, empty, slot, bag, bagSlot, wornSlot } }.
--   opts (26.52.83, SetChange.lua): skip(bag, slot) -> a thing that won't be in your bags; worn: { { link, slot } } things that will be
function K.Wants(role, opts)
    local D, cands = ns.disposition, {}
    if not (D and D.EachBagItem) then return cands end
    opts = opts or {}
    local level = UnitLevel("player") or 1
    local SN = ns.sellNotWear
    local gs = G.sets:GameSet(role)
    local ignored = gs and gs.ignored
    local function look(link, bag, bagSlot, wornSlot)
        local ok, g = pcall(G.Compare, G, link)
        if ok and g and g.canUse and g.item and g.diffs and (g.item.minLevel or 0) <= level
            and not (bag and SN and SN.NotToWear(bag, bagSlot, link)) then   -- (26.52.76: not one you sell, or Flow asks about first)
            local slot = K.SlotFor(g.item.slots, G:WeakerSlot(g.item, role), ignored)
            if not slot then return end
            local empty = G.EmptySlot and G.EmptySlot(g.item, function(s) return G:CompareLink(role, s) end, function(l) return G:Describe(l) end) or false
            cands[#cands + 1] = { link = link, loc = g.item.equipLoc, diff = g.diffs[role] or 0, empty = empty,
                slot = slot, id = tonumber(link:match("item:(%d+)")), bag = bag, bagSlot = bagSlot, wornSlot = wornSlot }
        end
    end
    D:EachBagItem(function(bag, slotNo, link)
        if not (opts.skip and opts.skip(bag, slotNo)) then look(link, bag, slotNo) end
    end)
    for _, w in ipairs(opts.worn or {}) do look(w.link, nil, nil, w.slot) end
    return K.Best(cands)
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

-- Saves what you're wearing as this spec's set in the game (a new set named
-- after the spec, or the one the spec already has). -> the set's name, or nil and why.
function K.Save(role)
    if not G.sets:HasEquipmentManager() then return nil, "this game has no equipment sets" end
    if InCombatLockdown() then return nil, "in a fight" end
    local has = G.sets:GameSet(role)
    local name = has and has.name or K.SetName(ns:RoleName(role))
    -- A spec's set gets its spec's picture (0.35.375: "feral cat should have a cat icon"), else your chest's.
    -- (0.35.376: or the default you set for sets of that name.)
    local specIcon = ns.setRecipes and ns.setRecipes.GameIcon((ns.setRecipes.DefaultFor(name, ns:RoleIconPath(role)))) or nil
    local icon = specIcon or (GetInventoryItemTexture and (GetInventoryItemTexture("player", 5) or GetInventoryItemTexture("player", 16))) or 134400
    local id = has and has.id or (CE.GetEquipmentSetID and CE.GetEquipmentSetID(name)) or nil
    local ok, err
    -- (26.52.83: the slots it leaves alone stay left alone: a plain save would have put them all back in.)
    if id then ok, err = ns.setEdit.SaveInto(id, (ns.setChange.Ignored(id)))
    else ok, err = pcall(CE.CreateEquipmentSet, name, icon) end
    if not ok then
        ns:Log("gear", string.format("saving the %s set failed: %s", name, tostring(err)))
        return nil, tostring(err)
    end
    ns.db.gear.setRoles[role] = name
    G.sets:Refresh()
    changed()
    ns:Log("gear", string.format("%s the game's set '%s' for %s from what you wear", id and "updated" or "made", name, role))
    return name
end

-- Makes (or brings up to date) the game's set for a spec. For the spec
-- you're wearing: what you wear. For another: puts on what's better for it
-- from your bags, saves, and puts your own back on. done(ok, text) at the end.
function K:Build(role, done)
    done = done or function(_, text) if text then ns:Print(text) end end
    if not G.sets:HasEquipmentManager() then return done(false, "This game has no equipment sets to build.") end
    if InCombatLockdown() then return done(false, "Flow builds gear sets out of a fight.") end
    if K.building then return done(false, "Flow is still building your " .. ns:RoleName(K.building) .. " set.") end
    local label = ns:RoleName(role)
    local worn = K.WornRole()
    if role == worn then
        local name, why = K.Save(role)
        return done(name ~= nil, name and string.format("Your %s set is what you're wearing now (the game's set '%s').", label, name)
            or ("Couldn't save your " .. label .. " set: " .. tostring(why)))
    end
    local wants = K.Wants(role)
    if #wants == 0 then
        local name, why = K.Save(role)
        return done(name ~= nil, name and string.format("Nothing in your bags is better for %s than what you wear: the game's set '%s' is what you wear now.", label, name)
            or ("Couldn't save your " .. label .. " set: " .. tostring(why)))
    end
    if not equip then return done(false, "This game doesn't let Flow put gear on.") end
    -- What to come back to: your own set in the game (made now if it has none).
    if not G.sets:GameSet(worn) then K.Save(worn) end
    local back = G.sets:GameSet(worn)
    local before = {}
    for slot = 1, 19 do before[slot] = GetInventoryItemLink("player", slot) end
    K.building = role
    ns:Log("gear", string.format("building the %s set: putting on %d piece(s)", role, #wants))
    for i, w in ipairs(wants) do
        C_Timer.After((i - 1) * K.STEP, function()
            if K.building == role and not InCombatLockdown() then pcall(equip, w.link, w.slot) end
        end)
    end
    C_Timer.After((#wants - 1) * K.STEP + K.SETTLE, function()
        if InCombatLockdown() then
            K.building = nil
            return done(false, string.format("A fight started while Flow was building your %s set: it isn't saved, and you may be wearing some of it.", label))
        end
        local name, why = K.Save(role)
        C_Timer.After(0.5, function()
            if not InCombatLockdown() then
                if back and CE.UseEquipmentSet then pcall(CE.UseEquipmentSet, back.id)
                else for slot = 1, 19 do if before[slot] then pcall(equip, before[slot], slot) end end end
            end
            K.building = nil
            C_Timer.After(K.SETTLE, function() G.sets:Refresh(); changed(); K:Refresh() end)
            done(name ~= nil, name and string.format("Built your %s set (the game's set '%s') with %d piece(s) from your bags, and put your own gear back on.", label, name, #wants)
                or ("Couldn't save your " .. label .. " set: " .. tostring(why)))
        end)
    end)
end

-- Every ticked spec, one after the other: the one you wear first.
function K:BuildAll()
    local worn, queue = K.WornRole(), {}
    if K.Keeps(worn) then queue[#queue + 1] = worn end
    for _, role in ipairs(G.ROLES) do
        if role ~= worn and K.Keeps(role) then queue[#queue + 1] = role end
    end
    local function nextOne(i)
        local role = queue[i]
        -- (After your specs: the other sets Flow can build, Fishing: SetRecipes.lua.)
        if not role then
            if ns.setRecipes then ns.setRecipes.BuildOffered() end
            return
        end
        -- (0.35.573: a spec whose set was deleted gets it back from Flow's copy, not a new one.)
        local make = (not G.sets:GameSet(role) and K.DeletedCopy(role)) and K.MakeSet or K.Build
        make(K, role, function(ok, text)
            if text then ns:Print(text) end
            if ok then C_Timer.After(K.SETTLE + 0.5, function() nextOne(i + 1) end) end
        end)
    end
    nextOne(1)
    return #queue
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

-- Puts on what's in your bags that's better for this spec than what you wear,
-- and saves the spec's set. For right after its set went on. done(ok, text).
function K:TopUp(role, done)
    done = done or function(_, text) if text then ns:Print(text) end end
    if InCombatLockdown() or ns.setEdit.Busy() or not equip then return done(false) end
    local wants = K.Wants(role)
    if #wants == 0 then return done(true) end     -- (nothing better: the set is as good as your bags allow)
    K.topping = role
    local links = {}
    for i, w in ipairs(wants) do
        links[#links + 1] = w.link
        C_Timer.After((i - 1) * K.STEP, function()
            if K.topping == role and not InCombatLockdown() then pcall(equip, w.link, w.slot) end   -- (its slot: the weaker ring, as the tooltip said)
        end)
    end
    ns:Log("gear", string.format("topping up the %s set: putting on %d piece(s)", role, #wants))
    C_Timer.After((#wants - 1) * K.STEP + K.SETTLE, function()
        K.topping = nil
        if InCombatLockdown() then return done(false, "A fight started while Flow was bringing your " .. ns:RoleName(role) .. " set up to date: it isn't saved.") end
        local name, why = K.Save(role)
        K:Refresh()
        if ns.setIcons then ns.setIcons.Refresh() end
        done(name ~= nil, name and K.TopUpText(ns:RoleName(role), links) or ("Couldn't save your " .. ns:RoleName(role) .. " set: " .. tostring(why)))
    end)
end

-- A set's icon was clicked and the set asked for (SetIcons.lua): which spec
-- you're in now, and its set brought up to date once the pieces are on.
function K.Clicked(setName)
    local role = K.RoleOfSet(setName)
    ns.db.gear.onRole = role      -- (nil for a set that isn't a spec's: Fishing)
    K.clicks = (K.clicks or 0) + 1   -- (a later click, or a test, calls off an earlier one's top-up)
    local mine = K.clicks
    if not (role and K.FollowOn()) then return false end
    C_Timer.After(K.SETTLE, function()
        if K.clicks == mine and ns.db.gear.onRole == role then K:TopUp(role) end
    end)
    return true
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
        local name = K.Save(role)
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
            local ok, err = pcall(K.Follow)
            if not ok then ns:Log("gear", "set follow: " .. tostring(err)) end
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
    bar.ticks = {}
    for _, role in ipairs(G.ROLES) do
        local cb = CreateFrame("CheckButton", nil, bar, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("LEFT", x, 0)
        cb.role = role
        cb.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.label:SetPoint("LEFT", cb, "RIGHT", 0, 0)
        cb.label:SetText(ns:RoleName(role))
        cb:SetScript("OnClick", function(self)
            if self.role == ns:LevelingRole() then self:SetChecked(true) return end   -- (the spec you level as is always kept)
            K:Tick(self.role, self:GetChecked() and true or false)
        end)
        cb:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOPLEFT")
            GameTooltip:AddLine("Keep set for " .. ns:RoleName(self.role), 1, 1, 1)
            if self.role == ns:LevelingRole() then
                GameTooltip:AddLine("The spec you level as: always kept (/flow spec changes it).", 0.8, 0.8, 0.8, true)
            else
                GameTooltip:AddLine("Ticked: Flow keeps gear that's better for this spec, and what's in its set.", 0.8, 0.8, 0.8, true)
                GameTooltip:AddLine("Unticked: that gear is sold, auctioned or disenchanted like any other you don't need.", 0.8, 0.8, 0.8, true)
            end
            local name, from = G.sets:SetFor(self.role)
            local deleted = not name and K.DeletedCopy(self.role)
            GameTooltip:AddLine(name and ("Its set: " .. name .. " (" .. tostring(from) .. ").")
                or (deleted and ("Its set " .. deleted .. " was deleted (orange). Ticked, Build sets brings it back from Flow's copy; ticking it does too.")
                or "It has no set yet (grey). Ticking it builds one from your bags; so does Build sets."), 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bar.ticks[role] = cb
        x = x + 20 + (cb.label:GetStringWidth() or 50) + 8
    end
    bar.build = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    bar.build:SetText("Build sets")
    bar.build:SetSize(math.max(70, ((bar.build:GetFontString() and bar.build:GetFontString():GetStringWidth()) or 60) + 18), 20)
    bar.build:SetPoint("LEFT", x, 0)
    bar.build:SetScript("OnClick", function() K:BuildClick() end)
    bar.build:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine("Build sets", 1, 1, 1)
        GameTooltip:AddLine("Makes the game's own equipment set for each ticked spec (character window, Equipment Manager), named after the spec.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("The spec you're wearing: saved as it is. Another: Flow puts on what's better for it from your bags, saves the set, and puts your own gear back on. Out of a fight only.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    bar.build:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar:SetWidth(x + bar.build:GetWidth() + 6)
    bar:SetScript("OnShow", function() K:Refresh() end)
    return bar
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

-- /flow keepsets: how it stands (also in the diagnostics).
function K.Lines()
    local out = { "Keep set for (ticks on your bags" .. (K.On() and "" or ", row off") .. "):" }
    for _, role in ipairs(G.ROLES) do
        local name, from = G.sets:SetFor(role)
        local okW, wants = pcall(K.Wants, role)
        out[#out + 1] = string.format("  %s: %s; set: %s; better for it in your bags: %s", ns:RoleName(role),
            K.Keeps(role) and "kept" or "not kept", name and (name .. " (" .. tostring(from) .. ")") or "none",
            okW and tostring(#wants) or "?")
    end
    for _, role in ipairs(G.ROLES) do
        local okW, rows = pcall(K.WornRows, role)
        for _, r in ipairs(okW and rows or {}) do
            if r.pole or (r.worn or 0) < (r.set or 0) - 0.01 then
                out[#out + 1] = string.format("  %s: you wear something worse than its set in %s (%.1f against %.1f%s): the set isn't saved with it",
                    tostring(role), r.slot and ("slot " .. r.slot) or "your hands", r.worn or 0, r.set or 0, r.pole and ", a fishing pole" or "")
            end
        end
    end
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
