-- Self-tests for 26.52.121: which of a pair of slots a ring or trinket goes in, an upgrade held against what you have
-- on as well as your saved set, and what Flow says of gear for a spec you don't keep (Gear/Score.lua, KeepSets.lua).
local _, ns = ...
local with = ns.tests.With
local G, X, K, D = ns.gear, ns.actions, ns.keepSets, ns.disposition

-- What you have on and what your set has, stood in for (Flow's own functions only).
-- worn, set: { [slot] = link } (set nil: no saved set); items: { [link] = { score, stats, loc } }
local function wearing(worn, set, items, fn)
    local link = function(slot) return worn[slot] end
    local function item(l)
        local it = items[l]
        return it and { link = l, equipLoc = it.loc or "INVTYPE_TRINKET", slots = it.slots or { 13, 14 }, stats = it.stats or {}, minLevel = 1 }
    end
    with(G, "WornLink", link, function() with(G.sets, "Has", function() return set ~= nil end, function()
        with(G, "CompareLink", function(_, _, slot) return (set or worn)[slot] end, function()
            with(G, "Describe", function(_, l) return item(l) end, function()
                with(G, "Score", function(_, it) local s = items[it.link].score or 0 return { dps = s, heal = s, tank = s } end, function()
                    fn(item, function(l) return { item = item(l), canUse = true, scores = G:Score(item(l)) } end)
                end)
            end)
        end)
    end) end)
end

ns:Register("test", "gear: an empty one of a pair of slots is filled first, whatever the other one scores", function(t)
    -- The player's own: Dog Whistle on, nothing in the second trinket slot, both worth 0.
    local items = { whistle = { score = 0, stats = { SHADOW = 5 } }, cocoon = { score = 0 } }
    local worn = { [13] = "whistle" }
    wearing(worn, nil, items, function(item)
        t:eq(G:WeakerSlot(item("cocoon"), "dps", G.WornLink), 14, "the Cocoon goes in the empty slot, not over the Whistle")
        worn[13], worn[14] = nil, "whistle"
        t:eq(G:WeakerSlot(item("cocoon"), "dps", G.WornLink), 13, "the other way round: the first slot")
        worn[13], worn[14] = "cocoon", nil
        t:eq(G:WeakerSlot(item("whistle"), "dps", G.WornLink), 14, "and the Whistle beside the Cocoon")
        local base, what = G:EquippedScore(item("whistle"), "dps")
        t:ok(base == 0 and what == nil, "it's compared with the empty slot too, not with the Cocoon")
        worn[14] = "whistle"
        t:ok(not G.EmptySlot(item("cocoon"), G.WornLink, function(l) return item(l) end), "both on: nothing is empty")
        t:ok(G:RoleDiff(item("cocoon"), "dps", { dps = 0 }) < 0.5, "and neither is an upgrade over the other")
    end)
    local score = { a = -3, b = 4, c = 2 }
    local function scoreOf(l) return score[l] end
    t:eq(G.PickSlot({ 11, 12 }, function(s) return s == 11 and "a" or nil end, scoreOf), 12, "empty before one that scores below nothing")
    t:eq(G.PickSlot({ 11, 12 }, function(s) return s == 11 and "b" or "c" end, scoreOf), 12, "none empty: the weaker")
    t:eq(G.PickSlot({ 5 }, function() return "b" end, scoreOf), 5, "one slot: that one")
    t:eq(G.PickSlot(nil, function() end, scoreOf), nil, "no slots: none")
end)

ns:Register("test", "gear: an upgrade over your saved set isn't one when what you have on is better", function(t)
    local loc, slots = "INVTYPE_CHEST", { 5 }
    local items = { set = { score = 5, loc = loc, slots = slots }, on = { score = 12, loc = loc, slots = slots }, bag = { score = 8, loc = loc, slots = slots } }
    local worn = { [5] = "on" }
    wearing(worn, { [5] = "set" }, items, function(item, compared)
        t:ok(G:RoleDiff(item("bag"), "dps", { dps = 8 }) >= 0.5, "better than the set's vest")
        t:ok(not G:BeatsWorn(compared("bag"), "dps"), "but not than the one you have on: not put on")
        worn[5] = "bag"
        t:ok(G:BeatsWorn(compared("on"), "dps"), "the better one goes on over it, and that's the end of it")
        worn[5] = nil
        t:ok(G:BeatsWorn(compared("bag"), "dps"), "nothing on: it goes on")
    end)
    wearing({ [5] = "on" }, nil, items, function(_, compared)
        t:ok(G:BeatsWorn(compared("bag"), "dps"), "no saved set: it was held against what you wear already")
    end)
    -- Rings on other fingers than the set has them: the weaker one you have on makes way.
    local ring = { 11, 12 }
    local rings = { good = { score = 9, slots = ring }, weak = { score = 2, slots = ring }, new = { score = 6, slots = ring } }
    wearing({ [11] = "good", [12] = "weak" }, { [11] = "weak", [12] = "good" }, rings, function(item)
        t:eq(G:WeakerSlot(item("new"), "dps", G.WornLink), 12, "by what's on your fingers")
        t:eq(G:WeakerSlot(item("new"), "dps"), 11, "for the set itself, by the set's")
    end)
    -- Flow asks first about a pricey one only when it would go on.
    local SN = ns.sellNotWear
    t:eq(SN.BetterFor({ dps = 3, heal = 0 }, "dps", {}, false, true), nil, "behind what you wear: nothing to ask")
    t:eq(SN.BetterFor({ dps = 3, heal = 2 }, "dps", { "heal" }, false, true), "heal", "still better for another spec you keep")
    t:eq(SN.BetterFor({ dps = 3 }, "dps", {}, false), "dps", "as before")
end)

ns:Register("test", "gear: what Flow had you take off may still fill an empty slot", function(t)
    local items = { whistle = { score = 0 }, cocoon = { score = 0 } }
    local worn = { [13] = "cocoon" }
    with(X, "replaced", { [101] = { by = 202, at = GetTime(), slot = 13 } }, function()
        wearing(worn, nil, items, function(item)
            t:ok(not X.IsLoop(101, item("whistle")), "the second slot is empty: nothing comes off, no loop")
            worn[14] = "cocoon"
            t:ok(X.IsLoop(101, item("whistle")), "both full: held back")
            t:ok(X.IsLoop(101, nil), "not known what it is: held back")
            t:ok(not X.IsLoop(303, item("whistle")), "another item: as before")
        end)
    end)
    with(D, "EachBagItem", function() end, function()
        t:eq(X.EquipInto(999701, 13), false, "pressed twice: it's no longer in your bags, so it isn't moved")
    end)
end)

ns:Register("test", "gear: a piece of a set you don't keep says so when it's sold", function(t)
    t:eq(K.NotKeptText({ "Restoration" }, { "Restoration" }), "in your Restoration set, which you don't keep (\"Keep set for\" on your bags)", "a piece of the set")
    t:eq(K.NotKeptText({}, { "Restoration" }), "better only for Restoration, which you don't keep gear for (\"Keep set for\" on your bags)", "better for that spec")
    t:eq(K.NotKeptText({}, {}, { "PvP" }), "in your PvP set, which Flow doesn't keep gear for", "a set that is no spec's: no tick to name")
    t:eq(K.NotKeptText({}, {}), nil, "neither: the words as before")
    local list = { PvP = { items = { [11] = 7001 } }, Old = { gone = 1, items = { [11] = 7001 } } }
    t:eq(table.concat(ns.setCopies.SetsOf(list, 7001), ","), "PvP", "the sets you have")
    t:eq(table.concat(ns.setCopies.DeletedOf(list, 7001), ","), "Old", "and the deleted ones")
    -- The rules and the tooltip say it.
    local link = "|cff1eff00|Hitem:999701::::::::|h[Test Ring]|h|r"
    local rule = ns:Get("disposition", "unneededGear").check
    local item = { link = link, quality = 2, sellPrice = 8630, bound = true, gear = { canUse = true, diffs = { dps = 0, heal = 0, tank = 0 } } }
    local why = K.NotKeptText({ "Restoration" })
    with(ns.api, "Skill", function() return nil end, function()
        with(K, "NotKept", function() return why end, function()
            local v = rule(item)
            t:ok(v.action == "sell" and v.reason == why, "sold, and why: " .. tostring(v.reason))
            with(G, "TooltipLines", function() return {} end, function()
                t:ok(G.NoBetterText(link):find(why, 1, true), "the tooltip too")
            end)
            t:ok(D.BoeReason(28000, 2520, 0.05, nil, nil, why):find("bind on equip, " .. why, 1, true), "and the auction house's list")
        end)
        with(K, "NotKept", function() return nil end, function()
            t:eq(rule(item).reason, "not better than your gear for any role", "in no set: as before")
        end)
    end)
    -- From the ticks and the sets.
    local main = ns:LevelingRole()
    local other = main == "heal" and "dps" or "heal"
    with(G.sets, "RolesContaining", function() return { main, other } end, function()
        with(K, "Keeps", function(role) return role == main end, function()
            t:eq(K.NotKept(link), K.NotKeptText({ ns:RoleName(other) }), "only the set that isn't kept is named")
        end)
        with(K, "Keeps", function() return true end, function() t:eq(K.NotKept(link), nil, "both kept: nothing to say") end)
    end)
end)
