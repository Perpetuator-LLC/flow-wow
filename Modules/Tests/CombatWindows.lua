-- Self-tests for Flow's windows in a fight (26.51.47, Modules/AfterCombat.lua): every Flow window opens and
-- works in a fight; only what the game itself locks then (a secure button, a key binding, a game setting)
-- waits in one shared "after this fight" queue. The fight is passed in, or Flow's own AC.Locked is stood in
-- for: never the game's InCombatLockdown (a stand-in for a game function taints it for the session).
-- Same harness as Modules/Tests.lua; anything a test touches is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "after combat: one queue: in a fight it waits (last ask wins, first-asked order), out of one at once", function(t)
    local AC = ns.afterCombat
    local ran = {}
    t:eq(ns.AfterCombat("test:now", function() ran[#ran + 1] = "now" end, false), false, "out of a fight: run at once")
    t:eq(ran[1], "now", "it ran")
    t:ok(not AC.Waiting("test:now"), "nothing waits")
    t:eq(ns.AfterCombat("test:a", function() ran[#ran + 1] = "a1" end, true), true, "in a fight: queued")
    t:eq(ns.AfterCombat("test:b", function() ran[#ran + 1] = "b" end, true), true, "a second one")
    ns.AfterCombat("test:a", function() ran[#ran + 1] = "a2" end, true)
    t:eq(#ran, 1, "nothing ran in the fight")
    t:ok(AC.Waiting("test:a") and AC.Waiting("test:b"), "both wait")
    t:ok(AC.Line():find("test:a", 1, true) ~= nil, "the diagnostics line names them")
    AC.RunOne("test:a")
    AC.RunOne("test:b")
    t:eq(table.concat(ran, ","), "now,a2,b", "the fight over: the last ask for a key ran, once, in order")
    t:ok(not AC.Waiting("test:a") and not AC.Waiting("test:b"), "and left the queue")
    -- Held: the caller stops in a fight (its own function runs again after), goes on out of one.
    local calls = 0
    local function change() calls = calls + 1; return "done" end
    t:eq(AC.Held("test:held", change, false), false, "out of a fight Held lets the caller go on")
    t:ok(not AC.Waiting("test:held"), "and keeps nothing")
    t:eq(AC.Held("test:held", change, true), true, "in a fight it holds the change")
    t:eq(calls, 0, "without running it")
    t:ok(AC.Drop("test:held") and not AC.Waiting("test:held"), "a change taken back is dropped")
    t:eq(calls, 0, "and never runs")
    -- An error in one job never stops the queue.
    ns.AfterCombat("test:bad", function() error("test error") end, true)
    t:ok(AC.RunOne("test:bad"), "a job that errors still counts as run")
end)

ns:Register("test", "after combat: Flow's plain frames move in a fight, a secure one only after it", function(t)
    local f = CreateFrame("Frame", nil, UIParent)
    t:ok(ns.MovableNow(f, false) and ns.MovableNow(f, true), "a plain frame moves, in a fight too")
    t:ok(ns.MovableNow(nil, true), "nothing to ask about: nothing holds it")
    local btn = _G.FlowCastButton
    if btn and btn.IsProtected and btn:IsProtected() then
        t:ok(not ns.MovableNow(btn, true), "the Flow button (secure) doesn't move in a fight")
        t:ok(ns.MovableNow(btn, false), "and does out of one")
    else
        t:ok(true, "(the Flow button isn't built: secure frame not checked)")
    end
    t:ok(not ns.HandleLocked(false, true, false), "out of a fight no handle is held back")
    t:ok(ns.HandleLocked(true, true, true), "in a fight a secure frame's handle is, even in Flow Edit Mode")
    t:ok(not ns.HandleLocked(true, false, true), "in Flow Edit Mode a plain frame's handle works in a fight")
    t:ok(ns.HandleLocked(true, false, false), "out of edit mode no handle comes up in a fight (Ctrl casts then)")
end)

ns:Register("test", "click: the Flow menu's Windows: Flow Settings, Flow Buttons and Flow Unit Frames aren't greyed in a fight", function(t)
    local MW = ns.menuWindows
    for _, key in ipairs({ "settings", "buttons", "unitframes" }) do
        local d = ns:Get("menuWindow", key)
        if d then
            local ok, rows = pcall(MW.Row, key, d, true)
            t:ok(ok and rows and rows[1] and not rows[1].disabled, key .. ": its row can be clicked in a fight")
            t:ok(not d.noCombat, key .. ": not marked to wait for the fight's end")
        end
    end
    local items = ns.menu.ButtonItems()
    t:ok(items[1] and not items[1].disabled, "the Flow menu's Flow Edit Mode row can be clicked in a fight")
end)

-- (26.52.78) taint.log, 27 Dec: "An action was blocked in combat because of taint from Flow - OpenSettingsPanel()",
-- from a window's cog menu. In a fight every way in opens the page in Flow's own window; the game's Options are
-- asked for only out of one. S.GameOpen is Flow's own: the game's function is never stood in for.
ns:Register("test", "taint: in a fight Flow Settings opens in Flow's own window and never asks for the game's Options", function(t)
    local S = ns.settings
    local asked = 0
    ns.db.settings = ns.db.settings or {}
    local wasLast, wasCog = S.lastOpen, ns.db.settings.cogLast
    local had = S.OwnWindow() and S.OwnWindow():IsShown()
    local ok, err = pcall(function()
        with(S, "GameOpen", function() asked = asked + 1 return true end, function()
            t:ok(S:Open(nil, true) == true, "in a fight it opens")
            local win = S.OwnWindow()
            t:ok(win ~= nil and win:IsShown(), "in a window of Flow's own")
            t:eq(S.lastOpen and S.lastOpen.fight, true, "and the record says it was in a fight")
            local page = S.ShowPage(S.Filing())
            t:ok(S.InOwn() and page ~= nil and page ~= _G.FlowSettings, "with a page of its own: the one in the game's Options is left alone")
            t:ok(page and #page.checks > 0 and page.search ~= nil and page.keyValue ~= nil, "the whole page: the keys, the search and the ticks")
            for _, at in ipairs({ "suggest", S.COG_PAGE, "general" }) do
                t:ok(S:Open(at, true) == true and S.SectionTop(S.ShowPage(at == "general" and "subject" or S.Filing()), at) ~= nil, "at " .. at .. ": that part is on it")
            end
            t:ok(S:OpenFor("buttons", true) == true, "a window's cog, in a fight: its own part")
            local rec = ns.db.settings.cogLast or {}
            t:ok(rec.fight == true and rec.how == "Flow's own window" and rec.top ~= nil, "said in the cog's record: " .. tostring(rec.how))
            t:eq(asked, 0, "the game's Options were never asked for")
            -- The fight over: the game's Options again, and one Flow Settings at a time.
            if Settings and Settings.OpenToCategory and S._Build() then
                S:Open(nil, false)
                t:eq(asked, 1, "out of a fight: the game's Options")
                t:eq(S.lastOpen and S.lastOpen.fight, nil, "and nothing said of a fight")
                t:ok(not win:IsShown() and not S.InOwn(), "Flow's own window closes then")
            end
        end)
    end)
    S.lastOpen, ns.db.settings.cogLast = wasLast, wasCog
    if not had then S.CloseOwn() end
    t:ok(not S.InOwn() or had, "closed: the page in the game's Options is the one in use again")
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "taint: the diagnostics say whose the borders are that Flow wrote on (taint.log's Backdrop lines)", function(t)
    local D = ns.diag
    t:eq(D.BackdropText({ name = "FlowBatch", from = "Flow/Modules/Crafting/Batch.lua:206", at = "table: 00ff" }),
        "  FlowBatch: made by Flow/Modules/Crafting/Batch.lua:206 <00ff>", "a frame, where it was made, and its address as taint.log writes it")
    t:eq(D.BackdropText({}), "  no name: made by unknown <?>", "nothing known: said")
    local ok, lines = pcall(D.BackdropLines)
    t:ok(ok and type(lines) == "table" and #lines >= 1, "they can be listed: " .. tostring(ok and lines[1] or lines))
end)

ns:Register("test", "click: a tick in Flow's own settings window does what it does in the game's Options", function(t)
    local S, AC, M = ns.settings, ns.afterCombat, ns.menu
    ns.db.settings = ns.db.settings or {}
    local was, wasLast = ns.db.settings.menusInFight, S.lastOpen
    local had = S.OwnWindow() and S.OwnWindow():IsShown()
    local key
    local ok, err = pcall(function()
        S:Open(nil, true)
        local page, box = S.ShowPage(S.Filing()), nil
        for _, c in ipairs(page.checks) do
            if (c.label:GetText() or ""):find("Flow's menus open in a fight", 1, true) == 1 then box = c end
        end
        t:ok(box ~= nil, "the tick is there")
        if not box then return end
        local on = M.InFightOn()
        with(AC, "Locked", function() return true end, function()
            box:SetChecked(not on)
            box:GetScript("OnClick")(box)
        end)
        key = AC.lastKey
        t:eq(M.InFightOn(), not on, "clicked: set at once")
        t:eq(page.status:GetText(), AC.NOTE, "this window's page says what waits for the fight's end")
        S.OwnWindow().close:GetScript("OnClick")(S.OwnWindow().close)
        t:ok(not S.OwnWindow():IsShown() and not S.InOwn(), "its X closes it")
        local main = S._Build()
        if main then
            S.Refresh()
            for _, c in ipairs(main.checks) do
                if (c.label:GetText() or ""):find("Flow's menus open in a fight", 1, true) == 1 then
                    t:eq(c:GetChecked() and true or false, not on, "the page in the game's Options shows the same")
                end
            end
        end
    end)
    ns.db.settings.menusInFight, S.lastOpen = was, wasLast
    if key then AC.Drop(key) end
    if not had then S.CloseOwn() end
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "click: a Flow Settings tick clicked in a fight is set at once, and again as it ends", function(t)
    local S, AC, M = ns.settings, ns.afterCombat, ns.menu
    local page = S._Build and S._Build("use")
    local box
    for _, c in ipairs(S:Checks()) do
        local text = c.label and c.label:GetText() or ""
        if text:find("Flow's menus open in a fight", 1, true) == 1 then box = c end
    end
    if not (page and box) then t:ok(true, "(the tick isn't on the page now: not tested)") return end
    ns.db.settings = ns.db.settings or {}
    local was = ns.db.settings.menusInFight
    local key, clicked
    local ok, err = pcall(function()
        with(AC, "Locked", function() return true end, function()
            local on = M.InFightOn()
            clicked = not on
            box:SetChecked(not on)
            box:GetScript("OnClick")(box)
            t:eq(M.InFightOn(), not on, "in a fight the tick is set at once")
            key = AC.lastKey
            t:ok(key and key:find("setting:", 1, true) == 1 and AC.Waiting(key), "and set again as the fight ends")
            t:eq(page.status:GetText(), AC.NOTE, "the page says so in one line")
        end)
        if key then AC.RunOne(key) end   -- (PLAYER_REGEN_ENABLED: the same choice again)
        t:eq(M.InFightOn(), clicked, "the fight over: still as you clicked it")
    end)
    ns.db.settings.menusInFight = was
    if key then AC.Drop(key) end
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "after combat: a button's key asked for in a fight is bound as the fight ends", function(t)
    local J, X, AC = ns.buttons, ns.extraButtons, ns.afterCombat
    if not (J and J.Extra and X and X.ApplyKeys) then t:ok(true, "(buttons 3 and 4 aren't here)") return end
    local e = J.Extra(3)
    local old = e.key
    local applied = 0
    local ok, err = pcall(function()
        with(X, "ApplyKeys", function() applied = applied + 1 end, function()
            with(AC, "Locked", function() return true end, function()
                t:ok(J.SetKey(3, 1, "F13"), "asked for in a fight: taken")
                t:eq(J.Extra(3).key, old, "not bound in the fight (the game locks bindings then)")
                t:eq(applied, 0, "nothing applied")
                t:ok(AC.Waiting("buttons:key:3:1"), "it waits for the fight's end")
            end)
            t:ok(AC.RunOne("buttons:key:3:1"), "the fight over: it runs")
            t:eq(J.Extra(3).key, "F13", "and the key is the button's")
            t:eq(applied, 1, "applied once")
        end)
    end)
    AC.Drop("buttons:key:3:1")
    J.Extra(3).key = old
    pcall(X.ApplyKeys)
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "taint: opening Flow Buttons and Flow Edit Mode in a fight leaves the game's panel calls secure", function(t)
    if InCombatLockdown() then return end
    local BE, E, AC = ns.buttonEdit, ns.editMode, ns.afterCombat
    if BE.active or E.active then t:ok(true, "(edit mode is open: not tested now)") return end
    local ok, err = pcall(function()
        with(BE, "ShowButtons", function() return true end, function()
            BE.Enter(true)
            BE.Leave()
        end)
    end)
    AC.Drop("buttonEdit:show")
    t:ok(ok, "no error: " .. tostring(err))
    for _, name in ipairs({ "ShowUIPanel", "HideUIPanel", "InCombatLockdown" }) do
        t:ok(issecurevariable(name), name .. " is still the game's own")
    end
end)
