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

ns:Register("test", "click: Flow Settings opens in a fight (26.51.47), said in its record", function(t)
    local S = ns.settings
    local asked
    if not (Settings and Settings.OpenToCategory) then t:ok(true, "(this client opens its Options another way: not tested)") return end
    local wasLast, wasCog = S.lastOpen, ns.db.settings and ns.db.settings.cogLast
    local ok, err = pcall(function()
        with(S, "GameOpen", function(id) asked = id return true end, function()
            with(S, "ShowPage", function() return nil end, function()
                with(S, "ShowSub", function() return nil end, function()
                    local opened = S:Open(nil, true)
                    if asked == nil and not opened then t:ok(true, "(this client has no add-on options page)") return end
                    t:ok(opened == true, "in a fight it opens")
                    t:ok(asked ~= nil, "the game's Options were asked for")
                    t:eq(S.lastOpen and S.lastOpen.fight, true, "and the record says it was in a fight")
                    S:Open(nil, false)
                    t:eq(S.lastOpen and S.lastOpen.fight, nil, "out of one it says nothing of a fight")
                end)
            end)
        end)
    end)
    S.lastOpen = wasLast
    if ns.db.settings then ns.db.settings.cogLast = wasCog end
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
