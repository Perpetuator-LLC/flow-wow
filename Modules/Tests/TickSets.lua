-- Self-tests for 26.53.229: a gear set's icon only while its spec is ticked, all of them side by side (Gear/SetMarks.lua,
-- Items/KeepCorner.lua), and the set Flow built for a tick leaves the game with it (Gear/TickSets.lua).
-- Stood in for: Flow's own functions only.
local _, ns = ...
local with = ns.tests.With
local G, K, TS, SM, KC, SC, SE, SX, SI, SO = ns.gear, ns.keepSets, ns.tickSets, ns.setMarks, ns.keepCorner, ns.setCopies, ns.setEdit, ns.setChange, ns.setIcons, ns.setOrder

local function all(list, fn)
    local function nest(i)
        if not list[i] then return fn() end
        with(list[i][1], list[i][2], list[i][3], function() nest(i + 1) end)
    end
    nest(1)
end
local function copy(t) local o = {} for k, v in pairs(t or {}) do o[k] = v end return o end
local function names(list) local o = {} for _, s in ipairs(list) do o[#o + 1] = s.name end return table.concat(o, " ") end

-- A druid of our own, Cat played. w: { sets = { [the game's number] = { name, role, items } }, keep = ticks, on = the one worn,
-- fight, swap }. w.run() lets the time pass: the last click's wait, then what waits for the fight or the swap, when it's over.
local function druid(w, fn)
    local later, waits = {}, {}
    w.said, w.built, w.deleted, w.next = {}, 0, 0, 50
    local g, d = ns.db.gear, ns:Get("class", "DRUID")
    local function add(name, role)
        w.next = w.next + 1
        w.sets[w.next] = { name = name, role = role, items = { [1] = 301, [5] = 305 } }
        return w.next
    end
    w.add = add
    local list = {
        { ns, "ClassData", function() return d end }, { ns, "LevelingRole", function() return "dps" end },
        { g, "keepSet", w.keep or {} }, { g, "setRoles", {} }, { g, "mySets", {} }, { g, "specOrder", w.order }, { g, "setOrder", nil },
        { g, "keepOffspec", true }, { g, "setMade", {} }, { g, "setCopies", {} }, { g, "setIcon", {} },
        { G.sets, "HasEquipmentManager", function() return true end }, { G.sets, "Refresh", function() end },
        { G.sets, "GameSet", function(_, role)
            for id, s in pairs(w.sets) do
                -- (As in the game: a fourth spec that's unticked is none of your specs.)
                if s.role == role and (role ~= "caster" or ns.db.gear.keepSet.caster) then return { id = id, name = s.name, items = s.items, ignored = {} } end
            end
        end },
        { SC, "GameSets", function()
            local out = {}
            for id, s in pairs(w.sets) do out[#out + 1] = { id = id, name = s.name, icon = s.icon, items = copy(s.items) } end
            table.sort(out, function(a, b) return a.id < b.id end)
            return out
        end },
        { SX, "Items", function(id) return copy(w.sets[id] and w.sets[id].items) end },
        { SX, "Ignored", function(id) return copy(w.sets[id] and w.sets[id].ignored), true end },
        { SE, "InFight", function() return w.fight or false end }, { SE, "Busy", function() return w.swap or false end },
        { SE, "Call", function(what, id) if what == "DeleteEquipmentSet" then w.sets[id] = nil; w.deleted = w.deleted + 1 end return true end },
        { K, "IsOn", function(id) return w.on == id end },
        { K, "After", function(_, f) later[#later + 1] = f end },
        { K, "autoBuild", true },
        { K, "MakeSet", function(_, role, done, o)
            w.built = w.built + 1
            add(K.SetName(ns:RoleName(role)), role)
            if o.made then o.made(K.SetName(ns:RoleName(role))) end
            done(true, nil)
            o.finished()
        end },
        { SI, "Refresh", function() w.painted = (w.painted or 0) + 1 end }, { SI, "Job", function() return nil end },
        { ns.banker, "GridAgain", function() end },
        { ns.afterCombat, "Put", function(key, f, ready) waits[key] = { f, ready } end },
        { ns.afterCombat, "Drop", function(key) waits[key] = nil end },
        { ns, "Print", function(_, s) w.said[#w.said + 1] = s end },
    }
    function w.run()
        while later[1] do table.remove(later, 1)() end
        for key, x in pairs(copy(waits)) do if not x[2]() then waits[key] = nil; x[1]() end end
    end
    function w.waits() return next(waits) ~= nil end
    ns.roles.Forget()
    local ok, err = pcall(all, list, function() fn(w) end)
    SC.left = {}
    ns.roles.Forget(); SM.Dirty()
    if ns.disposition then ns.disposition:Invalidate() end
    if not ok then error(err, 0) end
end

-------------------------------------------------------------------------------
-- The corner
-------------------------------------------------------------------------------
local function mine()
    return { { id = 1, name = "Fishing", icon = "fish", items = { [16] = 11, [1] = 77 } }, { id = 2, name = "Balance", icon = "moon", items = { [1] = 77, [2] = 78 } },
        { id = 3, name = "Restoration", icon = "leaf", items = { [1] = 77, [2] = 78, [3] = 79 } }, { id = 4, name = "Cat", icon = "cat", items = { [1] = 77 } } }
end
local ROLE = { Balance = "caster", Restoration = "heal", Cat = "dps" }

ns:Register("test", "set marks: one, two, three and four sets, in the order of the ticks, and none of an unticked spec's", function(t)
    local w = { sets = {}, keep = { caster = true } }
    for _, s in ipairs(mine()) do w.sets[s.id] = { name = s.name, role = ROLE[s.name], items = s.items } end
    druid(w, function()
        local reads = 0
        with(SM, "GameSets", function() reads = reads + 1 return mine() end, function()
            SM.Dirty()
            t:eq(names(SM.For(79)), "Restoration", "in one")
            t:eq(names(SM.For(78)), "Restoration Balance", "in two: the order of the ticks, not of the sets")
            t:eq(names(SM.For(77)), "Cat Restoration Balance Fishing", "in four: the one that's no spec's last")
            for id = 1, 200 do SM.For(id) end
            t:eq(reads, 1, "the sets are read once for all the slots")
            local pick = KC.Pick({ action = "keep" }, SM.For(77))
            t:eq(table.concat(pick.icons, " "), "cat leaf moon fish", "every picture, in that order")
            t:ok(SM.TipText(SM.For(77)):find("Cat.*Restoration.*Balance.*Fishing") ~= nil, "the tooltip names all four")
            K.MoveTo(SO.At(K.Row(), "caster"), 1)
            t:eq(names(SM.For(78)), "Balance Restoration", "its tick dragged to the front: first here too")
            K.UsualOrder()
            local before = reads
            K:Tick("caster", false, true)
            t:eq(names(SM.For(78)), "Restoration", "Balance unticked: gone at once")
            t:eq(names(SM.For(77)), "Cat Restoration Fishing", "the others stay, a set of no spec too")
            t:eq(reads, before + 1, "read once more for it")
            K:Tick("caster", true, true)
            t:eq(names(SM.For(78)), "Restoration Balance", "ticked again: back")
        end)
    end)
end)

ns:Register("test", "set marks: a set for two specs counts while one of them is ticked", function(t)
    local sets = { { name = "Feral" }, { name = "Mine" }, { name = "Out" } }
    local said = { Feral = { true, "tank", 2 }, Mine = { true }, Out = { false, "heal" } }
    t:eq(names(SM.Counted(sets, function(n) return unpack(said[n]) end)), "Feral Mine", "the pure rule")
    druid({ sets = {}, keep = { tank = false } }, function()
        with(ns.db.gear, "setRoles", { dps = "Feral", tank = "Feral" }, function()
            with(G.sets, "GameSet", function(_, r) if r == "dps" or r == "tank" then return { id = 1, name = "Feral", items = {} } end end, function()
                t:eq(#K.RolesOfSet("Feral"), 2, "it's both Cat's and Bear's")
                t:eq(K.SetKept("Feral"), true, "Bear unticked: still Cat's")
                t:eq(K.SetKept("Fishing"), true, "no spec's: always")
            end)
        end)
    end)
end)

ns:Register("test", "set marks: in one kept set and better for another spec shows both, no picture twice", function(t)
    local D = ns.disposition
    t:eq(table.concat(D.BetterFor({ dps = 2, heal = 0.1, caster = 3, tank = 4 }, { "dps", "heal", "caster" }), " "), "dps caster", "better for two you keep; Bear isn't kept")
    local v = { action = "keep", whys = { { rule = "inSet", reason = "in your Restoration set" },
        { rule = "laterOrOtherRole", reason = "better for", role = "heal", roles = { "heal", "dps" } } } }
    local sets = { { name = "Restoration", icon = "leaf", roles = { "heal" } } }
    local icon = { heal = "other leaf", dps = "cat" }
    local function path(r) return icon[r] end
    local p = KC.Pick(v, sets, path)
    t:eq(p.mark .. ": " .. table.concat(p.icons, " "), "set: leaf cat", "its set, then the spec it's better for; Restoration once")
    icon.dps = "LEAF"
    t:eq(#KC.Pick(v, sets, path).icons, 1, "the same picture: once")
    t:eq(SM.TipText(sets, { { name = "Cat", icon = "cat" } }), "Gear set: |Tleaf:0|t Restoration; better for |Tcat:0|t Cat", "the tooltip says which is which")
    v.whys[3] = { rule = "professionGear", reason = "+5 Herbalism", icon = "herb" }
    t:eq(table.concat(KC.Pick(v, sets, path).icons, " "), "herb", "a profession's gear still goes first")
    table.remove(v.whys, 1)
    table.remove(v.whys)
    icon.dps = "cat"
    p = KC.Pick(v, {}, path)
    t:eq(p.mark .. ": " .. table.concat(p.icons, " "), "spec: other leaf cat", "in no set: each spec it's better for")
end)

ns:Register("test", "set marks: the corner paints up to three, clear of the other marks", function(t)
    local def, holder = ns:Get("bagMark", "set"), CreateFrame("Frame", nil, UIParent)
    holder:SetSize(37, 37)
    local f = def.build(holder)
    t:eq(#f.icons, 0, "no picture is made before one is needed")
    local function paint(...)
        def.paint(f, { keepPick = { kind = "set", mark = "set", icons = { ... } } })
        local n = 0
        for _, i in ipairs(f.icons) do if i:IsShown() then n = n + 1 end end
        return n
    end
    t:eq(paint("a"), 1, "one")
    t:near(f.icons[1]:GetWidth(), 15, 0.1, "as big as it was")
    t:eq(paint("a", "b"), 2, "two")
    t:eq(paint("a", "b", "c", "d"), 3, "four: three, the tooltip has them all")
    local lay = ns.bagIcons.KindLayout(3)
    t:ok(-lay[3].x + lay[3].size <= 27 and lay[3].size <= 14, "three leave the left corner and the bottom row alone")
    t:eq(paint("a"), 1, "one again: the others hidden")
    holder:Hide()
end)

ns:Register("test", "click: a tick repaints the bags and the row of set icons at once", function(t)
    local w = { sets = { [2] = { name = "Balance", role = "caster", items = { [1] = 77 } } }, keep = { caster = true } }
    druid(w, function()
        local dirty = 0
        all({ { ns.bagIcons, "MarkDirty", function() dirty = dirty + 1 end }, { SO, "Names", function() return { "Balance" } end } }, function()
            t:eq(#SO.Shown(), 1, "Balance ticked: its icon")
            K:Tick("caster", false)
            t:ok(dirty > 0 and (w.painted or 0) > 0, "unticked: bags and icons painted again")
            t:eq(#SO.Shown(), 0, "and no icon")
            t:eq(#SO.Names(), 1, "the set is still the game's")
            dirty, w.painted = 0, 0
            K:Tick("caster", true)
            t:ok(dirty > 0 and w.painted > 0 and #SO.Shown() == 1, "ticked: back at once")
        end)
    end)
end)

ns:Register("test", "set icons: moving one leaves those of unticked specs where they were", function(t)
    t:eq(table.concat(SO.Merge({ "a", "hidden", "b", "c" }, { "c", "a", "b" }), " "), "c hidden a b", "the hidden one keeps its place")
end)

-------------------------------------------------------------------------------
-- The set after an untick
-------------------------------------------------------------------------------
ns:Register("test", "tick sets: what's to do for a spec after a click", function(t)
    local N = TS.Next
    t:eq(N({ kept = true, wants = true }), "build", "ticked, no set: built")
    t:eq(N({ kept = true, wants = true, has = true }), nil, "it has one: left as it is")
    t:eq(N({ kept = true }), nil, "kept, and no click asked for a set: nothing")
    t:eq(N({ kept = true, wants = true, hold = true }), "hold", "in a fight: after it")
    t:eq(N({ off = true, has = true, ours = true }), "take", "unticked, Flow's own: taken out")
    t:eq(N({ off = true, has = true }), nil, "yours: never")
    t:eq(N({ has = true, ours = true }), nil, "not unticked by you: never")
    t:eq(N({ off = true, has = true, ours = true, hold = true }), "hold", "in a fight: after it")
    t:eq(N({ off = true, has = true, ours = true, worn = true }), "worn", "on you: once it's off")
end)

ns:Register("test", "tick sets: ticked once and unticked, Flow's own set is gone again, and comes back with the tick", function(t)
    local w = { sets = { [1] = { name = "Restoration", role = "heal", items = { [1] = 77 } } } }
    druid(w, function()
        K:Tick("caster", true); w.run()
        t:eq(w.built, 1, "built")
        t:ok(ns.db.gear.setMade.caster ~= nil and ns.db.gear.setMade.caster.items ~= nil, "and on record, with its pieces")
        SC.Look(true)
        local said = #w.said
        K:Tick("caster", false); w.run()
        t:eq(w.deleted, 1, "unticked: out of the game")
        t:eq(#w.said, said + 1, "one line says so")
        t:eq(ns.db.gear.setMade.caster, nil, "off the record")
        SC.Look(true)
        t:eq(#w.said, said + 1, "and no second one about a deleted set")
        local c = ns.db.gear.setCopies[K.SetName(ns:RoleName("caster"))]
        t:ok(c and c.gone and c.off == "caster", "a copy is kept")
        t:eq(#SC.SetsOf(ns.db.gear.setCopies, 301, true), 0, "but holds no gear in your bags")
        t:eq(K.DeletedCopy("caster"), nil, "a tick builds it anew, not from the copy")
        K:Tick("caster", true); w.run()
        t:eq(w.built, 2, "ticked again: built anew")
        t:ok(w.sets[1] ~= nil, "Restoration never touched")
    end)
end)

-- (26.53.231) By the keep rules themselves, and with the game slow to take the set off its list.
ns:Register("test", "tick sets: gear of a set that went with its tick isn't held as a deleted set's, a kept set's piece stays", function(t)
    local function rule(key, id) return ns:Get("disposition", key).check({ link = "|Hitem:" .. id .. "::|h[x]|h" }) end
    druid({ sets = { [1] = { name = "Restoration", role = "heal", items = { [1] = 301 } } } }, function(w)
        local function containing(_, link)
            local out, id = {}, tonumber(link:match("item:(%d+)"))
            for _, s in pairs(w.sets) do for _, it in pairs(s.items) do if it == id then out[#out + 1] = s.role end end end
            return out
        end
        with(G.sets, "RolesContaining", containing, function()
            K:Tick("caster", true); w.run(); SC.Look(true)
            local id, set
            for n, s in pairs(w.sets) do if s.role == "caster" then id, set = n, s end end
            local said = #w.said
            K:Tick("caster", false); w.run()
            w.sets[id] = set; SC.Look(true)   -- (still on the game's list)
            w.sets[id] = nil; SC.Look(true); SC.Look(true)
            t:eq(#w.said, said + 1, "one line, Flow's own: " .. tostring(w.said[#w.said]))
            t:ok(not tostring(w.said[#w.said]):find("was deleted", 1, true), "which isn't the one of a deleted set")
            t:eq(rule("deletedSet", 305), nil, "a piece of that set alone: not held")
            t:eq(rule("inSet", 305), nil, "nor as in a set")
            t:eq(rule("deletedSet", 301), nil, "one in Restoration too: not held as deleted")
            local v = rule("inSet", 301)
            t:ok(v and v.action == "keep" and v.reason:find("Restoration", 1, true), "but kept for Restoration")
            t:eq(ns.db.gear.setCopies[set.name].items[5], 305, "its copy has its pieces still")
            -- One you delete yourself is held, and said, as ever.
            w.sets[1] = nil; SC.Look(true)
            t:ok(#w.said == said + 2 and w.said[#w.said]:find("was deleted", 1, true) ~= nil, "your own deleting: said")
            t:eq((rule("deletedSet", 301) or {}).action, "keep", "and its pieces held")
        end)
    end)
end)

ns:Register("test", "tick sets: a set that's yours stays, whatever was changed in it", function(t)
    local changes = {
        { "another piece", function(s) s.items[1] = 999 end }, { "a slot left alone", function(s) s.ignored = { [5] = true } end },
        { "renamed", function(s) ns.db.gear.setRoles.caster = "Moon"; s.name = "Moon" end },
        { "another picture", function(s) ns.db.gear.setIcon[s.name] = "x" end } }
    for _, c in ipairs(changes) do
        druid({ sets = {} }, function(w)
            K:Tick("caster", true); w.run()
            local _, set = next(w.sets)
            c[2](set)
            K:Tick("caster", false); w.run()
            t:ok(w.deleted == 0 and next(w.sets) ~= nil, c[1] .. ": it stays")
        end)
    end
    druid({ sets = { [7] = { name = K.SetName("Balance"), role = "caster", items = { [1] = 77 } } }, keep = { caster = true } }, function(w)
        K:Tick("caster", false); w.run()
        t:ok(w.deleted == 0 and w.sets[7], "one from before the record: it stays")
        t:ok(ns.db.gear.setMade.caster == nil, "and is never put on it")
    end)
end)

ns:Register("test", "tick sets: not in a fight, not while gear is swapped, not the set you wear", function(t)
    for _, why in ipairs({ "fight", "swap" }) do
        druid({ sets = {} }, function(w)
            K:Tick("caster", true); w.run()
            w[why] = true
            K:Tick("caster", false); w.run()
            t:ok(w.deleted == 0 and w.waits(), why .. ": it waits")
            w.run()
            t:eq(w.deleted, 0, why .. ": still on")
            w[why] = false
            w.run()
            t:ok(w.deleted == 1 and not w.waits(), why .. " over: taken out")
        end)
    end
    druid({ sets = {} }, function(w)
        K:Tick("caster", true); w.run()
        w.on = next(w.sets)
        K:Tick("caster", false); w.run()
        t:ok(w.deleted == 0 and TS.worn.caster, "worn: it waits")
        w.on = nil
        TS.Settle("caster")
        t:ok(w.deleted == 1 and not TS.worn.caster, "other gear on: taken out")
    end)
end)

ns:Register("test", "click: four quick clicks on a tick end as the last one says", function(t)
    druid({ sets = {} }, function(w)
        for _ = 1, 2 do K:Tick("caster", true); K:Tick("caster", false) end
        w.run()
        t:ok(w.built == 0 and next(w.sets) == nil, "off last: nothing built, no set")
        for _ = 1, 2 do K:Tick("caster", false); K:Tick("caster", true) end
        w.run()
        t:ok(w.built == 1 and next(w.sets) ~= nil, "on last: one set, built once")
        for _ = 1, 2 do K:Tick("caster", false); K:Tick("caster", true) end
        w.run()
        t:ok(w.built == 1 and w.deleted == 0, "on, as it was: untouched")
        w.fight = true
        for _ = 1, 2 do K:Tick("caster", false); w.run(); K:Tick("caster", true); w.run() end
        w.fight = false
        w.run()
        t:ok(w.built == 1 and w.deleted == 0 and not w.waits(), "in a fight, a second apart: still as the last one says")
    end)
    -- Unticked while its set is being built: the build stops, and what it had made goes.
    druid({ sets = {} }, function(w)
        local finish, stopped
        with(K, "MakeSet", function(_, role, _, o)
            w.swap = true
            finish = function() w.swap = false; w.add(K.SetName(ns:RoleName(role)), role); o.made(K.SetName(ns:RoleName(role))); o.finished() end
        end, function()
            all({ { ns.setBuild, "busy", {} }, { ns.setBuild, "Stop", function(why, calm) stopped = why == TS.STOP and calm end } }, function()
                K:Tick("caster", true); w.run()
                K:Tick("caster", false)
                t:ok(stopped, "the build is told to stop")
                w.run()
                t:eq(w.deleted, 0, "nothing's taken out meanwhile")
                finish()
                w.run()
                t:ok(w.deleted == 1 and next(w.sets) == nil, "it had been saved: out again")
            end)
        end)
    end)
end)

ns:Register("test", "click: the tick of an unticked spec offers to delete its set, and asks first", function(t)
    druid({ sets = { [7] = { name = K.SetName("Balance"), role = "caster", items = { [1] = 77 } } }, keep = { caster = true } }, function(w)
        local function item()
            for _, it in ipairs(K.OrderItems("caster")) do if it.deletes then return it end end
        end
        t:eq(item(), nil, "ticked: no such entry")
        K:Tick("caster", false); w.run()
        local it = item()
        t:ok(it and it.text == "Delete its set from the game" and not it.disabled, "unticked: it's offered")
        t:ok(TS.TipText("caster") ~= nil, "and the tick's tooltip says the set is still there")
        local asked
        with(ns.menu, "Open", function(_, items) asked = items end, function() t:runs("a click", it.func) end)
        t:ok(w.deleted == 0 and asked ~= nil, "it asks first")
        for _, a in ipairs(asked or {}) do if a.yes then t:runs("yes", a.func) end end
        t:ok(w.deleted == 1 and w.sets[7] == nil, "yes: out of the game")
        t:eq(K.DeletedCopy("caster"), K.SetName("Balance"), "it was yours: a tick brings it back from its copy")
        t:eq(item(), nil, "nothing left to offer")
        w.sets[8], w.on = { name = K.SetName("Balance"), role = "caster", items = { [1] = 77 } }, 8
        t:ok(item() and item().disabled, "the one you wear: greyed out")
        w.on, w.fight = nil, true
        t:ok(item() and item().disabled, "in a fight too")
    end)
end)

ns:Register("test", "tick sets: unticked gear goes, and says which set it was in", function(t)
    druid({ sets = { [7] = { name = K.SetName("Balance"), role = "caster", items = { [1] = 77 } } }, keep = { caster = false } }, function()
        SC.Look(false)
        local why = K.NotKept("|Hitem:77::|h[x]|h")
        t:ok(why ~= nil and why:find("don't keep", 1, true) and why:find("Balance", 1, true), "the Balance set, which you don't keep: " .. tostring(why))
    end)
end)
