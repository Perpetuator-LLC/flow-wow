-- Self-tests for 26.52.126: a click on a spec's set icon puts on everything that's better, and what stays behind is
-- said with why (Gear/KeepSets.lua K.Plan, SetChange.lua, SetIcons.lua, SellNotWear.lua).
-- "I still see items that are upgrades for that. So like cat, I would expect all my best cat gear to be put on, and it's not."
local _, ns = ...
local with = ns.tests.With
local G, K, D, SX, SI, SN, SE = ns.gear, ns.keepSets, ns.disposition, ns.setChange, ns.setIcons, ns.sellNotWear, ns.setEdit

-- Your bags, your gear and one saved set, stood in for (Flow's own functions only). Everything has a number.
-- w: { items = { [id] = { score, loc, slots, level, train, price, choice } }, worn = { [slot] = id }, bags = { id, ... },
--   set = { items, ignored } (nil: no saved set), bank = { id, ... }, nothing = true: an empty slot gives no value at all }
local function link(id) return id and "|cff1eff00|Hitem:" .. id .. "::::|h[Thing " .. id .. "]|h|r" end
local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end
local LOCS = { INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPON = { 16 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HEAD = { 1 } }
local function world(w, fn)
    local function item(l)
        local it = w.items[idOf(l)]
        return it and { link = l, equipLoc = it.loc, slots = LOCS[it.loc], stats = {}, minLevel = it.level or 1, classID = 4, subclassID = 0 }
    end
    local function scores(it) local s = w.items[idOf(it.link)].score return { dps = s, heal = s, tank = s } end
    local function wornLink(s)
        if w.nothing and not w.worn[s] then return end
        return link(w.worn[s])
    end
    local set = w.set and { id = 7, name = "Cat Test", items = w.set.items, ignored = w.set.ignored or {} }
    local list = {
        { D, "EachBagItem", function(_, each) for i, id in ipairs(w.bags) do each(0, i, link(id)) end end },
        { D, "Choice", function(id) return w.items[id] and w.items[id].choice end },
        { G, "WornLink", wornLink },
        { G, "Describe", function(_, l) return item(l) end },
        { G, "Score", function(_, it) return scores(it), {} end },
        { G, "CanUse", function() return true end },
        { G, "BestPartner", function(_, it, role)
            for _, id in ipairs(w.bags) do
                local o = w.items[id]
                if (G.MAIN_1H[it.equipLoc] and G.OFF[o.loc]) or (G.OFF[it.equipLoc] and G.MAIN_1H[o.loc]) then return o.score, link(id), role end
            end
        end },
        { G, "Weigh", function(_, l)   -- (26.53.182: a plan asks what a thing is and scores, not what it gains)
            if w.weighed then w.weighed(l) end
            local it = item(l)
            if not it then return nil end
            local o = w.items[idOf(l)]
            return { item = it, canUse = not o.train, needsTraining = o.train and true or nil, skill = o.train, scores = scores(it) }
        end },
        { ns.bagIcons, "SlotsAgain", function() end },
        { ns.banker, "GridAgain", function() end },
        { G, "CompareLink", function(_, _, s) if set and not set.ignored[s] then return link(set.items[s]) end return wornLink(s) end },
        { G.sets, "GameSet", function() return set end },
        { G.sets, "Has", function() return set ~= nil end },
        { G.sets, "Link", function(_, _, s)
            if w.nothing and not (set and set.items[s]) then return end
            return set and link(set.items[s])
        end },
        { SN, "NotToWear", function(_, _, l)
            local o = w.items[idOf(l)]
            if o.choice == "list" then return "yours" end
            if o.price and o.choice ~= "wear" then return "ask", { price = o.price, net = o.price, counts = o.price } end
        end },
        { K, "BankGear", function() local out = {} for i, id in ipairs(w.bank or {}) do out[i] = link(id) end return out end },
        { K, "RoleOfSet", function(name) return name == "Cat Test" and "dps" or nil end },
        { K, "CountRoles", function() return { "dps" } end },
        { K, "IsGear", function(id) return w.items[id] ~= nil end },
        { SX, "Read", function(s, pace)
            local d = { set = s.name == "Cat Test" and set and set.items or {}, ignored = set and set.ignored or {}, worn = {}, bags = {}, on = s.worn,
                two = function(p) local o = w.items[p.id] return o ~= nil and o.loc == "INVTYPE_2HWEAPON" end }
            for slot, id in pairs(w.worn) do d.worn[slot] = { id = id, link = link(id) } end
            for i, id in ipairs(w.bags) do d.bags[i] = { id = id, link = link(id), bag = 0, slot = i } end
            SX.Ups(d, "dps", pace)
            return d
        end },
    }
    local function nest(i)
        if not list[i] then K.ForgetMarks() return fn() end
        with(list[i][1], list[i][2], list[i][3], function() nest(i + 1) end)
    end
    local follow, onRole, clicks, said = ns.db.gear.setFollow, ns.db.gear.onRole, ns.db.gear.setClicks, K.saidStay
    ns.db.gear.setFollow, ns.db.gear.setClicks, K.saidStay = nil, {}, {}
    local ok, err = pcall(nest, 1)
    ns.db.gear.setFollow, ns.db.gear.onRole, ns.db.gear.setClicks, K.saidStay = follow, onRole, clicks, said
    K.ForgetMarks()
    if not ok then error(err, 0) end
end
-- The arrows' lists are made over frames (26.53.182): now, for a test.
local function marksNow() K.AskMarks("dps").Rush() end
-- A list as one line: "102>12 103>11"
local function say(list, why)
    local out = {}
    for _, p in ipairs(list) do out[#out + 1] = p.id .. ">" .. tostring(p.slot) .. (why and " " .. tostring(p.why) or "") end
    table.sort(out)
    return table.concat(out, ", ")
end
local function dps() return ns:ClassData() and ns:ClassData().roleRules and ns:ClassData().roleRules.dps or {} end

ns:Register("test", "gear sets: a click puts on both better rings, one of a robe and a vest, and never a third", function(t)
    local items = { [101] = { score = 3, loc = "INVTYPE_FINGER" }, [102] = { score = 5, loc = "INVTYPE_FINGER" }, [103] = { score = 9, loc = "INVTYPE_FINGER" },
        [104] = { score = 8, loc = "INVTYPE_FINGER" }, [105] = { score = 6, loc = "INVTYPE_FINGER" },
        [201] = { score = 4, loc = "INVTYPE_CHEST" }, [202] = { score = 7, loc = "INVTYPE_ROBE" }, [203] = { score = 9, loc = "INVTYPE_CHEST" },
        [301] = { score = 0, loc = "INVTYPE_TRINKET" }, [302] = { score = 0, loc = "INVTYPE_TRINKET" } }
    local mine = { [11] = 101, [12] = 102, [5] = 201 }
    local w = { items = items, worn = mine, set = { items = mine }, bags = { 103, 104, 105, 202, 203, 301, 302 } }
    world(w, function()
        local on, stay = K.Plan("dps")
        t:eq(say(on), "103>11, 104>12, 203>5, 301>13, 302>14", "both rings, the better chest piece alone, a trinket in each empty slot")
        t:eq(#stay, 0, "nothing is held back")
        t:eq(say((K.View("dps"))), say(on), "the icon's list is the same")
        t:eq(say((K.Plan("dps", { linkOf = G.WornLink }))), say(on), "and the click's")
        marksNow()
        local states = K.MarkStates({ dps = 6 }, "0:1", 103)
        t:eq(states and states.dps, "up", "a ring that goes on: the green arrow")
        states = K.MarkStates({ dps = 3 }, "0:3", 105)
        t:eq(states and states.dps, "same", "the third ring, beaten by the two: no arrow, for no click puts it on")
        t:eq(K.MarkStates({ dps = -3 }, "0:3", 105), nil, "worse: its own mark")
    end)
    -- One good ring and one weak one: only the weak one makes way.
    world({ items = items, worn = { [11] = 103, [12] = 101 }, bags = { 102, 104 } }, function()
        t:eq(say((K.Plan("dps"))), "104>12", "the weaker finger")
    end)
end)

ns:Register("test", "gear sets: a staff or a one-hander with its shield, whichever is better, not one after the other", function(t)
    if dps().noOffhand then return end
    local items = { [401] = { score = 10, loc = "INVTYPE_2HWEAPON" }, [402] = { score = 8, loc = "INVTYPE_WEAPON" }, [403] = { score = 6, loc = "INVTYPE_SHIELD" },
        [404] = { score = 12, loc = "INVTYPE_2HWEAPON" }, [405] = { score = 20, loc = "INVTYPE_2HWEAPON" } }
    world({ items = items, worn = { [16] = 401 }, bags = { 402, 403, 404 } }, function()
        t:eq(say((K.Plan("dps"))), "402>16, 403>17", "14 together beats the staff's 12")
    end)
    world({ items = items, worn = { [16] = 402, [17] = 403 }, bags = { 404 } }, function() t:eq(say((K.Plan("dps"))), "", "12 doesn't beat the two") end)
    world({ items = items, worn = { [16] = 401 }, bags = { 402, 403, 405 } }, function() t:eq(say((K.Plan("dps"))), "405>16", "the best staff, and nothing after it") end)
end)

ns:Register("test", "gear sets: a ring of the set's own isn't an upgrade for its other finger", function(t)
    -- Seal of Sylvanas, in the Bear set, lay in the bags while the cat gear was on: "+5 for Bear".
    local items = { [101] = { score = 3, loc = "INVTYPE_FINGER" }, [102] = { score = 9, loc = "INVTYPE_FINGER" }, [103] = { score = 1, loc = "INVTYPE_FINGER" } }
    local w = { items = items, worn = { [11] = 101, [12] = 103 }, set = { items = { [11] = 101, [12] = 102 } }, bags = { 102 } }
    world(w, function()
        with(ns.api, "Count", function() return 1 end, function()
            t:eq((G:RoleDiff({ link = link(102), equipLoc = "INVTYPE_FINGER", slots = { 11, 12 }, stats = {} }, "dps", { dps = 9 })), 0, "no gain: it's in the set already")
        end)
        with(ns.api, "Count", function() return 2 end, function()
            t:ok(G:RoleDiff({ link = link(102), equipLoc = "INVTYPE_FINGER", slots = { 11, 12 }, stats = {} }, "dps", { dps = 9 }) > 5, "a second one like it is")
        end)
        t:eq(say((K.Plan("dps"))), "", "nothing beside the set's own")
        local rows = SX.For({ id = 7, name = "Cat Test" })
        t:ok(#rows == 1 and rows[1].id == 102 and rows[1].slot == 12 and not rows[1].up, "a click puts it on as the set's piece")
        w.set.items = { [11] = 102 }
        t:eq(say((K.Plan("dps"))), "", "the set's other finger is empty: its own ring still isn't one for it")
    end)
end)

ns:Register("test", "gear sets: what's better and stays behind is listed, each with why", function(t)
    local ring = "INVTYPE_FINGER"
    local items = { [101] = { score = 3, loc = ring }, [102] = { score = 3, loc = ring }, [103] = { score = 9, loc = ring, price = 100000 },
        [104] = { score = 9, loc = "INVTYPE_HEAD" }, [105] = { score = 9, loc = "INVTYPE_CHEST", level = 900 },
        [106] = { score = 9, loc = "INVTYPE_2HWEAPON", train = "Staves" }, [107] = { score = 7, loc = ring }, [108] = { score = 9, loc = "INVTYPE_TRINKET", choice = "list" },
        [109] = { score = 2, loc = ring, price = 100000 }, [110] = { score = 4, loc = "INVTYPE_HEAD" } }
    local w = { items = items, worn = { [1] = 110, [11] = 101, [12] = 102 }, set = { items = { [11] = 101, [12] = 102 }, ignored = { [1] = true } },
        bags = { 103, 104, 105, 106, 108, 109 }, bank = { 107, 101 } }
    world(w, function()
        local on, stay = K.Plan("dps")
        t:eq(#on, 0, "none of them goes on")
        t:eq(say(stay, true), "103>11 ask, 104>1 slot, 105>5 level, 106>16 train, 107>11 bank, 108>13 yours", "each with its reason; a worse one, and the set's own in the bank, aren't named")
        t:eq(stay[1].why, "ask", "what you can do something about comes first")
        t:eq(K.WhyText(stay[1]), "it binds when worn, and sells for about 10g at the auction house", "its price")
        local said = {}
        with(ns, "Print", function(_, s) said[#said + 1] = s end, function()
            t:eq(K.SayStay("dps", stay), 5, "said once, but for what you chose to sell yourself")
            t:eq(K.SayStay("dps", stay), 0, "and not again at the next click")
        end)
        t:ok(said[1]:find("Thing 103", 1, true) and said[1]:find("it stays in your bags: it binds when worn", 1, true) and said[1]:find("Choose in Flow Improvements, or here: ", 1, true)
            and said[1]:find("|Haddon:Flow:wear:103|h", 1, true), "with the choice to click: " .. said[1])
        t:ok(table.concat(said, "\n"):find("it stays in your bank: take it out", 1, true) ~= nil, "one in the bank is in the bank")
        for _, words in ipairs({ "it needs level 900", "you haven't trained Staves", "leaves that slot alone" }) do t:ok(table.concat(said, "\n"):find(words, 1, true) ~= nil, words) end
        marksNow()
        local states = K.MarkStates({ dps = 6 }, "0:1", 103)
        t:eq(states and states.dps, "wait", "the mark in your bags: it waits")
        with(ns.api, "Count", function() return 1 end, function()
            local text = K.WaitText(103, { dps = 6 })
            t:ok(text and text:find("Waits", 1, true) and text:find("Flow Improvements", 1, true), "its tooltip too: " .. tostring(text))
            t:eq(K.WaitText(105, { dps = 9 }), nil, "too high a level has its own words there")
        end)
        -- You choose to wear it: nothing holds it.
        items[103].choice = "wear"
        K.ForgetMarks()
        t:eq(say((K.Plan("dps"))), "103>11", "chosen: the next click takes it")
        t:eq(K.MarkStates({ dps = 6 }, "0:1", 103).dps, "wait", "its arrow stays as it was until the new list is there")
        marksNow()
        t:eq(K.MarkStates({ dps = 6 }, "0:1", 103).dps, "up", "and then it's green")
    end)
end)

-- (26.53.182) "bags: marks on the slots: slots, a few each frame, 40 ms of 51": the plan of a set was one piece of work, in
-- the turn of the first slot that asked for its arrow.
ns:Register("test", "gear sets: a set's plan made over frames looks at one thing between two rests, and ends the same", function(t)
    local items, bags, mine = {}, {}, { [11] = 101, [12] = 102, [5] = 201 }
    items[101], items[102], items[201] = { score = 3, loc = "INVTYPE_FINGER" }, { score = 5, loc = "INVTYPE_FINGER" }, { score = 4, loc = "INVTYPE_CHEST" }
    for i = 1, 6 do
        items[300 + i], items[400 + i] = { score = 2 + i, loc = "INVTYPE_FINGER" }, { score = 2 + i, loc = "INVTYPE_CHEST", level = i == 6 and 900 or nil }
        bags[#bags + 1] = 300 + i
        bags[#bags + 1] = 400 + i
    end
    local weighed, looked, most, rests = 0, 0, 0, 0
    world({ items = items, worn = mine, set = { items = mine }, bags = bags, weighed = function() weighed = weighed + 1 end }, function()
        local onAll, stayAll = K.View("dps")
        local diff = G.RoleDiff
        with(G, "RoleDiff", function(...) looked = looked + 1 return diff(...) end, function()
            with(G, "Compare", function() error("the gains over what you wear aren't asked for") end, function()
                local go, done, on, stay
                weighed = 0
                local h = ns.perf.Spread("test: a set's plan", function(breathe)
                    local function rest()
                        most, weighed, looked, rests = math.max(most, weighed + looked), 0, 0, rests + 1
                        breathe()
                    end
                    return K.View("dps", { breathe = rest, seen = {} })
                end, function(ok, a, b) done, on, stay = ok, a, b end, function(_, fn) go = fn end)
                h.ms = -1   -- (it stops at every rest: this finds one inside a pcall, which the game can't do)
                for _ = 1, 500 do if h.over then break end go() end
                t:ok(h.over and done, "it came to its end: " .. tostring(on))
                if not done then return end
                t:eq(say(on), say(onAll), "the same goes on")
                t:eq(say(stay, true), say(stayAll, true), "and the same stays")
                t:ok(h.slices > 30 and rests >= h.slices - 1, "over many frames: " .. h.slices)
            end)
        end)
    end)
    t:eq(most, 1, "one thing weighed or held against a slot at a time")
end)

-- (26.53.3) "looking through your real bags doesn't error" failed in the game: for a slot with nothing in it the game may
-- give no value at all, and tostring() of that is an error.
ns:Register("test", "gear sets: a slot you wear nothing in doesn't stop the look for better pieces", function(t)
    local ring = "INVTYPE_FINGER"
    local items = { [101] = { score = 3, loc = ring }, [102] = { score = 9, loc = ring }, [201] = { score = 4, loc = "INVTYPE_CHEST" }, [202] = { score = 7, loc = "INVTYPE_CHEST" } }
    -- One ring on, the other finger, the shirt and the rest empty; the set has more than you wear.
    local w = { nothing = true, items = items, worn = { [11] = 101 }, set = { items = { [11] = 101, [5] = 201 } }, bags = { 102, 201, 202 } }
    world(w, function()
        local ok, on = t:runs("the set's plan", K.Plan, "dps")
        t:eq(ok and say(on), "102>12, 202>5", "the ring in the empty finger, the better chest piece")
        t:runs("what it wants", K.Wants, "dps")
        with(ns.api, "Count", function() return 1 end, function()
            t:runs("is a ring one of the set's own", G.InOwnPair, G, { link = link(102), slots = { 12, 11 } }, "dps")
        end)
        local okW, went, off = pcall(K.WentOn, { { id = 101, slot = 11 }, { id = 102, slot = 12 } }, G.WornLink)
        t:ok(okW and #went == 1 and #off == 1 and off[1].id == 102, "a click's piece the game didn't put in an empty slot is told from one that's on: " .. tostring(went))
    end)
    t:eq(G.IdOf(link(102)), 102, "a link's number")
    t:eq(G.IdOf(nil), nil, "of nil, none")
    t:eq(G.IdOf((function() end)()), nil, "of nothing at all, none")
    -- The game's own answers, whatever you wear: one value for every slot, a link or nil.
    for slot = 1, 19 do
        local n = select("#", G.WornLink(slot))
        if n ~= 1 then t:ok(false, string.format("what you wear in slot %d: %d values", slot, n)) end
        for _, role in ipairs(G.ROLES) do
            n = select("#", G:CompareLink(role, slot))
            if n ~= 1 then t:ok(false, string.format("what %s is held against in slot %d: %d values", role, slot, n)) end
        end
    end
    t:eq(K.EmptyAnswer(function() end, "player"), "nothing at all (slot 1)", "the diagnostics tell nothing at all")
    t:eq(K.EmptyAnswer(function(_, s) return s < 4 and "a link" or nil end, "player"), "nil (slot 4)", "from nil")
end)

ns:Register("test", "gear sets: the set follows a better piece you put on, with a slot empty", function(t)
    if InCombatLockdown() then return end
    local ring = "INVTYPE_FINGER"
    local items = { [101] = { score = 3, loc = ring }, [102] = { score = 9, loc = ring }, [103] = { score = 5, loc = ring } }
    -- 102 went on over the set's 101, which is in your bags now.
    local w = { nothing = true, items = items, worn = { [11] = 102 }, set = { items = { [11] = 101 } }, bags = { 101 } }
    local held, saved, said = K.heldFor, {}, {}
    world(w, function()
        ns.db.gear.onRole = "dps"
        local parts = {
            { G.sets, "HasEquipmentManager", function() return true end }, { SE, "Busy", function() return false end }, { K, "SetOn", function() return nil end },
            { K, "WornWorse", function() return 0 end }, { SI, "Refresh", function() end }, { ns, "Print", function(_, s) said[#said + 1] = s end },
            { SX, "Worn", function() local o = {} for s, id in pairs(w.worn) do o[s] = { id = id, link = link(id) } end return o end },
            { K, "Save", function(role, slots) saved[#saved + 1] = role .. (slots[11] and " 11" or "") return "Cat Test" end },
        }
        local function nest(i)
            if parts[i] then return with(parts[i][1], parts[i][2], parts[i][3], function() nest(i + 1) end) end
            t:runs("your gear changed", K.Follow)
            t:eq(table.concat(saved, ","), "dps 11", "the set is saved with the ring")
            t:ok(said[1] and said[1]:find("set now has what you're wearing", 1, true), "and it's said: " .. tostring(said[1]))
            -- Something better still in your bags: the set waits for that.
            w.bags = { 101, 103 }
            w.worn, w.set.items = { [11] = 101 }, { [11] = 101 }
            t:runs("with a better one in your bags", K.Follow)
            t:eq(#saved, 1, "not saved again")
        end
        nest(1)
    end)
    K.heldFor = held
end)

ns:Register("test", "click: a set's icon says what stays, puts the rest on, saves the set and keeps a note of it", function(t)
    if InCombatLockdown() then return end
    local ring = "INVTYPE_FINGER"
    local items = { [101] = { score = 3, loc = ring }, [102] = { score = 3, loc = ring }, [103] = { score = 9, loc = ring, price = 100000 }, [104] = { score = 8, loc = ring }, [105] = { score = 7, loc = ring } }
    local w = { items = items, worn = { [11] = 101, [12] = 102 }, set = { items = { [11] = 101, [12] = 102 } }, bags = { 103, 104, 105 } }
    local set = { id = 7, name = "Cat Test", items = 2, wearing = 2, worn = true }
    world(w, function()
        local rows, stay = SX.For(set)
        local tip = table.concat(SI.Tip(set, false, SX.Lines(rows, SX.Name, SX.Icon), SX.StayLines(stay, SX.Name, SX.Icon)), "\n")
        t:ok(tip:find("Thing 104", 1, true) and tip:find("Thing 105", 1, true), "both rings that go on: " .. tip)
        t:ok(tip:find("Better for it, but not put on", 1, true) and tip:find("Thing 103", 1, true) and tip:find("binds when worn", 1, true), "and the one that stays, with why")
        t:ok(not SX.Slots(rows)["0:1"], "it isn't lit up in your bags")
        local many = {}
        for i = 1, 6 do many[i] = { id = i, link = link(i), why = "bank" } end
        local lines = SX.StayLines(many, SX.Name, SX.Icon)
        t:ok(#lines == 5 and lines[5]:find("and 2 more", 1, true), "a long list is cut")
        -- The click, with the waiting left out.
        local saved, said, later = 0, {}, {}
        local function run() while later[1] do table.remove(later, 1)() end end
        with(SI, "Use", function() return true end, function() with(ns, "Print", function(_, s) said[#said + 1] = s end, function()
        with(SE, "Busy", function() return false end, function() with(K, "Save", function() saved = saved + 1 return "Cat Test" end, function()
        with(SE, "Equip", function(l, slot)
            for i, id in ipairs(w.bags) do if id == idOf(l) then table.remove(w.bags, i) break end end
            w.bags[#w.bags + 1] = w.worn[slot]; w.worn[slot] = idOf(l)
            return true
        end, function() with(SX, "Worn", function() return {} end, function() with(K, "After", function(_, f) later[#later + 1] = f end, function()
        with(K, "CanEquip", function() return true end, function()
            SI.Click(set, "LeftButton")
            run()
            t:ok(w.worn[11] == 104 and w.worn[12] == 105, "both are on after one click")
            t:eq(saved, 1, "and the set is saved, once")
            t:ok(said[1] and said[1]:find("Thing 104", 1, true) and said[1]:find("Thing 105", 1, true), "said: " .. tostring(said[1]))
            t:ok(said[2] and said[2]:find("Thing 103", 1, true) and said[2]:find("stays in your bags", 1, true), "then what stayed: " .. tostring(said[2]))
            local r = ns.db.gear.setClicks[1]
            local text = K.ClickText(r, "now")
            t:ok(text:find("better ones: Thing 104, Thing 105", 1, true) and text:find("Thing 103 (+", 1, true) and text:find("saved", 1, true), "the diagnostics have it: " .. text)
            -- Nothing goes on a second time, and it isn't said twice.
            w.set.items = { [11] = 104, [12] = 105 }
            said = {}
            SI.Click(set, "LeftButton")
            run()
            t:ok(saved == 1 and #said == 0, "a second click: nothing to do, nothing said")
            -- You choose to wear it: it goes on at once.
            items[103].choice = "wear"
            ns.db.gear.onRole = "dps"
            t:eq((K.WearChosen(103)), "dps", "chosen: put on for the spec you're in")
            t:ok(w.worn[11] == 103 or w.worn[12] == 103, "it's on")
            -- The game doesn't put one on: said, not saved.
            items[106] = { score = 30, loc = ring }
            w.bags = { 106 }
            said = {}
            with(SE, "Equip", function() return true end, function() SI.Click(set, "LeftButton"); run() end)
            t:ok(saved == 1 and said[1] and said[1]:find("hasn't put it on", 1, true), "one that didn't go on: " .. tostring(said[1]))
        end) end) end) end) end) end) end) end)
        -- With "Gear sets keep up" off the set goes on as it was saved.
        w.worn, w.set.items, w.bags = { [11] = 101, [12] = 102 }, { [11] = 101, [12] = 102 }, { 104 }
        ns.db.gear.setFollow = false
        rows, stay = SX.For(set)
        t:ok(#rows == 0 and #stay == 1 and stay[1].why == "off", "your setting: nothing goes on beside the set, and that's the reason")
    end)
end)

ns:Register("test", "click: the choice to wear it or sell it from the icon's menu and from the link in chat", function(t)
    local items = { [101] = { score = 3, loc = "INVTYPE_HEAD" }, [103] = { score = 9, loc = "INVTYPE_HEAD", price = 100000 } }
    local set = { id = 7, name = "Cat Test" }
    world({ items = items, worn = { [1] = 101 }, set = { items = { [1] = 101 } }, bags = { 103 } }, function()
        local did = {}
        with(SN, "Choose", function(id, what) did[#did + 1] = id .. what end, function()
            for _, it in ipairs(SI.MenuItems(set)) do
                if it.text and (it.text:find("^Wear ") or it.text:find("^Sell ")) then it.func() end
            end
        end)
        t:eq(table.concat(did, ","), "103wear,103list", "the icon's right-click menu has both")
        local opened
        with(SN, "OpenMenu", function(id) opened = id return true end, function()
            t:ok(SN.LinkClicked(SN.ChooseLink(103):match("|H(.-)|h")) and opened == 103, "the link opens the choice")
            opened = nil
            t:ok(not SN.LinkClicked("item:103") and not SN.LinkClicked("addon:Other:wear:103") and not SN.LinkClicked(nil) and opened == nil, "no other link does")
        end)
    end)
    t:eq(SN.WearText("Ring", "dps", { "Bear" }), "Ring: Flow puts it on. Your Bear set takes it at its next click.", "on now, and the other set later")
    t:eq(SN.WearText("Ring", nil, { "Bear", "Resto" }), "Ring: yours to wear. Your Bear and Resto sets take it at their next click.", "only for other sets")
    t:ok(SN.WearText("Ring", nil, {}):find("Your Flow key puts it on", 1, true) ~= nil, "for none of them: as before")
end)
