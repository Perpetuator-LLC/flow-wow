-- Self-tests for the tab "Cast bar" of Flow HUD (Modules/Rotation/CastPage.lua, 26.53.292). Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local CP, FC, CB, P = ns.castPage, ns.castBar, ns.craftBar, ns.editPanes

ns:Register("test", "cast page: the sample: a spell, then three made one after another, and again (26.53.292)", function(t)
    local S, M = CP.SPELL, CP.MAKE
    local function at(x, kind, into, done, why)
        local k, i, d = CP.Story(x)
        t:ok(k == kind and d == done, why .. ": " .. tostring(k) .. " " .. tostring(d)); t:near(i, into, 0.001, why)
    end
    at(0, "spell", 0, nil, "it begins with the spell")
    at(S.long + CP.AFTER / 2, "spell", S.long, nil, "full for a moment after it")
    local b = S.long + CP.AFTER
    at(b + 0.5, "make", 0.5, 0, "the first")
    at(b + M.long + CP.BETWEEN / 2, "make", M.long, 1, "one done, between two")
    at(b + M.long + CP.BETWEEN + 1, "make", 1, 1, "the second")
    local last = b + M.total * M.long + (M.total - 1) * CP.BETWEEN
    at(last + CP.AFTER - 0.01, "make", M.long, M.total, "all of them, for a moment")
    at(last + CP.AFTER + 0.5, "spell", 0.5, nil, "and from the start")
end)

-- fn(page) with the tab open, Flow Cast Bar on and every choice as it comes; all as it was after.
local function open(t, fn)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local back = ns.tests.HudWas()
    local ok, err = pcall(with, FC, "Stock", function() end, function()
        FC.SetOn(true)
        P.Show("castbar")
        fn(P.pages.castbar)
    end)
    CP.now = nil
    back()
    if not ok then error(err, 0) end
end
local function show(page, at)
    CP.now = at
    local run = page.sample:GetScript("OnUpdate")
    run(page.sample, 1)
end

ns:Register("test", "click: Flow HUD's tab Cast bar: the sample runs by itself and goes by every choice (26.53.292)", function(t)
    open(t, function(page)
        local s, making = page.sample, CP.SPELL.long + CP.AFTER
        local f = s.cast
        local function press(key, value)
            local c = page.lines:Find(key, value)
            t:ok(c ~= nil, key .. ": there")
            if c then t:runs(key, c:GetScript("OnClick"), c, "LeftButton") end
        end
        local function step(at) show(page, at); show(page, at) end      -- (a turn that's full may put one off)
        step(1)
        t:eq(f.name:GetText(), CP.SPELL.name, "a spell")
        t:eq(f.secs:GetText(), "2.0s", "its seconds")
        t:ok(f.line:IsShown() and not f.mark:IsShown() and not f.whole:IsShown(), "its blue end, not reached yet")
        step(CP.SPELL.long - 0.05)
        t:ok(f.mark:IsShown(), "at its end: the spell that waits")
        step(making + 0.5)
        t:eq(f.name:GetText(), CP.MAKE.name .. " 0/3", "the batch, in the same bar")
        t:eq(f.secs:GetText(), "6s left", "the time for all three, with its word")
        t:ok(f.whole:IsShown() and not f.line:IsShown() and not f.mark:IsShown() and not s.craft:IsShown(), "its line, no blue end, no second bar")
        press("batch")
        step(making + 0.5)
        t:ok(f.name:GetText() == CP.MAKE.name and not f.whole:IsShown(), "unticked: the one being made alone")
        t:ok(s.craft:IsShown() and s.craft.name:GetText() == CP.MAKE.name .. " 0/3", "and the second bar under it")
        t:ok(s.craft.secs:GetText() == "6s left" and f.secs:GetText() == "1.5s", "that one with the time for all; the cast bar with the one cast's own")
        press("craft")
        t:ok(not CB.Ticked() and not s.craft:IsShown(), "that one unticked: gone")
        press("craft"); press("batch")
        press("secs")
        step(making + 0.5)
        t:ok(not f.secs:IsShown(), "no seconds")
        press("icon"); t:ok(not f.icon:IsShown(), "no icon")
        press("next"); step(1); t:ok(not f.line:IsShown(), "no blue end")
        local w = page.lines:Find("Width")
        local wide
        for i, v in ipairs(FC.WIDTHS) do if v == 300 then wide = i end end
        t:ok(w ~= nil, "Width"); press("Width", wide)
        t:near(f:GetWidth(), 300, 0.1, "300 wide"); t:eq(FC.Size(), 300, "and so is yours")
        press("shown")
        t:ok(not FC.Ticked() and f:GetAlpha() < 0.5, "off: the sample is faint")
        t:ok(s.craft:IsShown(), "and the batch has its own bar, under the game's")
        press("shown")
        t:ok(FC.Ticked() and f:GetAlpha() == 1, "on")
    end)
end)

ns:Register("test", "click: the ways to the tab Cast bar: both menus, a handle, /flow hud castbar, the search (26.53.292)", function(t)
    open(t, function()
        local function pick(rows, text) for _, it in ipairs(rows) do if it.text == text and it.func then t:runs(text, it.func, it) return end end t:ok(false, "no row " .. text) end
        P.Close()
        pick(FC.MenuRows(), "Open in Flow HUD")
        t:ok(P.Shown("castbar"), "from its menu")
        P.Close()
        ns.commands.hud("castbar")
        t:ok(P.Shown("castbar"), "/flow hud castbar")
        P.Close()
        ns.settings.OpenMenu("castbar")
        t:ok(P.Shown("castbar"), "from the search")
        local asked = {}
        with(P, "Open", function(key) asked[#asked + 1] = key return true end, function()
            pick(FC.MenuRows(), "Move in Flow Edit Mode")
            pick(CB.MenuRows(), "Move in Flow Edit Mode")
        end)
        t:eq(table.concat(asked, ","), "castbar,castbar", "moved from either menu: with this tab")
        t:eq(FC.Frame().handle.opts.pane, "castbar", "a click on its handle: this tab"); t:eq(CB.Bar().handle.opts.pane, "castbar", "the crafting bar's too")
        for _, row in ipairs(ns.framePage and ns.frameChoices.CASTS_YOU or {}) do if row[1] == "own" then t:ok(row[3]:find("tab Cast bar", 1, true) ~= nil, "your unit frame's page says where its choices are") end end
    end)
end)
