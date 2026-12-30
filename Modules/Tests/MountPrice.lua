-- Self-tests for the mount's price and the savings line (26.52.65, Modules/Nav/Mounts.lua, Items/FarmLog.lua).
-- "Does the mount at 40 really cost 100g and what to farm?" Same harness as Modules/Tests.lua. Pure parts, values
-- passed in; nothing saved is touched.

local _, ns = ...
local G = 10000   -- copper in a gold

ns:Register("test", "mount: 100g to learn riding, the first mount in it, more are 20g", function(t)
    local MT, r = ns.mounts, ns:Get("mountRule", "default")
    t:eq(r.ridingCost, 100 * G, "riding costs the whole 100g")
    t:eq(r.extraMount, 20 * G, "a mount after the first 20g")
    t:eq(MT.Total({}), 100 * G, "to have before 40: 100g")
    t:eq(MT.Total({ hasRiding = true }), 0, "can ride: nothing more to save")
    t:eq(MT.Total({ hasMount = true }), 100 * G, "a mount and no riding: riding's price")
    t:eq(MT.Total({ classMount = "Summon Felsteed" }), 0, "a class quest brings both: nothing to save")
    local learn = MT.Step("riding", {}, { trainer = "Kar", vendor = "Harb", what = "a kodo" }, nil)
    t:eq(learn.text, "Learn riding", "the step's words")
    t:eq(learn.cost, 100 * G, "the step asks for all of it, so 20g doesn't send you there")
    t:eq(learn.who, "Kar", "at the trainer")
    local all = table.concat(learn.details, " ")
    t:ok(all:find("About 100g", 1, true) and all:find("guides", 1, true), "said to be about, and whose number it is: " .. all)
    t:ok(all:find("a kodo) is included", 1, true) ~= nil, "the first mount is in it")
    local first = MT.Step("mount", { hasRiding = true }, { trainer = "Kar", vendor = "Harb", what = "a kodo" }, nil)
    t:eq(first.who, "Harb", "the mount: at the vendor")
    t:eq(first.cost, nil, "no price on it: it's paid for")
    t:ok(table.concat(first.details, " "):find("about 20g", 1, true) ~= nil, "a second one's price is told")
    for _, race in ipairs({ "Human", "Scourge", "none of them" }) do
        for class, spell in pairs({ PALADIN = r.classMount.PALADIN, WARLOCK = r.classMount.WARLOCK, DRUID = false }) do
            local ok, g = pcall(MT.Step, "riding", { classMount = spell or nil }, ns:Get("mount", race) or {}, nil)
            t:ok(ok and g.cost == 100 * G, race .. " " .. class .. ": the step builds")
        end
    end
end)

ns:Register("test", "mount: what Flow Auctions' Gold view saves for", function(t)
    local MT = ns.mounts
    local seen = { cost = 90 * G, level = 40 }
    local g = MT.Goal({ level = 40 }, seen)
    t:ok(g and g.need == 90 * G and g.level == 40, "at 40 and no riding: the trainer's price")
    t:ok(g and g.from:find("trainer showed you", 1, true) ~= nil, "and whose price it is")
    g = MT.Goal({ level = 36 }, nil)
    t:ok(g and g.need == 100 * G and g.from:find("guides", 1, true) ~= nil, "from 35 on, by the guides until a trainer was read")
    t:eq(MT.Goal({ level = 5 }, nil), nil, "level 5: nothing to save for yet")
    t:eq(MT.Goal({ level = 45, hasRiding = true }, seen), nil, "riding known: nothing")
    t:eq(MT.Goal({ level = 40, classMount = "Summon Felsteed" }, seen), nil, "a class quest brings it: nothing")
end)

ns:Register("test", "click: \"Learn riding\" in Flow Improvements opens the plan for its gold", function(t)
    local MT, GP = ns.mounts, ns.goldPlan
    local state, have, show, riding = MT.State, MT.Have, GP.Show, ns.db.mount.riding
    local opened, short, enough, early = 0, nil, nil, nil
    local ok, err = pcall(function()
        GP.Show = function() opened = opened + 1 end
        ns.db.mount.riding = { cost = 90 * G, level = 40, npc = "Test", at = 1 }
        MT.State = function() return { level = 40 } end
        MT.Have = function() return 63.4 * G end
        short = ns:Get("advisor", "mount").check()[1]
        MT.Have = function() return 90 * G end
        enough = ns:Get("advisor", "mount").check()[1]
        MT.State = function() return { level = 5 } end
        early = ns:Get("advisor", "mount").check()[1]
        ns.advisor.Open(short)
    end)
    MT.State, MT.Have, GP.Show, ns.db.mount.riding = state, have, show, riding
    t:ok(ok, "it works" .. (ok and "" or (": " .. tostring(err))))
    if not ok then return end
    t:eq(short and short.text, "Learn riding: 90g (you have 63.4g), 26.6g to go", "what's left to find")
    t:eq(short and (ns.advisor.LinkOf(short, function() end)), "open", "the row has a link"); t:eq(opened, 1, "a click opens the plan")
    t:eq(enough, nil, "with the gold in hand the route says it"); t:eq(early, nil, "a new character hears nothing of it")
end)

ns:Register("test", "mount: the riding trainer's own price wins over Flow's", function(t)
    local MT = ns.mounts
    local function line(name, sub, category, level, cost) return { name = name, sub = sub, category = category, level = level, cost = cost } end
    local lessons = { line("Journeyman Riding", "", "unavailable", 60, 900 * G), line("Apprentice Riding", "", "unavailable", 40, 90 * G) }
    t:eq(MT.RidingLine(lessons).cost, 90 * G, "the first lesson, not the level 60 one")
    t:eq(MT.RidingLine({ line("Riding", "Apprentice", "available", 40, 5) }).cost, 5, "named by its rank")
    t:eq(MT.RidingLine({ line("Riding", "Journeyman", "available", 60, 5) }), nil, "a higher rank isn't it")
    t:eq(MT.RidingLine({ line("Apprentice Riding", "", "used", 40, 5) }), nil, "already learned: nothing to pay")
    t:eq(MT.RidingLine({ line("Riding Boots", "", "available", 1, 5), line("Striding", "", "available", 1, 5) }), nil, "only the word in it: not riding")
    t:ok(not MT.IsRidingTrainer("Nobody", { line("Moonfire", "Rank 2", "available", 10, 5), line("Striding", "", "available", 1, 5) }), "a class trainer isn't a riding trainer")
    t:ok(MT.IsRidingTrainer("Kar Stormsinger", {}), "known by name, whatever is listed")

    local store = {}
    t:eq(MT.Take(store, "Nobody", { line("Moonfire", "Rank 2", "available", 10, 5) }, 1), false, "another trainer: nothing read")
    t:eq(store.offered, nil, "nor kept")
    t:eq(MT.Take(store, "Kar Stormsinger", { line("Kodo Riding", "", "available", 40, 90 * G) }, 1), false, "a name Flow doesn't know: no price from it")
    t:ok(store.riding == nil and store.offered.lines[1]:find("Kodo Riding", 1, true) ~= nil, "but the diagnostics get what was listed")
    t:eq(MT.Take(store, "Kar Stormsinger", lessons, 2), true, "the price read")
    t:eq(MT.Take(store, "Kar Stormsinger", lessons, 3), false, "the same again: no news")
    local cost, level, read = MT.Price(store.riding)
    t:eq(cost, 90 * G, "used as it is, no second discount")
    t:eq(level, 40, "its level")
    t:eq(read, true, "known to be the trainer's")
    t:eq(MT.Total({}, store.riding), 90 * G, "what to save goes by it")
    local g = MT.Step("riding", {}, {}, store.riding)
    t:eq(g.cost, 90 * G, "the step too")
    t:ok(not table.concat(g.details, " "):find("About", 1, true), "and it isn't called about any more")
    t:eq(MT.Next({ level = 31 }, { cost = 5, level = 35 }), "save", "a lower level at the trainer: save from earlier")
    t:eq(MT.Next({ level = 35 }, { cost = 5, level = 35 }), "riding", "and learn it then")
    cost, level, read = MT.Price({ cost = 0, level = 0 })
    t:ok(cost == 100 * G and level == 40 and read == false, "no price read: Flow's own")
    local ok, lines = pcall(MT.Lines)
    t:ok(ok and tostring(lines[1]):find("Flow: mount", 1, true) ~= nil, "the diagnostics' lines build" .. (ok and "" or ": " .. tostring(lines)))
    t:ok((pcall(ns.trainer.Services)), "asking with no trainer open is no error")
end)

ns:Register("test", "mount: the savings line says what's left and your best zone", function(t)
    local MT = ns.mounts
    local text, enough = MT.SaveText(40, 100 * G, 40.2 * G, false, { zone = "Hillsbrad Foothills", perHour = 3.3 * G })
    t:eq(text, "Save for your mount at level 40: about 100g (you have 40.2g), 59.8g to go; your best zone this week, Hillsbrad Foothills, made 3.3g an hour", "with a zone")
    t:eq(enough, false, "not there yet")
    local short = "Save for your mount at level 40: about 100g (you have 40.2g), 59.8g to go"
    t:eq((MT.SaveText(40, 100 * G, 40.2 * G, false, nil)), short, "no zone: only what's left")
    t:eq((MT.SaveText(40, 100 * G, 40.2 * G, false, { zone = "Mulgore", perHour = 0.4 * G })), short, "a zone that pays little isn't named")
    t:eq((MT.SaveText(40, 90 * G, 40.2 * G, true, nil)), "Save for your mount at level 40: 90g (you have 40.2g), 49.8g to go", "the trainer's price: no about")
    text, enough = MT.SaveText(40, 100 * G, 100 * G, false, { zone = "Mulgore", perHour = 9 * G })
    t:eq(text, "You have the gold for your mount at level 40: it costs about 100g (you have 100g)", "enough: said shortly, no zone")
    t:eq(enough, true, "and known to be enough")
    local K = ns.advisor.KeyOf
    t:eq(K({ source = "mount", hideAs = "save", text = "x Mulgore" }), K({ source = "mount", hideAs = "save", text = "x Desolace" }), "hidden, it stays hidden when the zone changes")
    local ok, list = pcall(ns:Get("advisor", "mount").check)
    t:ok(ok and type(list) == "table" and #list <= 1, "one line of advice at most" .. (ok and "" or ": " .. tostring(list)))
end)

ns:Register("test", "farming log: your best zone is one that pays again, not one lucky drop", function(t)
    local F = ns.farmLog
    local value = function(id) return ({ [1] = 846000, [2] = 1800, [3] = 100 })[id] end
    local d = {}
    t:eq(F.Steady(F.Rows(d, 0, value)), nil, "nothing looted: no zone")
    F.AddItem(d, 20261220, "Hillsbrad Foothills", "kills", 1, 1)      -- (the one sword)
    F.AddItem(d, 20261220, "Hillsbrad Foothills", "kills", 2, 9)
    F.AddTime(d, 20261220, "Hillsbrad Foothills", 3600)
    local z = F.Steady(F.Rows(d, 0, value))
    t:near(z.perHour, 16200, 0.01, "the sword is left out, the cloth counts")
    F.AddItem(d, 20261220, "Desolace", "skinning", 2, 20)
    F.AddTime(d, 20261220, "Desolace", 3600)
    z = F.Steady(F.Rows(d, 0, value))
    t:eq(z.zone, "Desolace", "so the zone that pays every hour is the best")
    t:near(z.perHour, 36000, 0.01, "at its whole rate: many of one thing isn't luck")
    F.AddItem(d, 20261220, "Mulgore", "kills", 2, 50)
    F.AddTime(d, 20261220, "Mulgore", F.STEADY_SECS - 30)
    t:eq(F.Steady(F.Rows(d, 0, value)).zone, "Desolace", "too short a time there: not named")
    t:eq(F.Steady(F.Rows({ [20261220] = { Ashenvale = { s = 7200, c = 0, i = { kills = { [1] = 1 } } } } }, 0, value)), nil, "only a lucky drop: no zone")
    local ok, best = pcall(F.BestZone)
    t:ok(ok and (best == nil or (best.zone and best.perHour > 0)), "yours: a zone or nothing" .. (ok and "" or ": " .. tostring(best)))
    t:eq(select(2, pcall(F.BestZone)), best, "asked again at once: the kept answer")
end)

ns:Register("test", "mount: Learn riding says its price is a guess and that looking is free, until the trainer's is read", function(t)
    local MT = ns.mounts
    local learn = MT.Step("riding", {}, { trainer = "Kar" }, nil)
    t:eq(MT.GuessLine(learn, nil, true, 52.5 * G),
        "The 100g is a guess. Right-click to set your waypoint there: looking at the trainer's price is free.", "a guess, and a place to go to")
    t:eq(MT.GuessLine(learn, nil, false, 52.5 * G), nil, "no place: nowhere to set it")
    t:eq(MT.GuessLine(learn, nil, true, 100 * G), nil, "you can pay: the route goes there by itself")
    local seen = { cost = 90 * G, level = 40, npc = "Kar" }
    t:eq(MT.GuessLine(MT.Step("riding", {}, { trainer = "Kar" }, seen), seen, true, 5 * G), nil, "the trainer's price read: gone")
    t:eq(MT.GuessLine(MT.Step("mount", { hasRiding = true }, { vendor = "Harb" }, nil), nil, true, 5 * G), nil, "the mount's own step has no price")
end)

ns:Register("test", "click: a held Learn riding step has the line in its tooltip, and its right-click sets the waypoint", function(t)
    if InCombatLockdown() then return end
    local MT, N, M, Menu, with = ns.mounts, ns.nav, ns.mapOverlay, ns.menu, ns.tests.With
    local spot = { map = 1420, x = 0.6, y = 0.5 }   -- (no world place: the same spot wherever you stand)
    local kept, found = ns.db.mount.riding, nil
    ns.db.mount.riding = nil
    local ok, err = pcall(function()
        with(MT, "State", function() return { level = 40 } end, function()
            with(MT, "Have", function() return 52.5 * G end, function()
                with(ns.places, "Points", function() return { spot } end, function() found = ns:Get("navGoal", "mount").collect() end)
            end)
        end)
    end)
    ns.db.mount.riding = kept
    if not ok then error(err, 0) end
    local g = found and found[1]
    if not (g and g.npcs) then t:ok(true, "(a race with no riding trainer in Flow's list)") return end
    g.key, g.blockedBy = "test:mount:held", "needs 100g (you have 52.5g)"   -- (as the route holds it: Nav.lua)
    local tt = N._textTooltip()
    N:FillDetails(tt, g)
    t:ok(table.concat(tt.lines, "\n"):find("The 100g is a guess. Right-click to set your waypoint there", 1, true) ~= nil, "the held step's tooltip and card say it")

    if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    if not (row and row:GetScript("OnClick")) then t:ok(true, "(no Flow Router rows: not checked)") return end
    local was = { row.key, row.goal, row.blocked, row.isHidden, row.fold }
    row.key, row.goal, row.blocked, row.isHidden, row.fold = g.key, g, g, false, nil
    local okC, errC = pcall(row:GetScript("OnClick"), row, "RightButton")
    row.key, row.goal, row.blocked, row.isHidden, row.fold = was[1], was[2], was[3], was[4], was[5]
    t:ok(okC, "the right-click runs" .. (okC and "" or ": " .. tostring(errC)))
    local entry
    for _, it in ipairs(Menu.items or {}) do if tostring(it.text):find("your waypoint", 1, true) and not entry then entry = it end end
    t:ok(entry and not entry.disabled, "the held step's menu has an entry for your waypoint")
    local set
    if entry then
        with(ns.waypoint, "Set", function(_, map, x, y, note) set = { map, x, y, note } end, function() Menu.Click(entry) end)
    end
    t:ok(set and set[1] == spot.map and set[2] == spot.x and set[3] == spot.y, "and it goes to the trainer")
    t:eq(set and set[4], "Learn riding", "named for the step")
    Menu:Close()
end)
