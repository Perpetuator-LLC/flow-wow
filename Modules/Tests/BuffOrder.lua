-- Self-tests for the order of Flow Buffs (Modules/BuffOrder.lua) and the debuffs beside your buffs (Modules/BuffStrip.lua, BuffsFight.lua;
-- 26.53.247). Same harness as Modules/Tests.lua; anything touched is put back.

local _, ns = ...
local O, B, BF, T = ns.buffOrder, ns.buffStrip, ns.buffsFight, ns.ties
local with = ns.tests.With
local HUGE = math.huge

local function names(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.name end
    return table.concat(out, " ")
end
-- A read: { name, seconds left, seconds in full (nil: the game doesn't say) }, in the game's order. -> marked and sorted
local function read(marks, now, list, way, peaks)
    local rows = {}
    for i, d in ipairs(list) do rows[i] = { name = d[1], at = d[2] and now + d[2] or HUGE, lasts = d[3] } end
    if peaks then B.Peaks(peaks, rows, now) end
    O.Mark(marks, rows, peaks)
    return O.Sort(rows, way or "still")
end
-- Flow Buffs on, with these on you (on.buffs, on.debuffs: the next read's; "hidden": the game won't say) and this look.
local function strip(t, look, grow, fn)
    ns.db.screen = ns.db.screen or {}
    local S = ns.db.screen
    local was = { S.buffStrip, S.buffStripLook, S.buffStripWeapon, S.buffStripPlace }
    local at = {}
    for k, v in pairs(S.buffStripPlace or {}) do at[k] = v end
    S.buffStripLook, S.buffStripWeapon = look, nil
    local on = { buffs = {}, debuffs = {} }
    local function list(key) return function()
        if on[key] == "hidden" then return nil end
        local out = {}
        for i, r in ipairs(on[key]) do out[i] = { name = r[1], at = r[2] and GetTime() + r[2] or HUGE, lasts = r[3], harm = key == "debuffs" or nil } end
        return out
    end end
    function on.Face(name)
        for i = 1, 20 do
            local f = B.Face(i)
            if f and f:IsShown() and f.row and f.row.name == name then return f end
        end
    end
    function on.At(name)
        local f = on.Face(name)
        if not f then return nil end
        local p, _, _, x, y = f:GetPoint(1)
        return p, x, y
    end
    local ok, err = pcall(with, ns.api, "Buffs", list("buffs"), function()
        with(ns.api, "Debuffs", list("debuffs"), function()
            B.Set(true)
            B.SetGrow(grow or "up")
            fn(on, _G.FlowBuffStrip)
        end)
    end)
    S.buffStripLook, S.buffStripWeapon = was[2], was[3]
    if was[4] then
        for k in pairs(was[4]) do was[4][k] = nil end
        for k, v in pairs(at) do was[4][k] = v end
    end
    S.buffStripPlace, S.buffStrip = was[4], was[1]
    if was[1] == true then pcall(B.Start) else pcall(B.Stop) end
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end

ns:Register("test", "your buffs: what lasts longest stands still, whatever is left of it (26.53.247)", function(t)
    local m = O.New()
    local rows = read(m, 0, { { "Shout", 100, 120 }, { "Fort", 300, 3600 }, { "Form" }, { "Mark", 1700, 1800 } })
    t:eq(names(rows), "Form Fort Mark Shout", "no end first, then by how long each lasts in full")
    t:ok(not rows[1].new and not rows[4].new, "the first read: nothing is new")
    rows = read(m, 50, { { "Renew", 15, 15 }, { "Shout", 50, 120 }, { "Fort", 250, 3600 }, { "Form" }, { "Mark", 1650, 1800 } })
    t:eq(names(rows), "Form Fort Mark Shout Renew", "a heal over time: outermost, the rest as they stood")
    t:ok(rows[5].new and not rows[4].new, "and only it is new")
    rows = read(m, 60, { { "Shout", 40, 120 }, { "Fort", 5, 3600 }, { "Mark", 1640, 1800 }, { "Form" }, { "Renew", 12, 15 } })
    t:eq(names(rows), "Form Fort Mark Shout Renew", "nearly run out, and told in another order: all where they were")
    -- As long as each other: the newest outermost, and cast again it keeps its place.
    m = O.New()
    read(m, 0, { { "A", 10, 12 } })
    rows = read(m, 2, { { "B", 12, 12 }, { "A", 8, 12 } })
    t:eq(names(rows), "A B", "the same length: the newest outermost")
    rows = read(m, 4, { { "B", 10, 12 }, { "A", 12, 12 } })
    t:eq(names(rows), "A B", "the first cast again: it keeps its place")
    rows = read(m, 5, { { "B", 9, 12 } })
    t:eq(names(rows), "B", "it's gone")
    rows = read(m, 6, { { "A", 12, 12 }, { "B", 8, 12 } })
    t:eq(names(rows), "B A", "and comes as a new one")
    -- Two of one name, from two players.
    m = O.New()
    rows = read(m, 0, { { "Renew", 15, 15 }, { "Renew", 9, 15 } })
    t:ok(rows[1].seq ~= rows[2].seq, "the same heal from two players: two rows, each its place")
end)

ns:Register("test", "your buffs: how long one lasts where the game doesn't say, and the other orders (26.53.247)", function(t)
    local m, peaks = O.New(), {}
    local rows = read(m, 0, { { "Short", 20 }, { "Long", 600 } }, "still", peaks)
    t:eq(names(rows), "Long Short", "not said: by the longest it was seen with")
    rows = read(m, 590, { { "Short", 18 }, { "Long", 10 } }, "still", peaks)
    t:eq(names(rows), "Long Short", "and that stays as it runs down")
    rows = read(m, 592, { { "Short", 16, 20 }, { "Long", 8, 600 } }, "still", peaks)
    t:eq(rows[1].len, 600, "said at last: the game's word")
    rows = read(m, 593, { { "Short", 15 }, { "Long", 7 } }, "still", peaks)
    t:ok(names(rows) == "Long Short" and rows[1].len == 600, "said once it stays, when the game hides it again")
    local list = { { "Fort", 900, 3600 }, { "Form" }, { "Shout", 30, 120 }, { "Aura" } }
    t:eq(names(read(O.New(), 0, list, "soonest")), "Shout Fort Aura Form", "soonest to run out first, no end last")
    t:eq(names(read(O.New(), 0, list, "game")), "Fort Form Shout Aura", "as the game gives them")
    -- Only some may show: the short ones do, and the list starts further in.
    t:eq(O.Skip(10, 4, "still"), 6, "the longest make room")
    t:ok(O.Skip(10, 4, "soonest") == 0 and O.Skip(3, 3, "still") == 0, "the other orders cut the end off, and all shown skip none")
end)

ns:Register("test", "your buffs: a tick \"Sort by time left\" from before: unticked stays the game's order, ticked gets the new one (26.53.247)", function(t)
    ns.db.screen = ns.db.screen or {}
    local was = ns.db.screen.buffStripLook
    local function opt(look) ns.db.screen.buffStripLook = look return B.Opt("order") end
    t:eq(opt(nil), "still", "nothing saved: the new order")
    t:eq(opt({ sortTime = true }), "still", "ticked: the new order")
    t:eq(opt({ sortTime = false }), "game", "unticked: the game's")
    t:eq(opt({ sortTime = false, order = "still" }), "still", "what you choose now counts")
    t:eq(opt({ order = "nonsense" }), "still", "a bad one reads as it comes")
    ns.db.screen.buffStripLook = was
end)

ns:Register("test", "your buffs: a short one comes and goes and every other row stays where it was, whichever way it grows (26.53.247)", function(t)
    for _, dir in ipairs(ns.GROWS) do
        strip(t, { style = "icons", perRow = 3, size = 24 }, dir, function(on)
            local four = { { "Shout", 100, 120 }, { "Fort", 300, 3600 }, { "Mark", 900, 1800 }, { "Form" } }
            on.buffs = four
            B.Refresh()
            local function places()
                local out = {}
                for _, r in ipairs(four) do out[#out + 1] = string.format("%s %s %.2f %.2f", r[1], on.At(r[1])) end
                return table.concat(out, ", ")
            end
            local before = places()
            local _, x, y = on.At("Form")
            t:ok(math.abs(x) < 0.01 and math.abs(y) < 0.01, dir .. ": the one with no end at the fixed corner")
            on.buffs = { { "Renew", 15, 15 }, four[1], four[2], four[3], four[4] }
            B.Refresh()
            t:ok(on.Face("Renew") ~= nil, dir .. ": the heal is there")
            t:eq(places(), before, dir .. ": it comes, nothing moves")
            on.buffs = "hidden"
            B.Refresh()
            t:eq(places(), before, dir .. ": the game hides them (a fight), nothing moves")
            on.buffs = four
            B.Refresh()
            t:ok(places() == before and not on.Face("Renew"), dir .. ": it goes, nothing moves")
        end)
    end
end)

ns:Register("test", "your buffs: only what has just come fades in, at its place (26.53.247)", function(t)
    local faded = {}
    with(B, "FadeIn", function(f) faded[#faded + 1] = f.row and f.row.name end, function()
        strip(t, {}, "up", function(on)
            on.buffs = { { "Fort", 300, 3600 } }
            B.Refresh(); B.Refresh()
            for i = #faded, 1, -1 do faded[i] = nil end
            on.buffs = { { "Renew", 15, 15 }, { "Fort", 299, 3600 } }
            B.Refresh()
            t:eq(table.concat(faded, " "), "Renew", "the heal, not the one that was there")
            B.Refresh()
            on.buffs = { { "Renew", 15, 15 }, { "Fort", 298, 3600 } }
            B.Refresh()
            t:eq(#faded, 1, "cast again: it doesn't blink")
        end)
    end)
    local f = CreateFrame("Frame", nil, UIParent)
    t:runs("the fade itself", B.FadeIn, f)
    f:Hide()
end)

ns:Register("test", "your buffs: debuffs beside them start level, in a size of their own, and neither moves the other (26.53.247)", function(t)
    for _, dir in ipairs({ "up", "down" }) do
        for _, side in ipairs({ "right", "left" }) do
            local o = { style = "list", dir = dir, perRow = 8, size = 24, width = 160, side = side, dstyle = "icons", dsize = 36 }
            local a, b, c = B.Arrange(2, 2, 0, o), B.Arrange(9, 2, 0, o), B.Arrange(2, 0, 0, o)
            local what = dir .. ", at the " .. side .. ": "
            t:ok(a.debuffs.at[1][1] == b.debuffs.at[1][1] and a.debuffs.at[1][2] == b.debuffs.at[1][2], what .. "more buffs don't move them")
            t:ok(a.buffs.at[2][2] == c.buffs.at[2][2] and a.used == c.used, what .. "nor they the buffs")
            t:eq(a.debuffs.point, (dir == "up" and "BOTTOM" or "TOP") .. (side == "right" and "LEFT" or "RIGHT"), what .. "from the fixed end, away from the buffs")
            t:eq(a.debuffs.at[1][1], (side == "right" and 1 or -1) * (160 + B.BESIDE), what .. "right beside them")
            t:eq(a.debuffs.cellW, 36, what .. "their own size")
            t:eq(a.debuffs.at[2][1], a.debuffs.at[1][1], what .. "one column, as the list is")
            t:eq(a.debuffs.at[2][2] - a.debuffs.at[1][2], (dir == "up" and 1 or -1) * (36 + B.UNDER + 2), what .. "growing the same way")
            local box = B.Box(a, o)
            t:ok(side == "right" and box.r == 160 + B.BESIDE + 36 and box.l == 0 or side == "left" and box.l == -(B.BESIDE + 36) and box.r == 160, what .. "the bar's box takes them in")
        end
    end
    -- After them, in their own size: they start where the buffs end, as many to a line as fit under them.
    local a = B.Arrange(2, 5, 0, { style = "icons", dir = "down", perRow = 8, size = 24, width = 160, across = "left", dstyle = "icons", dsize = 36 })
    t:eq(a.debuffs.at[1][2], -(24 + B.UNDER + B.APART), "after them: under the buffs")
    t:eq(a.debuffs.cols, math.floor((a.buffs.lineW + B.ICON_GAP) / (36 + B.ICON_GAP)), "as many to a line as the buffs are wide")
    -- The time fits the icon and its gap.
    for _, size in ipairs(B.DEBUFF_SIZES) do
        local f = CreateFrame("Frame", nil, UIParent)
        B.Parts(f)
        B.Shape(f, "icons", size, 160)
        t:ok(f.under:GetWidth() < size + B.ICON_GAP, size .. ": the time is never wider than the icon and its gap")
        t:ok(B.UnderLetters(size) < B.UNDER, size .. ": and its letters fit the line under it")
        f:Hide()
    end
end)

ns:Register("test", "your buffs: debuffs' size and look until you choose (26.53.247)", function(t)
    ns.db.screen = ns.db.screen or {}
    local was = ns.db.screen.buffStripLook
    local function look(l) ns.db.screen.buffStripLook = l end
    look({ size = 24, debuffs = "right" })
    t:ok(B.DebuffSize() == 36 and B.DebuffStyle() == "icons", "buffs 24, beside them: 36, icons only")
    t:eq(B.Side(), "right", "at the right")
    look({ size = 24, debuffs = "apart" })
    t:ok(B.DebuffSize() == 36 and B.DebuffStyle() == "list" and B.Side() == nil, "after them: bigger too, a list as your buffs")
    look({ size = 24, debuffs = "left", debuffSize = 20, debuffStyle = "list" })
    t:ok(B.DebuffSize() == 20 and B.DebuffStyle() == "list" and B.Side() == "left", "what you chose counts")
    look({ size = 24, debuffs = "with", debuffSize = 48 })
    t:ok(B.LayoutOpts().dsize == nil, "mixed in with your buffs they look as those do")
    ns.db.screen.buffStripLook = was
end)

ns:Register("test", "your buffs: debuffs go to the other side where the screen ends, and back, never in a fight (26.53.247)", function(t)
    local fight = false
    with(T, "Fight", function() return fight end, function()
        strip(t, { debuffs = "right", size = 24, width = 160 }, "up", function(on, f)
            on.buffs, on.debuffs = { { "Fort", 300, 3600 } }, { { "Rend", 9, 21 } }
            B.swung = nil
            B.Refresh()
            local wide, k = UIParent:GetWidth(), f:GetEffectiveScale() / UIParent:GetEffectiveScale()
            -- (The strip with its left edge at x: its box with all its room, as Ties.lua gives it.)
            local function at(x)
                local l, r = B.Room()
                return { l = x - l * k, r = x + f:GetWidth() * k + r * k, b = 100, t = 300 }
            end
            t:ok(not B.Swing(f, at(wide / 2)) and B.Side() == "right", "room: at the right, as you chose")
            local d = at(wide - 165 * k)
            fight = true
            t:ok(not B.Swing(f, d) and B.Side() == "right" and T.pending, "no room, in a fight: later")
            fight = false
            t:ok(B.Swing(f, d) and B.Side() == "left", "no room at the right: at the left")
            t:near(d.r, wide - 165 * k + f:GetWidth() * k, 0.5, "and the box it was asked about ends at your buffs")
            local p, x = on.At("Rend")
            t:ok(p == "BOTTOMRIGHT" and x < -160, "there it stands")
            t:ok(B.Swing(f, at(wide / 2)) and B.Side() == "right", "room again: back")
            t:eq(B.Opt("debuffs"), "right", "your choice was never touched")
        end)
    end)
end)

ns:Register("test", "buffs in a fight: the game fills the debuffs where Flow had them, in their size and look (26.53.247)", function(t)
    for _, side in ipairs({ "right", "left", "apart" }) do
        for _, dir in ipairs({ "up", "down" }) do
            local got
            with(BF, "Follow", function(_, lay) got = lay end, function()
                strip(t, { debuffs = side, size = 24, width = 160, across = "left" }, dir, function(on)
                    with(T, "Fight", function() return false end, function() with(BF, "Fight", function() return false end, function()
                        on.buffs, on.debuffs = { { "Fort", 300, 3600 }, { "Mark", 300, 1800 } }, { { "Rend", 9, 21 } }
                        B.Refresh()
                        local p, x, y = on.At("Rend")
                        local f = on.Face("Rend")
                        local what = side .. ", growing " .. dir .. ": "
                        t:ok(got ~= nil, what .. "told before the fight")
                        if got then
                            t:eq(got.point, p, what .. "from the same corner")
                            t:near(got.x, x, 0.5, what .. "as far across"); t:near(got.y, y, 0.5, what .. "as far along")
                            t:near(got.cellW, f:GetWidth(), 0.5, what .. "as wide")
                            t:ok(got.size == B.DebuffSize() and got.style == B.DebuffStyle(), what .. "in their size and look")
                        end
                    end) end)
                end)
            end)
        end
    end
end)

ns:Register("test", "your buffs: in Flow Edit Mode both parts show their room and name (26.53.247)", function(t)
    local o = { style = "list", dir = "up", perRow = 8, size = 24, width = 160, side = "right", dstyle = "icons", dsize = 36 }
    local z = B.Zones(B.Arrange(6, 4, 0, o), o)
    t:ok(z[1][1] == "Buffs" and z[2][1] == "Debuffs", "named")
    t:ok(z[1][2].l == 0 and z[1][2].r == 160, "the buffs' room")
    t:ok(z[2][2].l == 160 + B.BESIDE and z[2][2].r == 160 + B.BESIDE + 36 and z[2][2].hi > 4 * 36, "the debuffs' beside it")
    with(ns, "ButtonsEditing", function() return true end, function()
        strip(t, { debuffs = "right" }, "up", function(on, f)
            B.Refresh()
            t:ok(f.zones and f.zones[1]:IsShown() and f.zones[2].name:GetText() == "Debuffs", "nothing on you: both shown")
            t:ok(on.Face(B.HARM_HERE) ~= nil, "with a row that says what it is")
            B.SetOpt("debuffs", "off")
            t:ok(not f.zones[1]:IsShown() and not f.zones[2]:IsShown(), "no debuffs beside them: as before")
        end)
    end)
end)

ns:Register("test", "hud: the Buffs tab's sample shows a heal coming and going and two debuffs (26.53.247)", function(t)
    local P, R, back = ns.editPanes, ns.rowPages, ns.tests.HudWas()
    strip(t, { debuffs = "right", size = 24, width = 160 }, "up", function()
        local left = 9
        local ok, err = pcall(with, R, "Healing", function() return left end, function()
            P.Show("buffs")
            local page = P.pages.buffs
            local s = page.sample
            local function face(name) for _, f in ipairs(s.faces) do if f:IsShown() and f.row and f.row.name == name then return f end end end
            local function at(name) local _, _, _, x, y = face(name):GetPoint(1) return string.format("%.1f %.1f", x, y) end
            local function stands() local _, _, _, x, y = s:GetPoint(1) return string.format("%.1f %.1f", x, y) end
            t:ok(face("Rejuvenation") and face("Rend") and face("Slow"), "the heal and two debuffs")
            local fort, where = at("Power Word: Fortitude"), stands()
            left = nil
            s:GetScript("OnUpdate")(s, 2)
            t:ok(not face("Rejuvenation"), "it goes by itself")
            t:ok(at("Power Word: Fortitude") == fort and stands() == where, "and the rest stands still")
            left = 12
            s:GetScript("OnUpdate")(s, 2)
            t:ok(face("Rejuvenation") ~= nil, "and comes back")
            t:near(face("Rend"):GetWidth(), 36, 0.5, "debuffs in their own size")
        end)
        t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
    end)
    back()
end)
ns:Register("test", "click: the order and the debuffs on the Buffs tab: each choice is one click, each in its card (26.53.247)", function(t)
    strip(t, { debuffs = "right", size = 24, width = 160 }, "up", function()
        local seen = {}
        with(B, "Refresh", function() end, function()
            for _, row in ipairs(B.Dealt(ns.editPanes.PaneRows(B.MenuRows(), B.NAME))) do
                seen[row.card] = true
                if row.card == "order" or row.card == "debuffs" then
                    for i, o in ipairs(row.options) do
                        row.set(i)
                        for _, it in ipairs(row.items) do it.refresh(it) end      -- (as the menu and the tab read them again)
                        t:eq(row.get(), i, row.key .. ": " .. o[2])
                    end
                end
            end
        end)
        for _, c in ipairs(B.CARDS) do t:ok(seen[c.key], "a card: " .. c.title) end
    end)
end)
