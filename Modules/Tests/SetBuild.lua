-- Self-tests for 26.53.1: Build sets never saves one spec's gear over another's set, your own gear comes back, and a
-- set goes back to how it was (Gear/SetBuild.lua, KeepSets.lua, SetEdit.lua, SetCopies.lua, SetRecipes.lua, Sets.lua).
local _, ns = ...
local with = ns.tests.With
local G, K, SX, SE, SB, SC, SI = ns.gear, ns.keepSets, ns.setChange, ns.setEdit, ns.setBuild, ns.setCopies, ns.setIcons

local function link(id) return id and "|cff1eff00|Hitem:" .. id .. "::::|h[Thing " .. id .. "]|h|r" end
local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end
local function copy(t) local o = {} for k, v in pairs(t or {}) do o[k] = v end return o end
-- A list of slots as one line: "1=101 5=105"
local function say(t) local o = {} for s = 1, 19 do if t[s] then o[#o + 1] = s .. "=" .. t[s] end end return table.concat(o, " ") end

-- A character of our own: gear, bags, the game's sets, and the game's calls on them (Flow's own functions stood in for only).
--   w: { worn = { [slot] = id }, bags = { id, ... }, sets = { [game id] = { name, role, items, ignored } },
--        wants = { [role] = { { id, slot }, ... } }, stuck = { [id] = true } a piece the game doesn't put on, two = { [id] = true } }
-- fn(w): w.run() lets the time pass (w.tick(n): at each step, before it), w.said what was said
local function character(w, fn)
    local later, flags = {}, {}
    w.said, w.steps, w.calls = {}, 0, {}
    local function toBags(id) if id then w.bags[#w.bags + 1] = id end end
    local function puton(id, slot)
        if w.stuck and w.stuck[id] then return end
        for i, b in ipairs(w.bags) do
            if b == id then
                table.remove(w.bags, i)
                toBags(w.worn[slot]); w.worn[slot] = id
                if slot == 16 and w.two and w.two[id] then toBags(w.worn[17]); w.worn[17] = nil end
                if slot == 17 and w.two and w.two[w.worn[16]] then toBags(w.worn[16]); w.worn[16] = nil end
                return
            end
        end
    end
    local function save(set)
        set.items = {}
        for s, id in pairs(w.worn) do if not flags[s] then set.items[s] = id end end
        set.ignored = copy(flags)
    end
    local list = {
        { SX, "Worn", function() local o = {} for s, id in pairs(w.worn) do o[s] = { id = id, link = link(id) } end return o end },
        { SX, "Items", function(id) return copy(w.sets[id] and w.sets[id].items) end },
        { SX, "Ignored", function(id) return copy(w.sets[id] and w.sets[id].ignored), true end },
        { SX, "Two", function(p) return w.two and w.two[p.id] or false end },
        { SX, "For", function() return {}, {} end },
        { SE, "Equip", function(l, slot) puton(idOf(l), slot) return true end },
        { SE, "InFight", function() return w.fight and true or false end },
        { SE, "Call", function(what, a)
            w.calls[#w.calls + 1] = what
            if what == "ClearIgnoredSlotsForSave" then flags = {}
            elseif what == "IgnoreSlotForSave" then flags[a] = true
            elseif what == "UnignoreSlotForSave" then flags[a] = nil
            elseif what == "SaveEquipmentSet" then save(w.sets[a])
            elseif what == "CreateEquipmentSet" then
                w.sets[99] = { name = a, role = w.makes }
                save(w.sets[99])
            elseif what == "UseEquipmentSet" then
                local set = w.sets[a]
                for s = 1, 19 do
                    if not (set.ignored and set.ignored[s]) then
                        if set.items[s] then if w.worn[s] ~= set.items[s] then puton(set.items[s], s) end
                        elseif w.worn[s] then toBags(w.worn[s]); w.worn[s] = nil end
                    end
                end
            end
            flags = what:find("Equipment") and {} or flags
            return true
        end },
        { SB, "Count", function(id)
            local n = 0
            for _, b in ipairs(w.bags) do if b == id then n = n + 1 end end
            for _, b in pairs(w.worn) do if b == id then n = n + 1 end end
            return n
        end },
        { SB, "Banked", function(id) return w.bank == id end },
        { SB, "Asking", function() return w.asking and true or false end },
        { SB, "Empty", function(slot) toBags(w.worn[slot]); w.worn[slot] = nil end },
        { SB, "Move", function(a, b) w.worn[a], w.worn[b] = w.worn[b], w.worn[a] end },
        { K, "After", function(_, f) later[#later + 1] = f end },
        { K, "CanEquip", function() return true end },
        { K, "Refresh", function() end },
        { K, "WornRole", function() return "dps" end },
        { K, "Keeps", function() return true end },
        { K, "Plan", function(role)
            local on = {}
            for _, x in ipairs(w.wants and w.wants[role] or {}) do
                if w.worn[x[2]] ~= x[1] then on[#on + 1] = { id = x[1], link = link(x[1]), slot = x[2], diff = 5 } end
            end
            return on, {}
        end },
        { G.sets, "HasEquipmentManager", function() return true end },
        { G.sets, "Refresh", function() end },
        { G.sets, "GameSet", function(_, role)
            for id, s in pairs(w.sets) do if s.role == role then return { id = id, name = s.name, items = s.items, ignored = s.ignored or {} } end end
        end },
        { ns.setRecipes, "OfferedJobs", function() return {} end },
        { SI, "Refresh", function() end },
        { SI, "Use", function(set) w.used = set.name return false end },
        { SC, "Has", function() return true end },
        { ns.api, "Count", function(id) return SB.Count(id) end },
        { ns, "Print", function(_, s) w.said[#w.said + 1] = s end },
    }
    function w.run(tick)
        while later[1] and w.steps < 400 do
            w.steps = w.steps + 1
            if tick then tick(w.steps) end
            table.remove(later, 1)()
        end
    end
    local g, was = ns.db.gear, {}
    local keys = { "setBuilds", "setBack", "setBefore", "setCopies", "setRoles", "onRole", "setClicks" }
    for _, k in ipairs(keys) do was[k] = g[k] == nil and "none" or g[k]; g[k] = {} end
    g.setBack, g.onRole = nil, nil
    local busy, topping, editing = SB.busy, K.topping, SE.busy
    SB.busy, K.topping, SE.busy = nil, nil, nil
    local function nest(i)
        if not list[i] then return fn(w) end
        with(list[i][1], list[i][2], list[i][3], function() nest(i + 1) end)
    end
    local ok, err = pcall(nest, 1)
    SB.busy, K.topping, SE.busy = busy, topping, editing
    ns.afterCombat.Drop("setBack")
    for _, k in ipairs(keys) do if was[k] == "none" then g[k] = nil else g[k] = was[k] end end
    if not ok then error(err, 0) end
end

-- Cat gear on (1xx), the Bear's (2xx) in the bags; 4 (a shirt) is left alone by both, the cat set has no trinket.
local function druid(more)
    local w = { worn = { [1] = 101, [4] = 140, [5] = 105, [11] = 111, [12] = 112, [16] = 116 },
        bags = { 201, 205, 211, 212, 216, 213, 299 }, two = { [116] = true, [216] = true },
        sets = { [1] = { name = "Cat", role = "dps", items = { [1] = 101, [5] = 105, [11] = 111, [12] = 112, [16] = 116 }, ignored = { [4] = true } },
            [2] = { name = "Bear", role = "tank", items = { [1] = 201, [5] = 205, [11] = 211, [12] = 212, [13] = 213, [16] = 216 }, ignored = { [4] = true } } } }
    for k, v in pairs(more or {}) do w[k] = v end
    return w
end
local CAT, BEAR = "1=101 5=105 11=111 12=112 16=116", "1=201 5=205 11=211 12=212 13=213 16=216"
local MINE = "1=101 4=140 5=105 11=111 12=112 16=116"

ns:Register("test", "gear sets: Build sets in cat gear leaves Bear gear in the Bear set, and your own back on", function(t)
    if InCombatLockdown() then return end
    character(druid(), function(w)
        K:Build("tank")
        w.run()
        t:eq(say(w.sets[2].items), BEAR, "nothing better in the bags: the Bear set is what it was (it was saved over with the cat gear)")
        t:eq(say(w.worn), MINE, "your own gear is back on, the empty trinket slot empty again")
        t:ok(w.said[1]:find("is up to date", 1, true) ~= nil, "said: " .. w.said[1])
        t:ok(SB.busy == nil and ns.db.gear.setBack == nil, "and it's over")
    end)
    character(druid({ wants = { tank = { { 299, 5 } }, dps = { { 299, 5 } } } }), function(w)
        t:eq(K:BuildAll(), 3, "Cat, a healing set and Bear")
        w.makes = "heal"
        w.run()
        t:eq(say(w.sets[2].items), (BEAR:gsub("205", "299")), "the better chest went into the Bear set, the rest is its own")
        t:eq(say(w.sets[1].items), (CAT:gsub("105", "299")), "into the Cat set too")
        t:eq(say(w.sets[99].items), MINE, "a spec without a set: from what you wore, not from the last spec's gear")
        t:ok(w.sets[2].ignored[4] and w.sets[1].ignored[4], "the slots they leave alone still are")
        t:eq(say(w.worn), MINE, "and you wear what you wore")
        t:eq(#ns.db.gear.setBuilds, 3, "each is noted for the diagnostics")
        t:ok(table.concat(SB.Lines(), "\n"):find("Thing 299; saved", 1, true) ~= nil, "with what was put in")
    end)
    -- The spec you level as, but not in its set: its set isn't what you wear.
    character(druid(), function(w)
        w.worn[1], w.bags[1] = 201, 101
        K:Build("dps")
        w.run()
        t:eq(say(w.sets[1].items), CAT, "one bear piece on: it doesn't go into the Cat set")
        t:eq(w.worn[1], 201, "and is back on after")
    end)
end)

ns:Register("test", "gear sets: building stops for a fight, your own change of gear and a click on an icon, and nothing is saved", function(t)
    if InCombatLockdown() then return end
    local wants = { tank = { { 299, 5 } } }
    character(druid({ wants = wants }), function(w)
        K:Build("tank")
        w.run(function(n) if n == 2 then w.fight = true end end)
        t:eq(say(w.sets[2].items), BEAR, "a fight: the Bear set stays as it was")
        t:ok(w.said[1]:find("as it was: a fight started", 1, true) ~= nil, "said, with why: " .. w.said[1])
        t:ok(w.said[2]:find("after this fight", 1, true) ~= nil, "and when your gear comes back")
        t:ok(SB.busy ~= nil and ns.afterCombat.Waiting("setBack"), "your gear waits for the end of it")
        w.fight = false
        ns.afterCombat.RunOne("setBack")
        w.run()
        t:eq(say(w.worn), MINE, "then it's back on")
    end)
    character(druid({ wants = wants }), function(w)
        K:Build("tank")
        w.run(function(n) if n == 3 then w.worn[1], w.bags[#w.bags + 1] = 101, 201 end end)
        t:ok(say(w.sets[2].items) == BEAR and w.said[1]:find("your gear changed meanwhile", 1, true), "you put your own helm on: " .. w.said[1])
        t:eq(say(w.worn), MINE, "your gear back")
    end)
    character(druid({ wants = wants }), function(w)
        K:BuildAll()
        w.run(function(n)
            if n == 5 then t:eq(SI.Click({ id = 1, name = "Cat" }, "LeftButton"), "wait", "a click on an icon waits for your gear") end
        end)
        t:eq(w.used, "Cat", "then that set goes on")
        t:eq(say(w.sets[2].items), BEAR, "the Bear set wasn't touched")
        t:eq(say(w.worn), MINE, "with your own gear back first")
        t:ok(table.concat(w.said, "\n"):find("you clicked Cat", 1, true) ~= nil, "and why is said")
    end)
end)

ns:Register("test", "gear sets: a piece that doesn't go on, is in the bank or is gone: the set isn't saved, and it's named", function(t)
    if InCombatLockdown() then return end
    local function try(more)
        local out
        character(druid(more), function(w)
            K:Build("tank")
            w.run()
            t:eq(say(w.sets[2].items), BEAR, "the Bear set is as it was")
            t:eq(say(w.worn), MINE, "you wear your own gear")
            out = w.said[1]
            t:ok(ns.db.gear.setBuilds[1].saved:find("not saved", 1, true) ~= nil, "noted")
        end)
        return out
    end
    local said = try({ stuck = { [205] = true } })
    t:ok(said:find("Your .+ set is as it was: ") and said:find("didn't go on", 1, true), "a piece of its own: " .. said)
    said = try({ stuck = { [299] = true }, wants = { tank = { { 299, 5 } } } })
    t:ok(said:find("didn't go on", 1, true) ~= nil, "a better one: " .. said)
    said = try({ stuck = { [299] = true }, wants = { tank = { { 299, 5 } } }, asking = true })
    t:ok(said:find("binds when worn", 1, true) ~= nil, "the game asks whether to bind it: " .. said)
    said = try({ bags = { 201, 211, 212, 216, 213 }, bank = 205 })
    t:ok(said:find("is in your bank", 1, true) ~= nil, "in the bank: " .. said)
    said = try({ bags = { 201, 211, 212, 216, 213 } })
    t:ok(said:find("isn't with you any more", 1, true) ~= nil, "gone: " .. said)
end)

ns:Register("test", "gear sets: a set saved over goes back to how it was from its icon's menu", function(t)
    if InCombatLockdown() then return end
    character(druid(), function(w)
        with(SE, "Can", function() return true end, function() SE.SaveWorn({ id = 2, name = "Bear" }) end)
        t:eq(say(w.sets[2].items), CAT, "your cat gear saved into Bear by hand")
        local items = SC.BackItems({ id = 2, name = "Bear" }, false)
        t:eq(#items, 1, "one way back")
        t:ok(items[1].text:find("Back to how it was before you saved your gear into it", 1, true) and not items[1].disabled, items[1].text)
        t:ok(items[1].tip:find("Head: ", 1, true) ~= nil, "with what it takes back")
        items[1].func()
        w.run()
        t:eq(say(w.sets[2].items), BEAR, "the Bear gear is in it again")
        t:ok(w.sets[2].ignored[4], "with the slot it leaves alone")
        t:eq(say(w.worn), MINE, "and your own gear is on")
        items = SC.BackItems({ id = 2, name = "Bear" }, false)
        t:ok(#items == 1 and items[1].text:find("you went back", 1, true), "going back can be taken back too")
    end)
    character(druid(), function()
        t:eq(SC.KeepBefore(1, "Cat", "Build sets", { [4] = true }), false, "a save that changes nothing keeps nothing")
        ns.db.gear.setBefore.Cat = { { at = 1, by = "Build sets", items = { [1] = 900 }, ignored = {} } }
        local it = SC.BackItems({ id = 1, name = "Cat" }, false)[1]
        t:ok(it.disabled and it.tip:find("isn't with you", 1, true), "a piece you don't have: it can't, and says which")
    end)
    local list = {}
    for i = 1, 5 do list = SC.WithVersion(list, { items = { [1] = 100 + i } }, 3) end
    t:ok(#list == 3 and list[1].items[1] == 105, "the last three are kept")
    t:eq(#SC.WithVersion(list, { items = { [1] = 104, [2] = 0 } }, 3), 3, "the same one twice is one")
end)

ns:Register("test", "gear sets: a deleted set comes back with its own pieces only", function(t)
    if InCombatLockdown() then return end
    character(druid(), function(w)
        w.sets[2] = nil
        ns.db.gear.setCopies = { Bear = { id = 2, gone = 1, items = { [1] = 201, [5] = 900, [16] = 216 } } }
        SC.Restore("Bear")
        w.run()
        t:eq(say(w.sets[99].items), "1=201 16=216", "the chest is gone: the cat chest you wore isn't saved in its place")
        t:ok(w.sets[99].ignored[5], "that slot is left alone")
        t:eq(say(w.worn), MINE, "your own gear is back on")
        t:ok(ns.db.gear.setCopies.Bear.gone == nil, "and it's no deleted set any more")
    end)
end)

ns:Register("test", "gear sets: whatever else saves a set keeps another spec's gear out of it", function(t)
    -- One slot changed, another piece not on: refused.
    character(druid(), function(w)
        w.worn[1], w.worn[5] = 201, 299
        local ok, why = SE.SaveOver({ id = 1, name = "Cat" }, { [5] = true }, "x")
        t:ok(not ok and tostring(why):find("isn't on you", 1, true) and say(w.sets[1].items) == CAT, "a bear helm beside the new chest: not saved")
        w.worn[1], w.worn[13] = 101, 213
        t:ok(SE.SaveOver({ id = 1, name = "Cat" }, { [5] = true }, "x"), "every other piece on: saved")
        t:ok(w.sets[1].items[5] == 299 and w.sets[1].items[13] == nil and w.sets[1].ignored[13], "the bear trinket, in a slot it has nothing for, stays out")
    end)
    local sets = { dps = { [1] = 101, [5] = 105, [11] = 1 }, tank = { [1] = 201, [5] = 205, [16] = 216 } }
    local function on(...) local o = {} for i, id in ipairs({ ... }) do o[i] = { id = id } end return o end
    t:eq(K.Nearer("dps", sets, on(101, 205, 216)), "tank", "more of the Bear set on: an upgrade isn't saved into Cat")
    t:eq(K.Nearer("dps", sets, on(101, 205)), nil, "as much of each: yours")
    -- A piece is tried twice, a hand counts for both.
    local after, changed = SB.With({ [16] = 1, [17] = 2 }, { { id = 5, slot = 16 } }, function(p) return p.id == 5 end)
    t:ok(after[17] == nil and changed[17], "a staff takes the shield's place too")
    after = SB.With({ [16] = 5 }, { { id = 2, slot = 17 } }, function(p) return p.id == 5 end)
    t:ok(after[16] == nil and after[17] == 2, "a shield takes the staff's")
    t:eq(#SB.Missing({ [11] = 7, [12] = 7 }, function() return 1 end), 1, "two rings of a kind, one with you")
    -- The Fishing set: only with the pole in your hands.
    character(druid({ stuck = { [300] = true } }), function(w)
        w.bags[#w.bags + 1] = 300
        local saved = 0
        with(ns.setRecipes, "Job", function() return { label = "Fishing", ignored = {}, keep = "Your Fishing set isn't built",
            plan = function() return { { id = 300, link = link(300), slot = 16 } } end, save = function() saved = saved + 1 return "Fishing" end, text = tostring } end,
            function() ns.setRecipes.Build("fishing") end)
        w.run()
        t:ok(saved == 0 and w.said[1]:find("Your Fishing set isn't built: ", 1, true), "the pole didn't go on: " .. w.said[1])
        t:eq(say(w.worn), MINE, "your gear is as it was")
    end)
end)

ns:Register("test", "gear sets: rings and empty slots come back exactly, and after a reload too", function(t)
    character({ worn = { [11] = 2, [12] = 1, [13] = 9 }, bags = {}, sets = {} }, function(w)
        local rest
        SB.PutBack({ [11] = link(1), [12] = link(2) }, function(r) rest = r end)
        w.run()
        t:ok(say(w.worn) == "11=1 12=2" and #rest == 0, "each ring on its own finger, the trinket off")
        ns.db.gear.setBack = { [11] = link(2), [12] = link(1) }
        t:ok(SB.Resume(), "the game was reloaded meanwhile")
        w.run()
        t:ok(say(w.worn) == "11=2 12=1" and ns.db.gear.setBack == nil and SB.busy == nil, "your gear goes on at login")
        SB.PutBack({ [1] = link(77) }, function(r) rest = r end)
        w.run()
        t:ok(#rest == 1 and rest[1].slot == 1, "one that's gone is told, not tried for ever")
    end)
end)
