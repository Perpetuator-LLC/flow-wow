-- Self-tests for the Flow Buffs list (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- anything touched is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "your buffs: rows in order, times, the cap and the dock", function(t)
    local B = ns.buffStrip
    t:eq(B.Time(7200), "2 h", "hours"); t:eq(B.Time(600), "10 min", "minutes"); t:eq(B.Time(45), "45 s", "seconds")
    t:eq(B.Time(nil), nil, "no time: none shown")
    local rows = B.Sort({ { name = "Fort", at = 1300 }, { name = "Thorns", at = math.huge }, { name = "Mark", at = 130 },
                          { name = "Aura", at = math.huge } }, "soonest")
    t:eq(rows[1].name, "Mark", "soonest to run out first"); t:eq(rows[2].name, "Fort", "then the next")
    t:eq(rows[3].name, "Aura", "then the ones with no end, by name"); t:eq(rows[4].name, "Thorns", "the last of them")
    t:eq(B.Left(rows[1], 100), 30, "seconds left, from the time it ends")
    t:eq(B.Left(rows[3], 100), nil, "no end: no time")
    local peaks = B.Peaks({ Gone = 50 }, rows, 100)
    t:eq(peaks.Fort, 1200, "the bar's full length is the longest time seen")
    B.Peaks(peaks, rows, 400)
    t:eq(peaks.Fort, 1200, "and stays as the time runs down")
    t:eq(peaks.Gone, nil, "a buff no longer on you is forgotten")
    local shown, more = B.Cap(3, B.MAX)
    t:ok(shown == 3 and more == 0, "a few buffs: all listed")
    shown, more = B.Cap(B.MAX + 4, B.MAX)
    t:ok(shown == B.MAX and more == 4, "many: " .. B.MAX .. " rows, the rest counted")
    shown, more = B.Cap(40, math.huge)
    t:ok(shown == 40 and more == 0, "\"All\": every one listed")
    t:eq(B.MoreText(4), "+4 more", "and said in one line")
    shown, more = B.Cap(nil, B.MAX)
    t:ok(shown == 0 and more == 0, "nothing read: nothing listed")
    local at = B.Dock({ l = 20, r = 250, b = 600, t = 700 }, 1920, 1080)
    t:eq(at and at[4], 600 - B.GAP, "docked under the player frame")
    t:eq(at and at[3], 20, "left edges in line")
    t:eq(B.Dock({ l = 20, r = 250, b = 10, t = 100 }, 1920, 1080), nil, "no room under it: no dock")
    t:eq(B.Dock(nil, 1920, 1080), nil, "no frame read: no dock")
end)

-- (The contributor's "rows stay while the game hides buffs in a fight", now by the one reader: ns.api.Buffs
-- answers nil when any name or time is hidden, and the rows from before stay.)
ns:Register("test", "your buffs: rows stay while the game hides buffs in a fight", function(t)
    local B = ns.buffStrip
    local last = { { name = "Old", at = 90 }, { name = "Seal", at = 150 }, { name = "Fort", at = 1000 }, { name = "Aura", at = math.huge } }
    local read = { { name = "Mark", at = 400 } }
    local rows, fresh = B.Latest(last, read, 100)
    t:ok(rows == read and fresh == true, "a clean read is the truth: nothing carried")
    rows, fresh = B.Latest(last, nil, 100)
    t:ok(rows == last and fresh == false, "hidden: the rows seen before stay")
    t:eq(#rows, 3, "but for the one past its time")
    t:eq(rows[1].name, "Seal", "a buff seen before stays"); t:eq(B.Left(rows[1], 100), 50, "and its time counts down by itself")
    t:eq(rows[3].at, math.huge, "one with no timer stays")
    rows = B.Latest(nil, nil, 100)
    t:eq(rows, nil, "nothing seen before: nothing carried")
    t:ok(type(ns.api.Buffs) == "function", "the read is Compat's, beside ns.api.Buff")
    local ok, list = pcall(ns.api.Buffs, "player")
    t:ok(ok and (list == nil or type(list) == "table"), "it answers a list, or nil when the game won't say")
    if ok and type(list) == "table" and list[1] then
        t:ok(type(list[1].name) == "string" and type(list[1].at) == "number", "a row has its name and the time it ends")
    end
end)

ns:Register("test", "click: the Flow Buffs tick and /flow buffs on, off", function(t)
    local B = ns.buffStrip
    ns.db.screen = ns.db.screen or {}
    local was, wasPlace = ns.db.screen.buffStrip, ns.db.screen.buffStripPlace
    local def
    for _, d in ipairs(ns.settings.extraChecks) do
        if type(d) == "table" and d.frame == "FlowBuffStrip" then def = d end
    end
    t:ok(def ~= nil, "the tick is in Flow Settings")
    if def then
        t:eq(ns.settings.PlaceOf(def, "use"), "key", "with the self button's ticks")
        t:ok(tostring(def.note):find("not checked in game yet", 1, true) ~= nil, "and says it isn't checked in game yet")
        ns.db.screen.buffStrip = nil
        t:eq(def.get(), false, "off as it comes")
        local ok, err = pcall(def.set, true)
        t:ok(ok, "ticking it works" .. (ok and "" or (": " .. tostring(err))))
        t:ok(def.get() == true and B.Built(), "on: the list is made")
        local f = _G.FlowBuffStrip
        t:ok(f ~= nil and not f:IsMouseEnabled(), "it takes no mouse: clicks go through to the world")
        ok, err = pcall(def.set, false)
        t:ok(ok, "unticking it works" .. (ok and "" or (": " .. tostring(err))))
        t:ok(def.get() == false and f ~= nil and not f:IsShown(), "off: nothing shown")
    end
    with(ns, "Print", function() end, function()
        local ok, err = pcall(ns.commands.buffs, "on")
        t:ok(ok and B.Shown(), "/flow buffs on" .. (ok and "" or (": " .. tostring(err))))
        ok, err = pcall(ns.commands.buffs, "off")
        t:ok(ok and not B.Shown(), "/flow buffs off" .. (ok and "" or (": " .. tostring(err))))
        ok, err = pcall(ns.commands.buffs, "")
        t:ok(ok and not B.Shown(), "/flow buffs alone only says how it stands" .. (ok and "" or (": " .. tostring(err))))
    end)
    ns.db.screen.buffStripPlace = wasPlace
    if was == true then pcall(B.Set, true) end
    ns.db.screen.buffStrip = was
end)

-- (26.52.1) "I should be able to select how many buffs I want etc, maybe even adjust width?" The layout is pure:
-- count, per row and size in, the frame's width and height and every cell's place out.
ns:Register("test", "your buffs: the layout from count, per row and size", function(t)
    local B = ns.buffStrip
    local o = { style = "icons", dir = "down", perRow = 4, size = 20, width = 220 }
    local lay = B.Layout(10, o)
    t:eq(lay.point, "TOPLEFT", "icons growing down hang from the top left")
    t:eq(lay.cols, 4, "four to a row")
    t:eq(lay.cellW, 20, "an icon is as wide as its size"); t:eq(lay.cellH, 20 + B.UNDER, "and its time's line under it")
    t:eq(lay.w, 4 * (20 + B.ICON_GAP) - B.ICON_GAP, "ten icons four to a row: four wide")
    t:eq(lay.h, 3 * (20 + B.UNDER + 2) - 2, "and three rows high")
    t:eq(lay.lineW, lay.w, "the strip is one full row wide")
    t:ok(lay.at[1][1] == 0 and lay.at[1][2] == 0, "the first at the corner")
    t:ok(lay.at[4][1] == 3 * (20 + B.ICON_GAP) and lay.at[4][2] == 0, "the fourth at the end of the row")
    t:ok(lay.at[5][1] == 0 and lay.at[5][2] == -(20 + B.UNDER + 2), "the fifth starts the next row, under the first")
    t:ok(lay.at[10][1] == 20 + B.ICON_GAP and lay.at[10][2] == -2 * (20 + B.UNDER + 2), "the tenth: second in the third row")
    o.dir = "up"
    lay = B.Layout(10, o)
    t:ok(lay.point == "BOTTOMLEFT" and lay.at[5][2] == 20 + B.UNDER + 2, "growing up: the next row stands above")
    o.dir = "left"
    lay = B.Layout(10, o)
    t:ok(lay.point == "TOPRIGHT" and lay.at[2][1] == -(20 + B.ICON_GAP), "growing left: filled right to left")
    o.dir, o.size, o.perRow = "down", 32, 6
    lay = B.Layout(3, o)
    t:eq(lay.w, 3 * (32 + B.ICON_GAP) - B.ICON_GAP, "bigger icons: three of them wider, one short row")
    t:eq(lay.lineW, 6 * (32 + B.ICON_GAP) - B.ICON_GAP, "the strip still a full row of six")
    lay = B.Layout(2, { style = "icons", dir = "down", perRow = 4, size = 20, width = 220, from = 50 })
    t:eq(lay.at[1][2], -50, "debuffs apart start after the room the buffs used")
    local list = { style = "list", dir = "down", perRow = 8, size = 24, width = 160 }
    lay = B.Layout(3, list)
    t:eq(lay.cols, 1, "a list growing down is one column, whatever per row says")
    t:ok(lay.w == 160 and lay.h == 3 * (24 + B.BAR), "as wide as the list width you chose, a row each")
    t:eq(lay.at[3][2], -2 * (24 + B.BAR), "the third two rows down")
    list.dir, list.perRow, list.size = "right", 2, 20
    lay = B.Layout(3, list)
    t:ok(lay.at[2][1] == 160 + B.SIDE_GAP and lay.at[2][2] == 0, "a list growing right: side by side")
    t:ok(lay.at[3][1] == 0 and lay.at[3][2] == -(20 + B.BAR), "and per row wraps it")
    lay = B.Layout(0, list)
    t:ok(lay.w == 0 and lay.h == 0, "nothing: no room")
    t:eq(B.Cols("icons", "down", nil), 1, "no per row: one")
    t:eq(B.Short(7200), "2h", "under an icon: hours short"); t:eq(B.Short(600), "10m", "minutes"); t:eq(B.Short(45), "45", "seconds")
    t:eq(B.CountText(0), "All", "a count of 0 is all"); t:eq(B.CountText(12), "12", "the rest are numbers")
end)

ns:Register("test", "your buffs: options are saved, read back after a reload, and a bad one reads as the default", function(t)
    local B = ns.buffStrip
    ns.db.screen = ns.db.screen or {}
    local was = ns.db.screen.buffStripLook
    ns.db.screen.buffStripLook = nil
    t:eq(B.Opt("count"), B.MAX, "nothing saved: the default count")
    t:eq(B.Opt("order"), "still", "and the short ones at the moving end")
    with(B, "Refresh", function() end, function()
        t:ok(B.SetOpt("count", 16) and B.SetOpt("style", "icons") and B.SetOpt("order", "soonest") and B.SetOpt("debuffs", "apart"),
            "the options take what the menu offers")
        t:eq(B.SetOpt("count", 7.5), false, "not a whole number: refused")
        t:eq(B.SetOpt("style", "grid"), false, "a look Flow doesn't have: refused")
        t:eq(B.SetOpt("nope", 1), false, "an option Flow doesn't have: refused")
    end)
    local saved = ns.db.screen.buffStripLook
    t:ok(type(saved) == "table" and saved.count == 16 and saved.style == "icons" and saved.order == "soonest",
        "saved in Flow's saved data, beside the strip's place")
    -- A reload: the game hands the saved table back as a new one.
    local copy = {}
    for k, v in pairs(saved) do copy[k] = v end
    ns.db.screen.buffStripLook = copy
    t:ok(B.Opt("count") == 16 and B.Opt("style") == "icons" and B.Opt("debuffs") == "apart", "read back after a reload")
    t:eq(B.Opt("order"), "soonest", "the order too")
    t:eq(B.Count(), 16, "the count is the cap")
    copy.count = 0
    t:eq(B.Count(), math.huge, "\"All\": no cap")
    copy.size, copy.debuffs = 999, "sometimes"
    t:eq(B.Opt("size"), B.ROW, "a size Flow can't use reads as the default")
    t:eq(B.Opt("debuffs"), "off", "and so does a debuff choice it doesn't know")
    ns.db.screen.buffStripLook = "broken"
    t:eq(B.Opt("count"), B.MAX, "saved data that isn't a table: the defaults")
    ns.db.screen.buffStripLook = was
end)

ns:Register("test", "settings: a menu's choices are one row of buttons in Flow Settings", function(t)
    local S = ns.settings
    local f = function() end
    local items = { { title = true, text = "Flow Buffs" }, { text = "Sort", checked = true, func = f },
        { text = "Move", menuOnly = true, func = f },
        { title = true, text = "How many" }, { choice = "How many", text = "4", radio = true, func = f },
        { choice = "How many", text = "8", radio = true, checked = true, func = f },
        { title = true, text = "Look" }, { choice = "Look", text = "List", radio = true, checked = true, func = f },
        { choice = "Look", text = "Icons", radio = true, func = f } }
    local runs = S.ChoiceRuns(items)
    t:eq(#runs, 3, "a tick and two choices; the titles and the menu-only row left out")
    t:ok(runs[1].item.text == "Sort" and runs[1].choice == nil, "the tick as it was")
    t:ok(runs[2].choice == "How many" and table.concat(runs[2].options, ",") == "4,8", "a choice's entries are its buttons")
    t:eq(S.ChoiceNow(items, "How many"), "8", "the one in use is lit")
    t:ok(S.ChoiceItem(items, "Look", "Icons") == items[9], "a button finds its entry by its words")
    t:eq(S.ChoiceItem(items, "Look", "8"), nil, "and only in its own choice")
    local pane = ns:Get("editPane", "buffs")
    t:ok(pane ~= nil and S.HOMES.buffs.hud == "buffs", "Flow Buffs' options are a tab of Flow HUD")
    if pane then
        local ok, list = pcall(pane.rows)
        local choices = {}
        for _, r in ipairs(ok and S.ChoiceRuns(list) or {}) do if r.choice then choices[#choices + 1] = r.choice end end
        t:eq(table.concat(choices, " | "), "Order | Debuffs | Debuffs' size | Debuffs' look | How many debuffs | How many buffs | Icon size | List width | Icons per row | Look | Grow | Icons across | Icons up and down",
            "every choice of the menu, each one row")
    end
end)

ns:Register("test", "click: right-click Flow Buffs opens its options, and each entry changes its setting", function(t)
    local B = ns.buffStrip
    ns.db.screen = ns.db.screen or {}
    local wasOn, wasLook, wasWeapon = ns.db.screen.buffStrip, ns.db.screen.buffStripLook, ns.db.screen.buffStripWeapon
    local wasPlace = ns.db.screen.buffStripPlace
    local placeCopy = {}
    for k, v in pairs(wasPlace or {}) do placeCopy[k] = v end
    ns.db.screen.buffStripLook, ns.db.screen.buffStripWeapon = nil, nil   -- (a stone on your weapon would be one row more)
    local now = GetTime()
    local function fake()
        local out = {}
        for i = 1, 6 do out[i] = { name = "Test buff " .. i, at = now + 60 * i } end
        return out
    end
    with(ns.api, "Buffs", function() return fake() end, function()
    with(ns.api, "Debuffs", function() return { { name = "Test curse", at = now + 30, harm = true } } end, function()
        local ok, err = pcall(B.Set, true)
        t:ok(ok and B.Shown(), "Flow Buffs on" .. (ok and "" or (": " .. tostring(err))))
        B.SetGrow("down")
        B.SetOpt("style", "icons"); B.SetOpt("perRow", 4); B.SetOpt("size", 24)
        local f5, strip = B.Face(5), _G.FlowBuffStrip
        t:ok(f5 ~= nil and f5:IsShown(), "six buffs: the fifth is shown")
        if f5 and strip then
            local p, _, rp, x, y = f5:GetPoint(1)
            t:ok(p == "TOPLEFT" and rp == "TOPLEFT", "it hangs from the strip's top left")
            t:near(x, 0, 0.01, "four to a row: the fifth starts the second row")
            t:near(y, -(24 + B.UNDER + 2), 0.01, "one icon and its time's line down")
            t:near(strip:GetWidth(), 4 * (24 + B.ICON_GAP) - B.ICON_GAP, 0.01, "the strip is one row of four wide")
            t:near(f5:GetWidth(), 24, 0.01, "an icon is the size you chose")
            t:ok(not strip:IsMouseEnabled() and f5:IsMouseEnabled(), "the strip still lets clicks through; a buff takes them")
        end
        B.SetOpt("debuffs", "apart")
        local f7 = B.Face(7)
        t:ok(f7 ~= nil and f7:IsShown() and f7.row and f7.row.harm, "debuffs apart: after the six buffs, with a red edge")
        B.SetOpt("count", 4)
        t:ok(B.Face(5) and B.Face(5).row and B.Face(5).row.harm, "four at most: the fifth place is the debuff's")
        t:eq(strip and strip.more and strip.more:GetText(), "+2 more", "and the rest are counted")
        -- The right-click, as a click would.
        local f1 = B.Face(1)
        local okC, errC = pcall(function() f1:GetScript("OnMouseUp")(f1, "RightButton") end)
        t:ok(okC, "the right-click runs" .. (okC and "" or (": " .. tostring(errC))))
        local items = ns.menu.items or {}
        local function find(choice, text)
            for _, it in ipairs(items) do
                if it.choice == choice and it.text == text then return it end
                if choice == nil and it.text == text and not it.choice then return it end
            end
            return nil
        end
        local named = false
        for _, it in ipairs(items) do if it.title and it.text == B.NAME then named = true end end
        t:ok(named, "its menu opens, named Flow Buffs")
        local C = B.CHOICES
        local function pick(choice, text, check, what)
            local it = find(choice, text)
            local okP = it and pcall(it.func)
            t:ok(okP and check(), what)
        end
        for _, c in ipairs(B.COUNTS) do
            pick(C.count, B.CountText(c), function() return B.Opt("count") == c end, "How many buffs: " .. B.CountText(c))
        end
        for _, s in ipairs(B.STYLES) do pick(C.style, s[2], function() return B.Opt("style") == s[1] end, "Look: " .. s[2]) end
        for _, c in ipairs(B.PER_ROW) do pick(C.perRow, tostring(c), function() return B.Opt("perRow") == c end, "Icons per row: " .. c) end
        for _, w in ipairs(B.WIDTHS) do pick(C.width, w[2], function() return B.Opt("width") == w[1] end, "List width: " .. w[2]) end
        for _, s in ipairs(B.SIZES) do pick(C.size, tostring(s), function() return B.Opt("size") == s end, "Icon size: " .. s) end
        for _, d in ipairs(ns.GROWS) do
            pick(C.grow, d:sub(1, 1):upper() .. d:sub(2), function() return ns.db.screen.buffStripPlace.grow == d end, "Grow: " .. d)
        end
        pick(C.grow, ns.ByPlaceText(ns.GrowOf(nil, strip, "list")), function() return ns.db.screen.buffStripPlace.grow == nil end, "Grow: by its place")
        for _, m in ipairs(B.DEBUFF_MODES) do pick(C.debuffs, m[2], function() return B.Opt("debuffs") == m[1] end, "Debuffs: " .. m[2]) end
        for _, c in ipairs(B.DEBUFF_COUNTS) do
            pick(C.debuffCount, B.CountText(c), function() return B.Opt("debuffCount") == c end, "How many debuffs: " .. B.CountText(c))
        end
        for _, v in ipairs(B.DEBUFF_SIZES) do pick(C.debuffSize, tostring(v), function() return B.DebuffSize() == v end, "Debuffs' size: " .. v) end
        for _, v in ipairs(B.DEBUFF_STYLES) do pick(C.debuffStyle, v[2], function() return B.DebuffStyle() == v[1] end, "Debuffs' look: " .. v[2]) end
        for _, v in ipairs(ns.buffOrder.WAYS) do pick(C.order, v[2], function() return B.Opt("order") == v[1] end, "Order: " .. v[2]) end
        pick(nil, "Show Flow Buffs", function() return not B.Shown() end, "Show Flow Buffs: unticked hides it")
        pick(nil, "Show Flow Buffs", function() return B.Shown() end, "and ticked shows it again")
        local asked
        with(ns.settings, "OpenFor", function(_, w) asked = w return true end, function()
            pick(nil, "Open in Flow HUD", function() return asked == "buffs" end, "Flow HUD opens at its tab")
        end)
        local entered, selected = false, nil
        with(ns, "buttonEdit", { active = false, Enter = function() entered = true end }, function()
            with(ns.editPanes, "Select", function(k) selected = k end, function()
                pick(nil, "Move in Flow Edit Mode", function() return entered and selected == "buffs" end,
                    "Move in Flow Edit Mode: edit mode with Flow Buffs' options")
            end)
        end)
        ns.menu:Close()
    end)
    end)
    -- Put back: the switch, the look and the place as they were (and the strip as they say).
    ns.db.screen.buffStripLook, ns.db.screen.buffStripWeapon = wasLook, wasWeapon
    if wasPlace then
        for k in pairs(wasPlace) do wasPlace[k] = nil end
        for k, v in pairs(placeCopy) do wasPlace[k] = v end
    end
    ns.db.screen.buffStripPlace = wasPlace
    ns.db.screen.buffStrip = wasOn
    if wasOn == true then pcall(B.Start) else pcall(B.Stop) end
end)

ns:Register("test", "click: weapon enchants in the buff list: off until ticked, main hand first", function(t)
    local B = ns.buffStrip
    local tiles = B.WeaponTiles(true, 90000, 40, 1, false, 0, 0)
    t:ok(#tiles == 1 and tiles[1].left == 90 and tiles[1].count == 40 and tiles[1].slot == B.MAIN_SLOT, "main hand only")
    tiles = B.WeaponTiles(true, 1000, 0, 1, true, 2000, 0)
    t:ok(#tiles == 2 and tiles[1].slot == B.MAIN_SLOT and tiles[2].slot == B.OFF_SLOT and tiles[1].count == nil, "both hands, no charges")
    t:eq(#B.WeaponTiles(nil, nil, nil, nil, true, nil, 0), 0, "an unreadable time is left out")

    ns.db.screen = ns.db.screen or {}
    local was = ns.db.screen.buffStripWeapon
    local def
    for _, d in ipairs(ns.settings.extraChecks) do
        if d.label == "Show weapon enchants in that list (stones, oils, poisons)" then def = d end
    end
    t:ok(def and def.get and def.set, "the tick is in Flow Settings")
    if def and def.get and def.set then
        ns.db.screen.buffStripWeapon = nil
        t:eq(def.get(), false, "off as it comes")
        t:ok(pcall(def.set, true) and def.get() == true, "a click ticks it")
        t:ok(pcall(def.set, false) and def.get() == false, "a click unticks it")
    end
    ns.db.screen.buffStripWeapon = was
end)

ns:Register("test", "your buffs: what's on a weapon is read off its tooltip, by the shape of the line", function(t)
    local B = ns.buffStrip
    t:eq(B.EnchantText({ "Worn Mace", "Main Hand", "5 - 10 Damage", "(4.4 damage per second)", "Sharpened +2 (28 min)", "Durability 20 / 25" }),
        "Sharpened +2", "a stone and its time")
    t:eq(B.EnchantText({ "Dirk", "|cff00ff00Instant Poison (28 min) (40 Charges)|r" }), "Instant Poison", "a poison, its time and charges, without the colour")
    t:eq(B.EnchantText({ "Dolch", "Sofort wirkendes Gift (1 Std.)" }), "Sofort wirkendes Gift", "another language")
    t:eq(B.EnchantText({ "Staff", "Minor Wizard Oil (1 |4hour:hrs;)" }), "Minor Wizard Oil", "the game's own plural code")
    t:eq(B.EnchantText({ "Axe", "+3 Weapon Damage", "(2.5%)", "Defias Set (0/5)", "Use: Smash it. (5 Min Cooldown)", "Use: Smash it. (5 min)" }), nil,
        "an enchant for good, a set and a use line aren't it")
    t:eq(B.EnchantText({}), nil, "nothing said: no name")
    t:eq(B.EnchantText(nil), nil, "no tooltip: no name")
end)

ns:Register("test", "hover: a stone on your weapon has a row of its own, and pointing at it shows the weapon", function(t)
    local B, T = ns.buffStrip, ns.auraTip
    ns.db.screen = ns.db.screen or {}
    local S = ns.db.screen
    local wasOn, wasLook, wasWeapon = S.buffStrip, S.buffStripLook, S.buffStripWeapon
    S.buffStripLook, S.buffStripWeapon = { order = "soonest" }, nil
    local now = GetTime()
    local asked, says, read, told = 0, { true, 60000, 40, 900001, true, 120000, 0, 900001 }, 0, nil
    local tt = { lines = {}, NumLines = function(self) return #self.lines end }
    function tt:ClearLines() self.lines = {} end
    function tt:SetText(s) self.lines = { s } end
    function tt:AddLine(s) self.lines[#self.lines + 1] = s end
    function tt:Show() self.shown = true end
    function tt:Hide() self.shown = false; self.owner = nil end
    function tt:IsShown() return self.shown end
    function tt:SetOwner(f) self.owner = f; self.lines = {} end
    function tt:IsOwned(f) return self.owner == f end
    function tt:SetInventoryItem(unit, slot) told = { unit, slot }; self.lines = { "Worn Mace", "Sharpened +2 (1 min)" }; return true end
    local at = T.Hovering()
    if at then T.Leave(at) end
    local ok, err = pcall(function()
        with(T, "stats", { hovers = 0, ways = {}, closed = 0, covered = 0 }, function()
        with(T, "tt", tt, function()
        with(ns.api, "Buffs", function() return { { name = "Test buff", inst = 11, at = now + 90 } } end, function()
        with(B, "WeaponInfo", function() asked = asked + 1 return says end, function()
        with(B, "WeaponLines", function() read = read + 1 return { "Worn Mace", "Sharpened +2 (1 min)" } end, function()
            B.Set(true)
            t:ok(asked == 0 and read == 0, "unticked: the weapons aren't asked about")
            B.SetWeapons(true)
            local f1, f2, f3 = B.Face(1), B.Face(2), B.Face(3)
            t:ok(f1.row and f1.row.slot == B.MAIN_SLOT and f1.row.label == "Sharpened +2 (40)", "the main hand's first (a minute left), named, its charges beside it")
            t:ok(f2.row and f2.row.name == "Test buff", "the buff among them by its time")
            t:ok(f3.row and f3.row.name == "Sharpened +2, off hand", "the off hand's says so")
            local n = read
            B.Refresh()
            t:eq(read, n, "the weapon's words are read once, not at every read")
            t:ok(pcall(f1:GetScript("OnEnter"), f1) and told and told[1] == "player" and told[2] == B.MAIN_SLOT, "pointing at it asks for the weapon")
            t:ok(tt.shown and tt.lines[1] == "Worn Mace" and tt.lines[#tt.lines] == B.MENU_HINT, "the weapon's own tooltip, the hint last")
            pcall(f1:GetScript("OnLeave"), f1)
            tt.SetInventoryItem = nil
            pcall(f1:GetScript("OnEnter"), f1)
            local text = table.concat(tt.lines, " | ")
            t:ok(text:find("Sharpened +2", 1, true) and text:find(B.HAND[16], 1, true) and text:find("40 charges", 1, true) and text:find(" left", 1, true)
                and not text:find("Test buff", 1, true), "a client that won't show the weapon: the name, the hand, the charges and the time, never another buff's: " .. text)
            pcall(f1:GetScript("OnLeave"), f1)
            says = nil
            B.Refresh()
            t:ok(f1.row and f1.row.slot == B.MAIN_SLOT, "the game won't say (a fight): the rows stay and count down")
            says = {}
            B.Refresh()
            t:ok(f1.row and f1.row.name == "Test buff" and not f2:IsShown(), "worn off: only the buff is left")
            -- The menu's row is the same switch.
            local row
            for _, it in ipairs(B.MenuRows()) do if it.key == "weapons" then row = it end end
            t:ok(row and row.checked == true and pcall(row.func) and not B.WeaponShown(), "the right-click menu's tick turns it off")
        end)
        end)
        end)
        end)
        end)
    end)
    S.buffStripLook, S.buffStripWeapon, S.buffStrip = wasLook, wasWeapon, wasOn
    if wasOn == true then pcall(B.Start) else pcall(B.Stop) end
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)
