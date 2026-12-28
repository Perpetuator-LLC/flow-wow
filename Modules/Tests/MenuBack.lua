-- Self-tests for Flow's tooltips (Core.lua ns.Tip, ns.TipLines, ns.FitTip) and the way back at
-- every level of a Flow menu (Modules/Menu.lua, 0.35.814). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); anything they touch is put back. The tooltips stood in for here are
-- tables of our own, never the game's.

local _, ns = ...

local function menuShown() return _G.FlowMenu and _G.FlowMenu:IsShown() end
local function closeMenu() if ns.menu then ns.menu:Close() end end

-- A tooltip of our own: what was added to it, and lines to read back.
local function fakeTip(width, lines)
    local tt = { added = {}, shown = 0, width = width, lines = lines or {} }
    function tt.AddLine(self, text, r, g, b, wrap) self.added[#self.added + 1] = { text = text, r = r, g = g, b = b, wrap = wrap } end
    function tt.AddDoubleLine(self, l, rt) self.added[#self.added + 1] = { text = l, right = rt } end
    function tt.ClearLines(self) self.added = {} end
    function tt.Show(self) self.shown = self.shown + 1 end
    function tt.GetWidth(self) return self.width end
    function tt.NumLines(self) return #self.lines end
    return tt
end
local function font(text, shown)
    return { GetText = function() return text end, IsShown = function() return shown ~= false end,
             GetTextColor = function() return 1, 0.82, 0.25 end }
end
local function fontsOf(tt)
    return function(side, i)
        local l = tt.lines[i]
        if side == "Left" then return font(l[1]) end
        if l[2] then return font(l[2]) end
        return font(nil, false)
    end
end

ns:Register("test", "tooltips: one helper, every line wrapped, on the side with room", function(t)
    -- The side: the one asked for when it fits, else the other, else the roomier.
    t:eq(ns.TipSide(100, 300, 2000, 340, "ANCHOR_RIGHT"), "ANCHOR_RIGHT", "room on the right: right")
    t:eq(ns.TipSide(1500, 1800, 2000, 340, "ANCHOR_RIGHT"), "ANCHOR_LEFT", "the screen ends on the right: left")
    t:eq(ns.TipSide(100, 300, 2000, 340, "ANCHOR_LEFT"), "ANCHOR_RIGHT", "no room on the left: right")
    t:eq(ns.TipSide(150, 1850, 2000, 340, "ANCHOR_RIGHT"), "ANCHOR_RIGHT", "room on neither: the roomier (right, 150)")
    t:eq(ns.TipSide(nil, nil, 2000, 340, "ANCHOR_LEFT"), "ANCHOR_LEFT", "no place known: as asked")
    -- Too wide.
    t:ok(ns.TIP_MAX_W >= 320 and ns.TIP_MAX_W <= 560 and ns.TIP_WIDTH >= 320 and ns.TIP_WIDTH <= 400, "a sensible width")
    t:eq(ns.TipTooWide(3800), true, "a line across the screen is too wide")
    t:eq(ns.TipTooWide(340), false, "a wrapped tooltip isn't")
    t:eq(ns.TipTooWide(nil), false, "no width known: left alone")
    -- ns.TipLines: a heading in gold, the rest white, every line wrapped.
    local tt = fakeTip(340)
    local long = string.rep("In Razorfen Kraul, use the Crate with Holes to summon a gopher. ", 8)
    ns.TipLines(tt, { "Blueleaf Tubers (level 26)", long }, "Click: your waypoint goes to who gives it.")
    t:eq(#tt.added, 3, "three lines")
    local allWrapped = true
    for _, l in ipairs(tt.added) do if l.wrap ~= true then allWrapped = false end end
    t:ok(allWrapped, "every line wrapped (the quest's description was one line across the screen)")
    t:ok(tt.added[1].g == 0.82 and tt.added[2].g == 1, "the heading in gold, the rest white")
    -- ns.FitTip: a tooltip still too wide (someone added an unwrapped line) gets its lines again, wrapped.
    local wide = fakeTip(3800, { { "Heading" }, { long }, { "Left", "Right" } })
    t:eq(ns.FitTip(wide, fontsOf(wide)), true, "too wide: wrapped again")
    t:eq(#wide.added, 3, "every line kept")
    t:eq(wide.added[2].wrap, true, "the long one wrapped")
    t:eq(wide.added[3].right, "Right", "a line in two halves stays in two halves")
    t:ok(wide.shown >= 1, "and shown again at its new size")
    local narrow = fakeTip(300, { { "short" } })
    t:eq(ns.FitTip(narrow, fontsOf(narrow)), false, "narrow enough: left alone")
    local item = fakeTip(3800, { { long } })
    item.GetItem = function() return "Linen Cloth", "item:2589" end
    t:eq(ns.FitTip(item, fontsOf(item)), false, "an item's tooltip is the game's: left alone")
end)

ns:Register("test", "tooltips: a Flow menu row's long tooltip stays narrow and on the screen", function(t)
    if not (ns.menu and ns.menu._Rows) then t:ok(true, "(no menu)") return end
    closeMenu()
    local long = string.rep("Bring 6 Blueleaf Tubers, the Snufflenose Command Stick and the Crate with Holes to Mebok Mizzyrix in Ratchet. ", 5)
    local entry = { text = "Blueleaf Tubers", tipLines = { "Blueleaf Tubers (level 26)", "You have it.", long } }
    local okO = pcall(ns.menu.Open, ns.menu, { { title = true, text = "A test menu" }, entry })
    t:ok(okO and menuShown(), "the menu opens")
    local rows = ns.menu._Rows()
    local row
    for _, r in ipairs(rows or {}) do if r:IsShown() and r.item == entry then row = r end end
    t:ok(row ~= nil, "its row is on screen")
    if row then
        local ok, err = pcall(row:GetScript("OnEnter"), row)
        t:ok(ok, "pointing at it runs" .. (ok and "" or (": " .. tostring(err))))
        t:ok(GameTooltip:IsShown(), "its tooltip shows")
        local w = GameTooltip:GetWidth() or 0
        t:ok(w > 0 and w <= ns.TIP_MAX_W + 1, "no wider than " .. ns.TIP_MAX_W .. " (it is " .. math.floor(w) .. ")")
        t:ok(GameTooltip:IsClampedToScreen(), "kept on the screen")
        local s = GameTooltip:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local l, r = GameTooltip:GetLeft(), GameTooltip:GetRight()
        t:ok(l and r and l * s >= -1 and r * s <= UIParent:GetWidth() + 1, "inside both edges of the screen")
        pcall(row:GetScript("OnLeave"), row)
    end
    GameTooltip:Hide()
    closeMenu()
end)

ns:Register("test", "menu back: names and rows for each level", function(t)
    local M = ns.menu
    local items = { { title = true, text = "Route" }, { sep = true }, { title = true, text = "Dungeons", backText = "All dungeons" } }
    t:eq(M.LevelName(items, "Dungeons"), "All dungeons", "a section that names itself for the way back")
    t:eq(M.LevelName(items, nil), "Route", "opened from the first section: the menu's title")
    t:eq(M.LevelName({}, nil), "Back", "no title: Back")
    t:eq(#M.BackRows({}, function() end), 0, "the first level: no way back")
    local went
    local rows = M.BackRows({ { name = "All dungeons" }, { name = "Lower level dungeons" } }, function(n) went = n end)
    t:ok(rows[1].back == 1 and rows[1].text:find("Lower level dungeons", 1, true), "first: one level up")
    t:ok(rows[2].back == 2 and rows[2].text:find("All dungeons", 1, true), "then the first level")
    t:ok(rows[#rows].rule == true, "a rule under them")
    rows[2].func()
    t:eq(went, 2, "the second goes two levels up")
end)

-- Rows on screen (the menu's and its pop-out's) for an entry.
local function rowFor(item)
    local rows, fly = ns.menu._Rows()
    for _, list in ipairs({ rows or {}, fly or {} }) do
        for _, r in ipairs(list) do if r:IsShown() and r.item == item then return r end end
    end
end
local function sectionRow(text)
    local rows = ns.menu._Rows()
    for _, r in ipairs(rows or {}) do
        if r:IsShown() and r.item and r.item.section and r.item.text == text then return r end
    end
end
local function click(r) return pcall(r:GetScript("OnClick"), r, "LeftButton") end

ns:Register("test", "click: < back at each level of a nested Flow menu", function(t)
    local M = ns.menu
    if not (M and M._Rows) then t:ok(true, "(no menu)") return end
    closeMenu()
    local grand = { { title = true, text = "Grandchild" }, { text = "leaf" } }
    local openGrand = { text = "Open the grandchild", opens = true, func = function() M:Open(grand) end }
    local child = { { title = true, text = "Child" }, { text = "x" }, { sep = true }, { title = true, text = "More" }, openGrand }
    local openChild = { text = "Open the child", opens = true, func = function() M:Open(child) end }
    local root = { { title = true, text = "Root" }, { text = "a" }, { sep = true },
                   { title = true, text = "Things", backText = "All things" }, openChild }
    M:Open(root)
    t:ok(M.items[1].back == nil, "the first level: no way back")
    -- Into the child, from the Things pop-out.
    local sr = sectionRow("Things")
    t:ok(sr ~= nil and click(sr), "the Things row pops out")
    local r = rowFor(openChild)
    t:ok(r ~= nil and click(r), "its row opens the child")
    t:ok(menuShown() and M.items[1].back == 1 and M.items[1].text:find("All things", 1, true) ~= nil,
        "the child starts with < All things: " .. tostring(M.items[1] and M.items[1].text))
    local more
    for _, s in ipairs(M.shown or {}) do if s.section and s.text == "More" then more = s end end
    t:ok(more and more.sub[1].back == 1, "and so does each of its pop-outs")
    -- Into the grandchild.
    sr = sectionRow("More")
    t:ok(sr ~= nil and click(sr), "the More row pops out")
    r = rowFor(openGrand)
    t:ok(r ~= nil and click(r), "its row opens the grandchild")
    t:ok(M.items[1].back == 1 and M.items[1].text:find("More", 1, true) ~= nil, "< More: one level up")
    t:ok(M.items[2].back == 2 and M.items[2].text:find("All things", 1, true) ~= nil, "<< All things: the first level")
    -- One level up.
    r = rowFor(M.items[1])
    t:ok(r ~= nil and click(r), "< More clicked")
    t:ok(menuShown() and M.raw == child and #M.stack == 1, "back in the child, one level below the first")
    t:ok(M.openSection and M.openSection.text == "More", "with the More pop-out open, as it was")
    -- Down again, then all the way up.
    r = rowFor(openGrand)
    t:ok(r ~= nil and click(r), "the grandchild again")
    r = rowFor(M.items[2])
    t:ok(r ~= nil and click(r), "<< All things clicked")
    t:ok(menuShown() and M.raw == root and #M.stack == 0 and M.items[1].back == nil, "back at the first level")
    t:ok(M.openSection and M.openSection.text == "Things", "with the Things pop-out open")
    -- A fresh menu forgets the way back.
    M:Open(grand)
    t:eq(#M.stack, 0, "a menu opened by itself starts again")
    closeMenu()
end)

ns:Register("test", "click: a menu row whose menu never came leaves no way back on the next right-click (26.53.22)", function(t)
    local M = ns.menu
    closeMenu()
    local nothing = { text = "Opens nothing", opens = true, func = function() end }
    local other = { { title = true, text = "Another menu" }, { text = "a" } }
    local function clickIt()
        M:Open({ { title = true, text = "Root" }, nothing })
        local r = rowFor(nothing)
        t:ok(r ~= nil and click(r), "the row is clicked")
        t:ok(M.pending ~= nil, "Flow waits for its menu")
    end
    clickIt()
    M:Open(other)
    t:eq(M.items[1].back, 1, "with no press between, it's that row's menu: a way back")
    closeMenu()
    clickIt()
    M.ForgetOpening()   -- (what a mouse press does)
    M:Open(other)
    t:ok(M.items[1].back == nil and M.items[1].text == "Another menu", "after a press somewhere else: its own title first")
    t:eq(#M.stack, 0, "at the first level")
    closeMenu()
end)

ns:Register("test", "click: < All dungeons from a deep level of the dungeon menus", function(t)
    local D, M = ns.dungeons, ns.menu
    if not (D and M and D.Available and D:Available() and D.Home) then t:ok(true, "(no Questie dungeons)") return end
    closeMenu()
    local okL, errL = pcall(D._lowMenu)
    t:ok(okL and menuShown(), "Lower level dungeons opens" .. (okL and "" or (": " .. tostring(errL))))
    t:ok(M.items[1].back == 1 and M.items[1].text:find("All dungeons", 1, true) ~= nil, "it starts with < All dungeons")
    local runs = D:LowRuns() or {}
    local run = runs[1] or D:Finished()[1]
    if not run then closeMenu(); t:ok(true, "(no lower level or finished dungeon to go into)") return end
    local rowItem
    for _, it in ipairs(M.items) do if it.run == run.key then rowItem = it end end
    t:ok(rowItem ~= nil and rowItem.opens, "its row opens a menu of its own")
    -- (The row's click opens it a moment later, by a timer: here it's opened at once.)
    if rowItem then M.Opening(rowItem) end
    local okR, errR = pcall(D._runMenu, run)
    t:ok(okR and menuShown(), "the dungeon's menu opens" .. (okR and "" or (": " .. tostring(errR))))
    t:ok(M.items[1].back == 1, "first: one level up (" .. tostring(M.items[1].text) .. ")")
    local home = M.items[2] and M.items[2].back == 2 and M.items[2]
    t:ok(home and home.text:find("All dungeons", 1, true) ~= nil, "then << All dungeons")
    for _, s in ipairs(M.shown or {}) do
        if s.section then t:ok(s.sub[1] and s.sub[1].back == 1, "the " .. tostring(s.text) .. " pop-out starts with them too") end
    end
    local foot = false
    for _, it in ipairs(M.items) do if type(it.text) == "string" and it.text:find("(the Flow menu)", 1, true) then foot = true end end
    t:ok(not foot, "no way back left at the foot of Quests")
    local r = home and rowFor(home)
    t:ok(r ~= nil and click(r), "<< All dungeons clicked")
    t:ok(menuShown() and #M.stack == 0, "the Flow menu, at the first level")
    t:ok(M.openSection and M.openSection.text == "Dungeons", "with the Dungeons pop-out open")
    closeMenu()
end)
