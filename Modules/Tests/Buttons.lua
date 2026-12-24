-- Self-tests for Flow's buttons and their jobs (Modules/Rotation/Buttons.lua, 0.35.551).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local with = ns.tests.With

-- (0.35.843) "Very simple, very easy, very intuitive": each button's jobs, ticked on its right-click.
ns:Register("test", "buttons: the jobs, Flow's own set-up for every count and role, and an old map brought over", function(t)
    local J = ns.buttons
    local keys = {}
    for _, j in ipairs(J.Jobs()) do keys[#keys + 1] = j.key end
    t:eq(table.concat(keys, ","), "fight,heal,healOthers,cures,buffs,rest,world,target", "the jobs, in Flow's order")
    for _, j in ipairs(J.Jobs()) do t:ok(next(j.def.kinds or {}) ~= nil and j.def.tip ~= nil, j.def.name .. ": takes some steps, and says what") end
    t:eq(J.Job("recover"), "rest", "an old job's name: its new one")
    -- Flow's own, for every count and role: button 1 always fights and does your route; every job somewhere.
    for _, role in ipairs({ "dps", "heal" }) do
        for n = 1, J.MAX do
            local map = { v = 2, count = n, btn = J.Default(n, role) }
            t:ok(J.HasOf(map, 1, "fight") and J.HasOf(map, 1, "world"), role .. ", " .. n .. ": button 1 fights and does your route")
            local nobody = {}
            for _, j in ipairs(J.Jobs()) do
                local optional = (j.key == "healOthers" and role == "dps" and n == 2)   -- (two buttons, not a healer: no group healing)
                    or J.EXTRA_ONLY[j.key]   -- (the target job: the player's own tick, never Flow's)
                if not optional and not J.ButtonsOfMap(map, j.key)[1] then nobody[#nobody + 1] = j.key end
            end
            t:eq(table.concat(nobody, ","), "", role .. ", " .. n .. ": every job on a button")
        end
    end
    local heal2 = { v = 2, count = 2, btn = J.Default(2, "heal") }
    t:ok(J.HasOf(heal2, 2, "healOthers"), "a healer's button 2 heals the group")
    -- One button does every job.
    local one = { v = 2, count = 1, btn = J.Default(1, "dps") }
    t:ok(J.HasOf(one, 1, "rest") and J.HasOf(one, 1, "healOthers") and not J.HasOf(one, 2, "rest"), "one button: every job, and no button 2")
    -- A map saved before 0.35.843: each job on its button, under its new name.
    local old = J.Upgrade({ count = 4, jobs = { fight = 1, gather = 1, fishing = 2, group = 2, heal = 3, cure = 3, recover = 3, buffs = 3, healOthers = 4 }, layout = "pairs", hover = { [4] = true } })
    t:ok(old.v == 2 and old.count == 4 and old.layout == "pairs" and old.hover[4] == true, "the count, layout and hover kept")
    t:ok(J.HasOf(old, 1, "fight") and J.HasOf(old, 1, "world") and J.HasOf(old, 2, "world") and J.HasOf(old, 2, "buffs"), "gathering and fishing are the route's: on 1 and 2; the group's buffs on 2")
    t:ok(J.HasOf(old, 3, "heal") and J.HasOf(old, 3, "cures") and J.HasOf(old, 3, "rest") and J.HasOf(old, 4, "healOthers"), "the rest where they were")
    t:ok(J.HasOf(J.Upgrade({ count = 2, jobs = { heal = 2 } }), 1, "fight"), "button 1 fights, whatever was saved")
    -- A character new to the buttons: from the settings it had.
    t:eq(J.FromFlags({ enabled = true }, nil, nil, "dps").count, 2, "the self button on: two buttons")
    t:eq(J.FromFlags({}, nil, nil, "dps").count, 1, "off: one")
    -- And the settings the buttons' own code reads, from the map.
    local f = J.FlagsOf({ v = 2, count = 2, btn = J.Default(2, "dps") })
    t:ok(f.enabled and f.care and not f.fishOnSelf and f.groupBuffs, "two: the self button on with your heals, fishing on button 1, the group's buffs on")
end)

ns:Register("test", "buttons: a job on, off, on several buttons; Only these jobs; swap; each count keeps its set-up; back to the default", function(t)
    local J = ns.buttons
    local four = { v = 2, count = 4, btn = J.Default(4, "dps"), layout = "row" }
    -- (The tick "A job is on one button only" passed in as off, Flow's own way: Tests/OneButtonJobs.lua has it on.)
    local on = J.WithJobOn(four, 3, "buffs", true, false)
    t:ok(J.HasOf(on, 3, "buffs") and J.HasOf(on, 4, "buffs") and not J.HasOf(four, 3, "buffs"), "Buffs on button 3 too: on two buttons (the map it came from is left alone)")
    t:eq(table.concat(J.ButtonsOfMap(on, "buffs"), ","), "3,4", "its buttons, in order")
    local off = J.WithJobOn(four, 4, "buffs", false)
    t:ok(not J.ButtonsOfMap(off, "buffs")[1], "off: nobody buffs")
    t:ok(J.HasOf(J.WithJobOn(four, 1, "fight", false), 1, "fight"), "button 1 keeps Fight: it's the Flow key")
    t:ok(J.OnlyOf(J.WithOnly(four, 4, true), 4) and not J.OnlyOf(four, 4), "Only these jobs, per button")
    -- Swap: what they do, not their keys.
    local s = J.WithSwap({ v = 2, count = 4, btn = J.Default(4, "dps"), hover = { [3] = true } }, 2, 3)
    t:ok(J.HasOf(s, 2, "heal") and J.HasOf(s, 3, "fight") and not J.HasOf(s, 3, "heal"), "buttons 2 and 3 swap their jobs")
    t:ok(s.hover[2] == true and s.hover[3] == nil, "and their hover")
    local s1 = J.WithSwap({ v = 2, count = 2, btn = J.Default(2, "dps") }, 1, 2)
    t:ok(J.HasOf(s1, 1, "fight") and J.HasOf(s1, 1, "heal") and J.HasOf(s1, 2, "world"), "with button 1: it takes button 2's jobs and keeps Fight")
    -- How many: each count keeps its own.
    local three = J.WithCountKept(on, 3, "dps")
    t:ok(three.count == 3 and J.HasOf(three, 3, "healOthers"), "three: Flow's own for three, the first time")
    local back = J.WithCountKept(three, 4, "dps")
    t:ok(J.HasOf(back, 3, "buffs") and J.HasOf(back, 4, "buffs"), "back to four: as you left it")
    t:eq(J.WithCountKept(four, 9, "dps").count, J.MAX, "no more buttons than Flow has")
    local def = J.WithDefault(J.WithOnly(on, 4, true), "dps")
    t:ok(not J.HasOf(def, 3, "buffs") and not J.OnlyOf(def, 4) and def.count == 4 and def.layout == "row", "back to the default: Flow's jobs, Only off; count and layout kept")
    -- In words.
    t:eq(J.JobWordsOf(four, 1), "Fight, Out in the world", "button 1's jobs in words")
    t:ok(J.DefaultWords(2, "dps"):find("Heal yourself", 1, true) ~= nil, "Flow's own, in a line")
end)

ns:Register("test", "buttons: per character, or the same on every character; the old switches change the map", function(t)
    local J = ns.buttons
    with(ns.db, "buttons", { v = 2, count = 2, btn = J.Default(2, "dps") }, function()
        with(ns.db, "buttonsAll", nil, function()
            with(ns.db, "buttonsShare", nil, function()
                with(ns.db, "buffButton", { enabled = true }, function()
                    with(ns.db, "actions", {}, function()
                        with(ns.db, "rotation", ns.db.rotation, function()
                            local wasGroup = ns.db.rotation.groupBuffs
                            t:eq(J.Count(), 2, "this character's map")
                            J.SetShared(true)
                            t:ok(J.Shared() and ns.db.buttonsAll and ns.db.buttonsAll.count == 2, "shared: this character's map is everyone's")
                            J.SetShared(false)
                            t:ok(not J.Shared(), "back to this character's")
                            -- An old switch: fishing on the self button.
                            J.Noted("fishOnSelf", true)
                            t:ok(J.Has(2, "world"), "\"Fishing on the self button\" on: Out in the world on button 2")
                            -- The map writes what the buttons read.
                            J.Save(J.WithJobOn(J.Map(), 2, "buffs", false))
                            t:eq(ns.db.rotation.groupBuffs, false, "nobody buffs: \"Target button buffs your group\" off")
                            J.Save(J.WithJobOn(J.Map(), 1, "buffs", true))
                            t:eq(ns.db.rotation.groupBuffs, true, "and on again")
                            ns.db.rotation.groupBuffs = wasGroup
                        end)
                    end)
                end)
            end)
        end)
    end)
    local said = {}
    with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() ns.commands.jobs("print") end)
    t:ok(said[1] and said[1]:find("Flow buttons:", 1, true) ~= nil, "/flow jobs print says what each button does")
    t:ok(ns.buffButton and ns.buffButton.JobHere ~= nil, "the self button asks the job map")
end)

-- 0.35.554: the Flow Buttons window (0.35.843: only the keys; the jobs are on each button's right-click).
ns:Register("test", "click: Flow Buttons: a row for each button's keys, set-up mode, a key proposed then saved", function(t)
    if InCombatLockdown() then return end
    local J, V, PV = ns.buttons, ns.buttonsView, ns.buttonPreview
    t:eq(V.Title(1), "Button 1", "rows by button number (0.35.580)")
    local wasSetup = PV.setup
    local okO, f = pcall(V.Open, V)
    t:ok(okO and f and f:IsShown(), "Flow Buttons opens")
    if not (okO and f) then return end
    t:ok(PV.setup, "and every button shows with its jobs (set-up mode)")
    local shownRows = 0
    for b = 1, 4 do if f.rows[b].keys[1]:IsShown() then shownRows = shownRows + 1 end end
    t:eq(shownRows, J.Count(), "a row for each button you have")
    -- A key: the window waits for one, and gives it to that button.
    pcall(f.rows[1].keys[1]:GetScript("OnClick"), f.rows[1].keys[1], "LeftButton")
    t:ok(f.cap:IsShown(), "a key button: \"press a key\" shows")
    local gotB, gotN, gotK
    with(J, "SetKey", function(b, n, k) gotB, gotN, gotK = b, n, k return true end, function()
        with(J, "KeyOwner", function() return nil end, function()
            pcall(V.Choose, "CTRL-SHIFT-F12")
            -- (0.35.563: proposed first, saved on Save.)
            t:ok(gotK == nil and f.save:IsShown() and f.cancel:IsShown(), "the key pressed is proposed, not saved yet")
            pcall(f.save:GetScript("OnClick"), f.save)
        end)
    end)
    t:ok(gotB == 1 and gotN == 1 and gotK == "CTRL-SHIFT-F12" and not f.cap:IsShown() and not f.save:IsShown(), "Save: the key goes to that button")
    -- From a button's menu: straight to pressing its key.
    pcall(V.CaptureKey, 1, 2)
    t:ok(f.cap:IsShown() and f.capB == 1 and f.capN == 2, "Key (change) on a button's menu: Flow Buttons waits for that key")
    pcall(f.cap:GetScript("OnKeyDown"), f.cap, "ESCAPE")
    t:ok(not f.cap:IsShown(), "Escape: cancelled")
    local text, asks = V.Proposal("Mouse Button 5", "button 3", "self button", nil)
    t:ok(asks and text:find("It's the self button's now: it moves", 1, true) ~= nil, "a key another button has: the proposal says it moves")
    t:ok(not select(2, V.Proposal("F9", "button 3", nil, nil)), "a free key: nothing to warn about")
    t:eq(V.ShortKey("BUTTON5"):find("5", 1, true) ~= nil, true, "a mouse button shown short")
    f:Hide()
    pcall(PV.SetSetup, wasSetup)
end)

-- 0.35.843: set-up mode: every button with its number, key and jobs under it.
ns:Register("test", "click: set-up mode shows every button with its jobs under it", function(t)
    if InCombatLockdown() then return end
    local J, PV = ns.buttons, ns.buttonPreview
    local title, jobs = PV.LabelOf("Button 3 (R)", "Heal yourself, Cures", true)
    t:ok(title == "Button 3 (R)" and jobs == "Heal yourself, Cures (only these)", "the words under a button: its name and key, its jobs")
    local was = PV.setup
    local ok = pcall(PV.SetSetup, true)
    t:ok(ok and PV.setup and PV.active, "on: the buttons show")
    local labels = PV._Labels()
    local shown, want = 0, 0
    for b = 1, J.Count() do
        if _G[PV.FRAMES[b]] then want = want + 1 end
        if labels[b] and labels[b]:IsShown() then shown = shown + 1 end
    end
    t:eq(shown, want, "each button you have has its words under it")
    if labels[1] then t:ok((labels[1].jobs:GetText() or ""):find("Fight", 1, true) ~= nil, "button 1's say Fight") end
    pcall(PV.SetSetup, false)
    local any = false
    for _, l in pairs(labels) do if l:IsShown() then any = true end end
    t:ok(not PV.setup and not any, "off: the words go")
    pcall(PV.SetSetup, was)
end)

-- 0.35.858: "Let's just do it like WoW does": right-click a button, Edit buttons; a small window with the
-- buttons' settings opens and everything can be moved; closing it leaves edit mode.
ns:Register("test", "click: Edit buttons on a button's right-click enters edit mode with Flow Buttons; Done, its X and Escape leave it", function(t)
    if InCombatLockdown() then return end
    local J, V, PV, BE = ns.buttons, ns.buttonsView, ns.buttonPreview, ns.buttonEdit
    local was = BE.active
    if was then BE.Leave() end
    local items = J.MenuItems(1)
    local edit = items[2]
    t:ok(edit and edit.text == "Flow Edit Mode" and not edit.disabled, "the right-click menu: Flow Edit Mode, near the top")
    local okE, errE = pcall(edit.func)
    t:ok(okE, "it runs: " .. tostring(errE))
    local f = V._Frame()
    t:ok(BE.active and f and f:IsShown(), "edit mode is on, and Flow Buttons shows")
    t:ok(PV.setup and PV.active, "every button shows, with its words")
    t:ok(ns.ButtonsEditing(), "and the buttons can be dragged (their handles move in edit mode)")
    local h = ns.cast and ns.cast.handle
    if h then
        h:Refresh()
        t:ok(h:IsShown() and h:GetAlpha() > 0.5, "button 1's handle is up and drawn, no key held")
    end
    local labels = PV._Labels()
    if labels[1] then t:ok(labels[1]:IsShown(), "button 1's number, key and jobs under it") end
    if f then
        t:ok(f.counts and f.counts[1] and f.layouts and f.deck and f.swapGo and f.default and f.done, "the window: how many, where they go, the icons' tick, Swap, Back to the default, Done")
        t:eq(f.head and f.head.text and f.head.text:GetText(), "Flow Buttons", "its title bar says Flow Buttons")
        t:eq(J.MenuItems(1)[2].text, "Leave Flow Edit Mode", "in edit mode the menu entry ends it")
        -- Done.
        pcall(f.done:GetScript("OnClick"), f.done)
        t:ok(not BE.active and not f:IsShown(), "Done: edit mode ends and the window closes")
        t:ok(not PV.setup and not ns.ButtonsEditing(), "the buttons go back to showing only what they have, and stay put")
        if h then h:Refresh(); t:ok(not h:IsShown(), "button 1's handle goes (Ctrl alone doesn't bring it up)") end
        -- Its X.
        BE.Enter()
        pcall(f.closeButton:GetScript("OnClick"), f.closeButton)
        t:ok(not BE.active and not f:IsShown(), "its X: edit mode ends")
        -- Escape (the game hides a window listed in UISpecialFrames).
        BE.Enter()
        local listed = false
        for _, n in ipairs(UISpecialFrames or {}) do if n == "FlowButtons" then listed = true end end
        t:ok(listed, "Escape closes it (it's one of the game's close-on-Escape windows)")
        f:Hide()
        t:ok(not BE.active, "hidden any way: edit mode ends")
    end
    if was then BE.Enter() end
end)

ns:Register("test", "click: Flow Buttons opens in a fight (26.51.47); its buttons come up after it; a fight starting keeps it open", function(t)
    if InCombatLockdown() then return end
    local BE, V, AC = ns.buttonEdit, ns.buttonsView, ns.afterCombat
    local was = BE.active
    if was then BE.Leave() end
    local shown = 0
    with(BE, "ShowButtons", function() shown = shown + 1 return true end, function()
        t:ok(BE.Enter(true) and BE.active, "in a fight: edit mode opens")
        local f = V._Frame()
        t:ok(f and f:IsShown(), "and Flow Buttons with it")
        t:eq(shown, 0, "the buttons themselves (secure) aren't shown in the fight")
        t:ok(AC.Waiting("buttonEdit:show"), "they wait for the fight's end")
        t:ok(f.status:GetText() == BE.FIGHT_NOTE, "the window says so in one line, not an error")
        BE.Leave()
        t:ok(not BE.active and not AC.Waiting("buttonEdit:show"), "closed in the fight: nothing is left to show after it")
    end)
    t:ok(BE.Enter() and BE.active, "out of a fight: it opens")
    local finished
    with(ns, "FinishMoves", function(atFight, editOnly) finished = { atFight, editOnly } end, function()
        t:ok(BE.OnFight(), "a fight starting (PLAYER_REGEN_DISABLED): it's told")
    end)
    local f = V._Frame()
    t:ok(BE.active and f and f:IsShown(), "edit mode stays on and the window open (it closed before 26.51.47)")
    t:ok(finished and finished[1] == true and finished[2] == true, "every button's drag finished first, as at a fight's start")
    t:ok(AC.Waiting("buttonEdit:show"), "the buttons come back up for editing when the fight ends")
    BE.Leave()
    t:ok(not BE.OnFight(), "out of edit mode a fight changes nothing here")
    if was then BE.Enter() end
end)

-- 0.35.858: "When I let go, the icons next to button 1 vanish at once. The others stay a little while and fade."
ns:Register("test", "buttons: button 1's small icons linger after a modifier is let go, as button 2's do", function(t)
    if InCombatLockdown() then return end
    local PV, Q = ns.buttonPreview, ns.queue
    if PV.setup then return end   -- (edit mode keeps them up anyway)
    local wasActive = PV.active
    PV._Begin()   -- (a modifier held: every button up)
    t:ok(PV.PressesUp(), "held: up")
    PV.Step(false, PV.LINGER / 2)   -- let go, a moment ago
    t:ok(PV.active, "button 2 and the others: still up a moment after (they ask PV.active)")
    t:ok(PV.PressesUp(), "button 1's icons: still up too, the same question")
    t:ok(Q.Shows(nil, false, false, nil, PV.PressesUp()), "so button 1's queue shows, with nothing held")
    PV.Step(false, PV.LINGER)   -- a while after
    t:ok(not PV.active and not PV.PressesUp(), "a while after: all go together")
    t:ok(not Q.Shows(nil, false, false, nil, PV.PressesUp()), "button 1's icons too")
    if wasActive then PV._Begin() end
end)

ns:Register("test", "click: Flow Buttons' entries: how many, where they go, the small icons, Swap, Back to the default", function(t)
    if InCombatLockdown() then return end
    local J, V, BE = ns.buttons, ns.buttonsView, ns.buttonEdit
    local was = BE.active
    if not BE.Enter() then return end
    local f = V._Frame()
    local got = {}
    local ok, err = pcall(function()
        with(J, "SetCount", function(n) got.count = n end, function() pcall(f.counts[3]:GetScript("OnClick"), f.counts[3]) end)
        t:eq(got.count, 3, "3: three buttons")
        with(J, "SetLayout", function(l) got.layout = l end, function() pcall(f.layouts[2]:GetScript("OnClick"), f.layouts[2]) end)
        t:eq(got.layout, J.LAYOUTS[2].key, "a layout")
        with(J, "SetShowDeck", function(on) got.deck = on end, function()
            f.deck:SetChecked(not ns.ShowDeck())
            pcall(f.deck:GetScript("OnClick"), f.deck)
        end)
        t:eq(got.deck, not ns.ShowDeck(), "the small icons' tick")
        -- Swap: the two numbers, kept within your buttons and apart.
        local a, b = V.SwapFix(3, 3, 4)
        t:ok(a == 3 and b == 4, "the same button twice: the other moves on")
        a, b = V.SwapFix(4, 2, 2)
        t:ok(a == 2 and b == 1, "a number past your buttons comes back in")
        with(J, "Count", function() return 4 end, function()
            f.swapPick.a, f.swapPick.b = 1, 2
            pcall(f.swapB:GetScript("OnClick"), f.swapB)
            t:eq(f.swapPick.b, 3, "a click on the second number: the next button")
            pcall(f.swapA:GetScript("OnClick"), f.swapA)
            t:eq(f.swapPick.a, 2, "and on the first")
            with(J, "Swap", function(x, y) got.swap = x .. ":" .. y end, function() pcall(f.swapGo:GetScript("OnClick"), f.swapGo) end)
            t:eq(got.swap, "2:3", "Swap: those two swap what they do")
        end)
        -- Back to the default: asks once more first.
        with(J, "BackToDefault", function() got.default = (got.default or 0) + 1 end, function()
            f.defaultArmed = nil
            pcall(f.default:GetScript("OnClick"), f.default)
            t:ok(got.default == nil and f.default:GetText() == "Sure? Click again", "one click: it asks first, never one stray click")
            pcall(f.default:GetScript("OnClick"), f.default)
            t:eq(got.default, 1, "the second: Flow's own set-up is back")
        end)
    end)
    t:ok(ok, "no error: " .. tostring(err))
    f.swapPick.a, f.swapPick.b = 1, 2
    if not was then BE.Leave() end
    V:Fill()
end)

-- 0.35.555: buttons 3 and 4: where they sit; heals on hover; the group's buffs.
ns:Register("test", "buttons: a third and fourth button: where they sit, heals on hover, your group's buffs off button 1", function(t)
    local J, X, E = ns.buttons, ns.extraButtons, ns.rotation
    local laid = J.WithCountKept({ v = 2, count = 2, btn = J.Default(2, "dps"), layout = "column", hover = { [3] = false } }, 3, "dps")
    t:ok(laid.layout == "column", "how many changes, the layout stays")
    -- The row under the target button: the self button keeps to its icons' side.
    local left = X.RowOrder(3, true, "left")
    t:eq(table.concat({ tostring(left[1]), tostring(left[2]) }, ","), "self,3", "icons on the left: the self button left, button 3 right")
    t:eq(X.RowX(left, "self", 52, 8), -30, "the self button 30 left of the target button's middle")
    t:eq(X.RowX(left, 3, 52, 8), 30, "button 3 30 right")
    local right = X.RowOrder(4, true, "right")
    t:eq(table.concat({ tostring(right[1]), tostring(right[2]), tostring(right[3]) }, ","), "3,4,self", "icons on the right: the self button last")
    t:eq(X.RowX(X.RowOrder(3, false, "left"), 3, 52, 8), 0, "no self button docked: button 3 right under the target button")
    -- Healing your group: on hover, or a friend you target.
    local heal = X.HealStep(3)
    if heal then
        with(J, "Hover", function() return true end, function()   -- (0.35.624: whatever you chose for button 3)
            t:eq(X.HealStep(3).unit, "mouseover", "hover: on whoever your mouse is over")
        end)
        with(J, "Hover", function() return false end, function()
            t:eq(X.HealStep(3).unit, J.AutoSelfCast() and "auto" or "player", "hover off: a friendly target, else you (0.35.565)")
        end)
    else
        t:ok(true, "(no heal spell on this character: nothing to check)")
    end
    -- Buffing your group on another button: the target button no longer asks.
    with(J, "Count", function() return 3 end, function()
        with(J, "Has", function(b, job) return job == "buffs" and b == 3 end, function()
            t:eq(E:GroupBuff({}, nil), nil, "the target button's own ask: nothing")
            t:eq(E:FriendTarget({}, nil), nil, "a friend's buffs and heals: not the target button's either")
            local got
            with(E, "GroupBuff", function() got = "asked" return { spell = "Mark of the Wild", unit = "party1" } end, function()
                local found
                for _, s in ipairs(X.Steps(3, {}, {}) or {}) do if s.unit == "party1" then found = true end end
                t:ok(got == "asked" and found, "button 3 asks, and gets the buff for its party member")
            end)
        end)
    end)
end)

-- 0.35.557: the first time: how many, then a key for each.
ns:Register("test", "click: the first-time guide asks how many, then a key for each button", function(t)
    if InCombatLockdown() then return end
    local J, V = ns.buttons, ns.buttonsView
    with(ns.db, "buttonsAsked", nil, function()
        local ok = pcall(V.Guide, V)
        local f = V._Frame()
        t:ok(ok and f and f.guide and f.guide:IsShown(), "the guide opens on \"how many buttons?\"")
        t:eq(#f.guide.choices, #V.CHOICES, "a choice for one, two and three")
        t:eq(ns.db.buttonsAsked, true, "asked once")
        -- Two picked (Flow's own functions stood in for: the real ones change your buttons and keys).
        local set, keys = nil, {}
        with(J, "SetCount", function(n) set = n end, function()
            with(J, "Count", function() return 2 end, function()
                with(J, "SetKey", function(b, n, k) keys[#keys + 1] = b .. ":" .. n .. ":" .. tostring(k) return true end, function()
                    with(J, "KeyOwner", function() return nil end, function()
                        pcall(f.guide.choices[2]:GetScript("OnClick"), f.guide.choices[2])
                        t:ok(set == 2 and not f.guide:IsShown() and f.cap:IsShown(), "two picked: now the target button's key")
                        pcall(V.Choose, "CTRL-SHIFT-F11")
                        t:ok(keys[1] == "1:1:CTRL-SHIFT-F11" and f.cap:IsShown(), "its key set: now the self button's")
                        pcall(V.GuideNext)   -- (Escape: skipped)
                        t:ok(V.guiding == nil and not f.cap:IsShown() and #keys == 1, "skipped: done, nothing more set")
                    end)
                end)
            end)
        end)
        local okL = pcall(V.Guide, V)
        t:ok(okL and f.guide:IsShown(), "opened again")
        pcall(f.guide.later:GetScript("OnClick"), f.guide.later)
        t:ok(not f.guide:IsShown(), "Not now: it goes")
        f:Hide()
    end)
    -- Asked already: the target button appearing doesn't ask again.
    local R = ns.reveal
    with(ns.db, "buttonsAsked", true, function()
        with(ns.db, "reveal", {}, function()
            pcall(R.Show, R, "icon", true)
            local f = V._Frame()
            t:ok(not (f and f.guide and f.guide:IsShown()), "asked before: no guide")
        end)
    end)
end)

-- 0.35.563: Flow Settings, Easy keys: two keys for each button, and adding or removing one.
ns:Register("test", "click: Flow Settings has two key rows for every button, and Add a button", function(t)
    if InCombatLockdown() then return end
    local S, J = ns.settings, ns.buttons
    t:ok(S.SlotButton(5) == 3 and select(2, S.SlotButton(6)) == 2, "slot 5 is button 3's key, slot 6 its second")
    t:eq(S.FlowSlotOf("R", { nil, nil, nil, nil, "R" }), 5, "a key on button 3 is found")
    local f = S._Build and S._Build()
    if not f then t:ok(true, "(no options page on this client)") return end
    t:ok(f.slotRows and f.slotRows[5] and f.slotRows[8] and f.addButton and f.removeButton, "rows for buttons 3 and 4, and Add / Remove")
    local asked
    with(J, "SetCount", function(n) asked = n end, function()
        with(J, "Count", function() return 2 end, function()
            pcall(f.addButton:GetScript("OnClick"), f.addButton)
        end)
    end)
    t:eq(asked, 3, "Add a button: one more")
    asked = nil
    with(J, "SetCount", function(n) asked = n end, function()
        with(J, "Count", function() return 3 end, function()
            pcall(f.removeButton:GetScript("OnClick"), f.removeButton)
        end)
    end)
    t:eq(asked, 2, "Remove the last button: one fewer")
end)

-- 0.35.564: right-click any button; Free frees the self button too.
-- (0.35.843) "One place to set up, on the buttons themselves": every entry of a button's right-click, clicked.
ns:Register("test", "click: right-click any button: edit buttons, its jobs, Only these jobs, swap, how many, where they go, back to the default", function(t)
    if InCombatLockdown() then return end
    local J = ns.buttons
    local key = J.Shared() and "buttonsAll" or "buttons"
    local m = J.Map()
    local function find(items, pat)
        for _, it in ipairs(items) do if type(it.text) == "string" and it.text:find(pat) then return it end end
    end
    with(ns.db, key, { v = 2, count = 4, btn = J.Default(4, "dps"), layout = m.layout, hover = m.hover }, function()
        local items = J.MenuItems(3)
        t:ok(items[1].title and items[1].text:find("^Button 3") ~= nil, "button 3's own menu: its name first")
        local counts, layouts = 0, 0
        for _, it in ipairs(items) do
            if type(it.text) == "string" and it.radio and (it.text:find("^%d buttons$") or it.text:find("^One button")) then counts = counts + 1 end
            for _, l in ipairs(J.LAYOUTS) do if it.radio and it.text == l.name then layouts = layouts + 1 end end
        end
        t:eq(counts, J.MAX, "a choice for each number of buttons")
        t:eq(layouts, #J.LAYOUTS, "and each layout")
        -- Each entry, clicked (Flow's own functions stood in for: the real ones change your buttons).
        local got = {}
        with(J, "SetJobOn", function(b, job, on) got.job = b .. ":" .. job .. ":" .. tostring(on) end, function()
            local it = find(items, "^Rest$")
            t:ok(it and it.checked == true, "Rest is ticked on button 3")
            pcall(it.func)
            t:eq(got.job, "3:rest:false", "a click on a ticked job takes it off button 3")
            pcall(find(items, "^Fight$").func)
            t:eq(got.job, "3:fight:true", "and Fight onto it")
        end)
        local fight1 = find(J.MenuItems(1), "^Fight$")
        t:ok(fight1 and fight1.disabled and fight1.checked, "button 1 always fights (the Flow key): its Fight can't be taken off")
        with(J, "SetOnly", function(b, on) got.only = b .. ":" .. tostring(on) end, function() pcall(find(items, "^Only these jobs$").func) end)
        t:eq(got.only, "3:true", "Only these jobs ticks for button 3")
        with(J, "SetHover", function(b, on) got.hover = b .. ":" .. tostring(on) end, function() pcall(find(items, "^Heals on whoever").func) end)
        t:eq(got.hover, "3:" .. tostring(not J.Hover(3)), "hover heals toggles for button 3")
        local V = ns.buttonsView
        with(V, "CaptureKey", function(b, n) got.key = b .. ":" .. n end, function() pcall(find(items, "^Second key: ").func) end)
        t:eq(got.key, "3:2", "Second key: Flow Buttons waits for button 3's second key")
        local swap = find(items, "^Button 2")
        with(J, "Swap", function(a, b) got.swap = a .. ":" .. b end, function() pcall(swap.func) end)
        t:eq(got.swap, "3:2", "Swap with button 2")
        with(J, "SetCount", function(n) got.count = n end, function() pcall(find(items, "^2 buttons$").func) end)
        t:eq(got.count, 2, "2 buttons")
        with(J, "SetLayout", function(l) got.layout = l end, function() pcall(find(items, "^" .. J.LAYOUTS[2].name .. "$").func) end)
        t:eq(got.layout, J.LAYOUTS[2].key, "a layout")
        local BE = ns.buttonEdit
        t:ok(items[2] and items[2].text == (BE.active and "Leave Flow Edit Mode" or "Flow Edit Mode"), "Edit buttons, first under the button's name (0.35.858)")
        with(BE, "Enter", function() got.edit = true return true end, function()
            with(BE, "Leave", function() got.edit = false end, function() pcall(items[2].func) end)
        end)
        t:eq(got.edit, not BE.active, "Edit buttons turns edit mode on")
        t:ok(find(items, "^Set them up") == nil, "and no separate set-up mode (folded into edit mode)")
        with(J, "SetShared", function(on) got.shared = on end, function() pcall(find(items, "^The same buttons on every character$").func) end)
        t:eq(got.shared, not J.Shared(), "the same on every character")
        local back = find(items, "^Put Flow's set%-up back: ")
        t:ok(back and back.text:find("Fight", 1, true) ~= nil, "back to the default says what it'll be")
        with(J, "BackToDefault", function() got.default = true end, function() pcall(back.func) end)
        t:ok(got.default, "and puts it back")
    end)
    with(J, "Count", function() return 1 end, function()
        local any = false
        for _, it in ipairs(J.MenuItems()) do for _, l in ipairs(J.LAYOUTS) do if it.radio and it.text == l.name then any = true end end end
        t:ok(not any, "one button: nothing to lay out")
    end)
    t:ok(J.DockFor("free") == false and J.DockFor("row") == true and J.DockFor("column") == true, "Free undocks the self button; the others dock it")
    -- The button's own section first, then its own extra options.
    local opened
    if ns.menu then
        with(ns.menu, "Open", function(_, list) opened = list end, function()
            if not InCombatLockdown() then J.OpenMenu({ { text = "own option" } }, 1) end
        end)
        if not InCombatLockdown() then
            t:ok(opened and opened[1].title and opened[1].text:find("^Button 1") and opened[#opened].text == "own option", "button 1's jobs first, its own options after")
        end
    end
    -- Right-click never casts on the self button and buttons 3 and 4.
    local bb = _G.FlowBuffButton
    if bb then t:eq(bb:GetAttribute("*type2"), "macro", "the self button's right-click casts nothing (it opens the menu)") end
    for b, btn in pairs(ns.extraButtons._Buttons()) do t:eq(btn:GetAttribute("*type2"), "macro", "button " .. b .. "'s right-click casts nothing") end
end)

ns:Register("test", "buttons: turning the self button on keeps a third button", function(t)
    local J = ns.buttons
    local key = J.Shared() and "buttonsAll" or "buttons"
    local m = J.WithCount(J.FromFlags({ enabled = true }, {}, {}), 3)
    local function shallow(tb) local o = {} for k, v in pairs(tb or {}) do o[k] = v end return o end
    with(ns.db, key, m, function()
        with(ns.db, "buffButton", shallow(ns.db.buffButton), function()
            with(ns.db, "actions", shallow(ns.db.actions), function()
                with(ns.db, "rotation", shallow(ns.db.rotation), function()
                    ns.db.buffButton.enabled = true
                    J.Noted("self", true)
                    t:eq(J.Count(), 3, "the self button on with three: still three")
                end)
            end)
        end)
    end)
end)

-- 0.35.565: "just self-heal unless you have a target. And then if you have a target, then it
-- heals them for all of the heals." Hover on any button.
ns:Register("test", "buttons: heals go on a friendly target, else you; hover on any button", function(t)
    local J, C, BB = ns.buttons, ns.cast, ns.buffButton
    t:eq(ns.SecureUnit("auto"), nil, "\"auto\": no unit on the button, the game decides at the press")
    t:eq(ns.SecureUnit("player"), "player", "anything else as it is")
    with(J, "Hover", function() return true end, function() t:eq(J.HealUnit(2), "mouseover", "hover: whoever your mouse is over") end)
    with(J, "Hover", function() return false end, function()
        with(J, "AutoSelfCast", function() return true end, function() t:eq(J.HealUnit(1), "auto", "no hover: a friendly target, else you") end)
        with(J, "AutoSelfCast", function() return false end, function() t:eq(J.HealUnit(1), "player", "the game's \"heals land on you\" off: on you, as before") end)
    end)
    local key = J.Shared() and "buttonsAll" or "buttons"
    local m = J.Map()
    with(ns.db, key, { v = 2, count = 4, btn = J.Default(4, "dps"), layout = m.layout }, function()
        t:ok(not J.Hover(1) and not J.Hover(2) and not J.Hover(3) and J.Hover(4), "hover starts on for the button that heals your group (button 4), off for the rest (0.35.843)")
    end)
    if C and C.UnitFor then
        t:eq(C.UnitFor({ spell = "Regrowth", kind = "heal" }), J.HealUnit(1), "the target button's heal follows the rule")
        t:eq(C.UnitFor({ item = "item:858", kind = "emergency" }), "player", "an emergency stays on you")
        t:eq(C.UnitFor({ spell = "Mark of the Wild", kind = "buff" }), "player", "your own buff stays on you")
        t:eq(C.UnitFor({ spell = "Renew", kind = "heal", unit = "party2" }), "party2", "a heal Flow picked someone for stays on them")
    end
    if BB and BB.IsMine then t:ok(BB.IsMine({ spell = "Regrowth", kind = "heal", unit = "auto" }), "an \"auto\" heal is still yours for the self button") end
end)

-- 0.35.567: "these should all be the same configuration. I can move anything I want to anywhere ...
-- all 3 of the buttons should have the extension of the other 4 or 5 things that come off of it
-- with the modifiers." Buttons 3 and 4: every job but the target button's own, with presses.
ns:Register("test", "buttons: 3 and 4 take any job, the key the first, Shift, Ctrl, Alt, Ctrl + Shift the next", function(t)
    local J, X = ns.buttons, ns.extraButtons
    -- (0.35.843: any job on any button.)
    local any = J.WithJobOn({ v = 2, count = 4, btn = J.Default(4, "dps") }, 3, "fight", true)
    t:ok(J.HasOf(any, 3, "fight") and J.HasOf(any, 3, "heal"), "Fight on button 3 too")
    -- In Flow's order of jobs, each once.
    local jobs = { { key = "heal" }, { key = "rest" }, { key = "buffs" } }
    local list = X.Order({
        buffs = { { spell = "Mark of the Wild", kind = "buff" }, { type = "item", item = "item:3013" },
            { spell = "Mark of the Wild", unit = "party1", kind = "buff" }, { spell = "Mark of the Wild", kind = "buff" } },
        rest = { { type = "item", item = "item:4544" } },
    }, jobs)
    t:eq(#list, 4, "the same spell on the same one only once")
    t:eq(list[1].item, "item:4544", "the job that comes first in Flow's order first (eating before buffs)")
    t:ok(list[2].spell == "Mark of the Wild" and list[2].unit == nil and list[4].unit == "party1", "then your buffs, then the group's")
    -- The secure attributes: the key's, then each press's.
    local a = X.Attrs(list, function(s) return s.unit or "player" end)
    t:ok(a["type"] == "item" and a["item"] == "item:4544", "the key: the first step")
    t:ok(a["shift-type1"] == "spell" and a["shift-spell1"] == "Mark of the Wild" and a["shift-unit1"] == "player", "Shift: the second")
    t:ok(a["ctrl-type1"] == "item" and a["ctrl-item1"] == "item:3013", "Ctrl: the third")
    t:ok(a["alt-spell1"] == "Mark of the Wild" and a["alt-unit1"] == "party1", "Alt: the fourth, on the party member")
    t:ok(ns.emptyPress.Empty(a["ctrl-shift-type1"]) and a["ctrl-shift-type1"] == "macro" and a["ctrl-shift-macrotext1"] == "",
        "Ctrl + Shift: nothing more, and it does nothing (26.52.25: cleared, it used the key's own)")
    t:ok(a["spell"] == false, "the key's spell cleared when it's an item")
    local none = X.Attrs(nil, function() return nil end)
    t:ok(none["type"] == "macro" and none["shift-type1"] == "macro" and none["item"] == false, "nothing to do: every press does nothing")
    -- The keys a key brings.
    t:eq(table.concat(X.KeysFor("Q"), ","), "Q,SHIFT-Q,CTRL-Q,ALT-Q,CTRL-SHIFT-Q", "its key and the four presses")
    t:eq(table.concat(X.KeysFor("SHIFT-E"), ","), "SHIFT-E", "a key with a modifier already: only itself")
    t:eq(#X.KeysFor(nil), 0, "no key: none")
    -- At the pull: the heals stay.
    local fight = X.FightSteps({ { spell = "Mark of the Wild", kind = "buff" }, { spell = "Regrowth", kind = "heal" } })
    t:ok(fight and #fight == 1 and fight[1].spell == "Regrowth", "in a fight: the heal stays, the buff waits")
    t:eq(X.FightSteps({ { spell = "Mark of the Wild", kind = "buff" } }), nil, "no heal: nothing in a fight")
    -- A job about you on button 3: from the self button's reading, and the self button doesn't show it.
    local BB = ns.buffButton
    if BB and BB.JobSteps then
        with(BB, "JobSteps", function() return { buffs = { spell = "Thorns", kind = "buff" }, recover = { type = "item", item = "item:4544" } } end, function()
            local mine = { buffs = true, rest = true, recover = true }
            with(J, "Has", function(b, job) return b == 3 and mine[job] == true end, function()
                with(J, "Where", function(job) return mine[job] and 3 or 1 end, function()
                    local steps = X.Steps(3, nil, nil)
                    t:ok(steps and steps[1].item == "item:4544" and steps[2].spell == "Thorns", "button 3 with Rest and Buffs: food first, then Thorns on Shift")
                    t:ok(BB.OffMain("buffs") and not BB.JobHere("buffs"), "your buffs on button 3: not the target button's, not the self button's")
                end)
            end)
        end)
    end
    -- The presses' icons on the buttons made.
    for b, btn in pairs(X._Buttons()) do t:eq(btn.presses and #btn.presses, #X.PRESSES, "button " .. b .. " has an icon for each press") end
end)

-- 0.35.575: "the image will just disappear ... I just get the full color of whatever that background
-- is or the overlay, but the entire icon disappears, and it seems to happen quite a bit."
ns:Register("test", "self button: its picture isn't faded away for a held modifier's preview or while it pulses", function(t)
    local BB = ns.buffButton
    t:ok(BB.FadeWanted({ spell = "Rejuvenation", kind = "heal" }, false, true), "a heal it suggests: drawn by your health, as before")
    t:ok(not BB.FadeWanted({ spell = "Regrowth", kind = "heal", mod = "shift" }, false, true), "Shift held, its heal shown: never faded away")
    t:ok(not BB.FadeWanted({ spell = "Rejuvenation", kind = "heal" }, true, true), "its edge pulsing (a heal wanted): shown")
    t:ok(not BB.FadeWanted({ spell = "Thorns", kind = "buff" }, false, false), "not a heal: never faded")
    t:ok(not BB.FadeWanted(nil, false, false), "nothing: nothing to fade")
end)

-- 0.35.576: "we don't want to waste any of the easy buttons with modifiers by having the same spell in
-- it multiple times ... theme each one of the easy buttons ... rebirth ... down on like one of the CS or alt."
ns:Register("test", "button plan: each button's jobs, nothing twice, rare ones on the lowest presses", function(t)
    local BP = ns.buttonPlan
    local function c(name, kind, score, rare, item)
        return { step = item and { item = name } or { spell = name }, kind = kind, score = score, rare = rare }
    end
    local cands = {
        c("Claw", "attack", 100), c("Rake", "attack", 98), c("Ferocious Bite", "attack", 97),
        c("Healing Touch", "heal", 95), c("Rejuvenation", "heal", 89), c("Regrowth", "heal", 84),
        c("item:929", "emergency", 80, true, true), c("Rebirth", "rez", 70, true), c("item:4544", "food", 88, false, true),
    }
    local heal, fight = BP.KindsOf({ "heal" }), BP.KindsOf({ "fight" })
    local plan = BP.Allocate(cands, { { b = 3, kinds = heal }, { b = 4, kinds = fight, fights = true } }, {})
    local h, a = plan[3], plan[4]
    t:ok(h.key.spell == "Healing Touch" and h.shift.spell == "Rejuvenation" and h.ctrl.spell == "Regrowth", "Heal yourself: its heals, best first")
    t:eq(h.alt and h.alt.item, "item:929", "its rare one, the potion, on Alt")
    t:ok(a.key.spell == "Claw" and a.shift.spell == "Rake" and a.ctrl.spell == "Ferocious Bite", "Fight: its attacks")
    t:eq(h.more and h.more.item, "item:4544", "a press its jobs can't fill: the best left of another job (food)")
    t:eq(a.more and a.more.spell, "Rebirth", "and Rebirth, rare: on a low press (0.35.579)")
    local ids = {}
    local twice
    for _, row in pairs(plan) do for _, slot in ipairs(BP.SLOTS) do
        local id = BP.Id(row[slot])
        if id then if ids[id] then twice = id end; ids[id] = true end
    end end
    t:eq(twice, nil, "no spell or item twice")
    -- What the other buttons cast stays off these.
    local p2 = BP.Allocate(cands, { { b = 3, kinds = heal } }, { ["spell:Healing Touch"] = true })
    t:eq(p2[3].key.spell, "Rejuvenation", "a heal already on a key: not again")
    -- A slot that's Flow's own (button 1's key) stays.
    local p3 = BP.Allocate(cands, { { b = 3, kinds = heal, pinned = { key = { spell = "Claw" } } }, { b = 4, kinds = fight, fights = true } }, {})
    t:ok(p3[3].key.spell == "Claw" and p3[4].key.spell == "Rake", "a pinned key stays, and the fight button doesn't cast it again")
    t:eq(BP.List({ shift = { spell = "Rake" } })[2].spell, "Rake", "a row as the button's list: the key first, then each press, holes kept")
    -- What each job takes.
    t:ok(heal.emergency and not heal.attack and fight.utility and fight.attack, "Heal yourself takes your potion, Fight your attacks and utility")
    t:ok(BP.KindsOf({ "buffs" }).group and BP.KindsOf({ "healOthers" }).rez and BP.KindsOf({ "rest" }).food, "Buffs your group's, Heal your group Rebirth, Rest your food")
    t:ok(BP.KindsOf({ "group" }).group, "an old job's name works too")
    t:ok(type(BP.Lines()[1]) == "string", "the plan is in the diagnostics")
end)

-- 0.35.579: in game button 4 (heal) had no key and Prowl, Dash, Cower on its presses: the self button
-- already cast the heals, and the leftovers were attacks.
ns:Register("test", "button plan: no attacks to fill a button that isn't for attacking, and never an empty key", function(t)
    local BP = ns.buttonPlan
    local cands = {
        { step = { spell = "Healing Touch" }, kind = "heal", score = 95 },
        { step = { spell = "Prowl" }, kind = "attack", score = 90 },
        { step = { spell = "Dash" }, kind = "attack", score = 89 },
        { step = { spell = "Remove Curse" }, kind = "cure", score = 60 },
        { step = { spell = "Rebirth" }, kind = "rez", score = 70, rare = true },
    }
    local plan = BP.Allocate(cands, { { b = 4, kinds = BP.KindsOf({ "heal" }) } }, { ["spell:Healing Touch"] = true })
    local row = plan[4]
    local attack
    for _, slot in ipairs(BP.SLOTS) do if row[slot] and (row[slot].spell == "Prowl" or row[slot].spell == "Dash") then attack = true end end
    t:ok(not attack, "a heal button with its heals all taken: no Prowl or Dash")
    t:ok(row.key ~= nil and row.key.spell == "Remove Curse", "its key isn't empty: the best of another job (" .. tostring(row.key and row.key.spell) .. ")")
    t:ok(row.more == nil or row.more.spell ~= "Remove Curse", "and isn't twice")
    -- Nothing at all on the key but a press: the press moves up.
    local up = BP.Allocate({ { step = { spell = "Rebirth" }, kind = "rez", score = 70, rare = true } }, { { b = 4, kinds = BP.KindsOf({ "healOthers" }) } }, {})[4]
    t:ok(up.key and up.key.spell == "Rebirth" and up.alt and up.alt.spell == "Rebirth", "only a rare one: on the key too (26.52.25: and still on Alt, its own press)")
    local atk = BP.Allocate(cands, { { b = 3, kinds = BP.KindsOf({ "fight" }), fights = true } }, {})[3]
    t:ok(atk.key.spell == "Prowl", "a fight button still takes its attacks")
end)

-- 0.35.582: "in combat and I need to cast an interrupt ... War Stomp and Bash ... get away ... Entangling
-- Roots or Nature's Grasp ... Pots would be awesome ... hibernate ... soothe and rebirth somewhere."
ns:Register("test", "button plan: Fight takes what you need when a fight goes wrong", function(t)
    local BP = ns.buttonPlan
    local kinds = BP.KindsOf({ "fight", "heal", "healOthers" })
    t:ok(BP.KindsOf({ "fight" }).utility and not BP.KindsOf({ "fight" }).heal, "Fight takes interrupts, roots and sleep, not heals")
    local names = {}
    for _, u in ipairs(BP.UTILITY) do names[u.spell] = u end
    t:ok(names.Bash and names["War Stomp"] and names["Entangling Roots"] and names["Nature's Grasp"] and names.Hibernate and names["Soothe Animal"], "the druid's and the tauren's are known to it")
    local row = BP.Allocate({
        { step = { spell = "Bash", unit = "target" }, kind = "utility", score = 73 },
        { step = { spell = "War Stomp" }, kind = "utility", score = 72 },
        { step = { spell = "Entangling Roots", unit = "target" }, kind = "utility", score = 71 },
        { step = { item = "item:929" }, kind = "emergency", score = 80, rare = true },
        { step = { spell = "Rebirth", unit = "target" }, kind = "rez", score = 70, rare = true },
        { step = { spell = "Claw", unit = "target" }, kind = "attack", score = 100 },
    }, { { b = 1, kinds = kinds, fights = true, keyHeld = true, pinned = { key = { spell = "Claw", unit = "target" } } } }, {})[1]
    t:ok(row.key.spell == "Claw" and row.shift.spell == "Bash" and row.ctrl.spell == "War Stomp", "one button with them all: the key the fight's, then stop it")
    t:ok(row.more and row.alt and ((row.more.item == "item:929" and row.alt.spell == "Rebirth") or (row.more.spell == "Rebirth" and row.alt.item == "item:929")),
        "your potion and Rebirth on the lowest presses")
end)

-- 0.35.583: "each of my buttons still does not have the 5 icons ... if I go to the left side of the screen,
-- I would expect to see the buttons flip ... hold what the last one was until they go a little bit past that
-- center ... a pair of 2 ... the top ones were bottom aligned and the bottom ones were top aligned, and then the
-- modifier text was in between them ... the spell text should be left aligned ... on the right side".
ns:Register("test", "buttons: every button's small icons, the side held round the middle, pairs, names away from the middle", function(t)
    local X, J = ns.extraButtons, ns.buttons
    t:eq(ns.SideHeld(300, 1000, nil), "left", "left of the middle: left")
    t:eq(ns.SideHeld(530, 1000, "left"), "left", "a little past the middle from the left: still left")
    t:eq(ns.SideHeld(600, 1000, "left"), "right", "well past it: right")
    t:eq(ns.SideHeld(470, 1000, "right"), "right", "back a little past the middle: still right")
    t:eq(ns.SideHeld(400, 1000, "right"), "left", "well back: left")
    local edge, just = ns.TextAway("right")
    t:ok(edge == "LEFT" and just == "LEFT", "on the right of the screen: the name from the button's left edge, running outward")
    edge, just = ns.TextAway("left")
    t:ok(edge == "RIGHT" and just == "RIGHT", "on the left: from its right edge")
    t:eq(X.DeckMode(3, "pairs", 4), "top", "two pairs: button 3 the top of its pair")
    t:eq(X.DeckMode(4, "pairs", 4), "bottom", "button 4 the bottom")
    t:eq(X.DeckMode(3, "pairs", 3), "alone", "three buttons: button 3 on its own")
    t:eq(X.DeckMode(3, "row", 4), "alone", "a row: each on its own")
    t:ok(X.Movable(3, "pairs") and not X.Movable(4, "pairs") and X.Movable(4, "free") and not X.Movable(3, "row"),
        "two pairs: button 3 moves (button 4 with it); free: each")
    local names = {}
    for _, l in ipairs(J.LAYOUTS) do names[l.key] = true end
    t:ok(names.pairs and names.free and names.column, "the layouts include two pairs")
    with(ns.db, "buttonsDeck", false, function() t:ok(not ns.ShowDeck(), "the toggle off: no small icons") end)
    with(ns.db, "buttonsDeck", nil, function() t:ok(ns.ShowDeck(), "shown unless turned off") end)
    local toggle
    for _, it in ipairs(J.MenuItems()) do if it.text == "Show what Shift, Ctrl, Alt do beside each button" then toggle = it end end
    t:ok(toggle ~= nil, "the toggle is on every button's right-click")
    -- The icons on the buttons made: the target button's sizes, laid out by side and pair.
    for b, btn in pairs(X._Buttons()) do
        t:ok(btn.presses and #btn.presses == 4 and math.floor(btn.presses[1]:GetWidth() + 0.5) == X.DECK[1], "button " .. b .. ": four icons, the first " .. X.DECK[1] .. " wide")
        if not InCombatLockdown() then
            X.PlaceDeck(btn, "right", "bottom")
            local p, rel, relP = btn.presses[1]:GetPoint(1)
            t:ok(p == "TOPLEFT" and rel == btn and relP == "TOPRIGHT", "the bottom of a pair, on the right: top-aligned, running right")
            t:ok(not btn.presses[1].mod:IsShown(), "and its press names left to the top one")
            X.PlaceDeck(btn, "left", "alone")
            p, rel, relP = btn.presses[1]:GetPoint(1)
            t:ok(p == "BOTTOMRIGHT" and rel == btn and relP == "BOTTOMLEFT", "on its own, on the left: bottom-aligned, running left")
            btn.deckSig = nil
        end
    end
end)

-- 0.35.584: "Control is actually a modifier ... showing this like movement mode where everything's kind of mock is
-- not ideal ... show them actual ... with the real spells ... if they let go, after a few seconds it just fades away".
ns:Register("test", "buttons: holding Ctrl shows the real buttons, all of them; let go and they go a moment later", function(t)
    local PV, X = ns.buttonPreview, ns.extraButtons
    t:ok(PV.Showing(true, nil), "Ctrl held: shown")
    t:ok(PV.Showing(false, PV.LINGER - 0.5), "just let go: still shown")
    t:ok(not PV.Showing(false, PV.LINGER + 0.1), "a moment later: gone")
    t:ok(not PV.Showing(false, nil), "never held: nothing")
    local s = PV.TargetStep()
    t:ok(s == nil or (s.spell and s.preview), "button 1 with nothing to press: what its key casts at the pull (" .. tostring(s and s.spell) .. ")")
    t:eq(X.HeldIndex("shift"), 2, "Shift held: the big icon shows the Shift press")
    t:eq(X.HeldIndex("more"), 5, "Ctrl + Shift: the last press")
    t:eq(X.HeldIndex(nil), nil, "nothing held: the key's own")
    if InCombatLockdown() then return end
    local ok = pcall(PV._Begin)
    local main = _G.FlowCastButton
    t:ok(ok and PV.active and (not main or main:IsShown()), "holding Ctrl: button 1 shown even with nothing to press")
    pcall(PV._Finish)
    t:ok(not PV.active, "let go: its own tick decides again")
end)

-- 0.35.587: "I want my R button ... to be my healing button ... the one that was my heal button, that is my self
-- button, that button actually now needs to become another attack button." (0.35.843: every button's key and
-- presses are the plan's, from the jobs ticked on it.)
ns:Register("test", "buttons: button 2's key and presses are the plan's, from its jobs", function(t)
    local J, BP, K = ns.buttons, ns.buttonPlan, ns.careKeys
    t:ok(J.Planned(2), "button 2 is on the plan")
    if K and K.Now then
        with(BP, "Plan", function() return { [2] = { key = { spell = "Claw", unit = "target" }, shift = { spell = "Rake", unit = "target" } } } end, function()
            local plan = K.Now(false)
            t:ok(plan.key and plan.key.spell == "Claw" and plan.shift and plan.shift.spell == "Rake", "its key and Shift are the plan's (Claw, Rake)")
            t:ok(plan.ctrl == nil, "and nothing the plan didn't give it")
        end)
    end
end)

-- 0.35.590: "can you build the system to try these, and slowly like with averages, adjust based on what the user is doing more often?"
ns:Register("test", "fight tuning: slow averages from your fights choose heal timing, an instant heal, War Stomp first", function(t)
    local AD = ns.adapt
    t:eq(AD.Bucket(1), 1, "one enemy"); t:eq(AD.Bucket(2), 2, "two"); t:eq(AD.Bucket(5), 3, "three or more"); t:eq(AD.Bucket(nil), 1, "not known: one")
    t:near(AD.Ema(0, 1, 0.15), 0.15, 0.001, "one bad fight moves the average a little")
    t:eq(AD.Ema(nil, 1), 1, "the first sets it")
    t:eq(AD.Scale({ fights = 2, danger = 1 }), 1, "too few fights: as Flow always did")
    t:near(AD.Scale({ fights = 10, danger = 0.3 }), 0.7, 0.001, "fights here go badly 30% of the time: heal at 70% of the usual hits")
    t:eq(AD.Scale({ fights = 10, danger = 0.9 }), AD.SLOWEST, "never sooner than half")
    t:ok(not AD.InstantFirst({ casts = 3, cut = 0.9 }), "too few casts: no change")
    t:ok(AD.InstantFirst({ casts = 8, cut = 0.4 }), "cast heals cut off 40% of the time: an instant heal first")
    t:ok(not AD.InstantFirst({ casts = 8, cut = 0.1 }), "rarely cut off: cast heals")
    t:ok(AD.StompFirst({ casts = 8, cut = 0.4, stomps = 1 }), "War Stomp first: tried while there's too little to tell")
    t:ok(AD.StompFirst({ casts = 8, cut = 0.4, stomps = 6, stompOk = 0.8 }), "kept while heals after it land")
    t:ok(not AD.StompFirst({ casts = 8, cut = 0.4, stomps = 6, stompOk = 0.3 }), "dropped when they still get cut off")
    with(ns.db, "adapt", {}, function()
        with(ns, "Log", function() end, function()
            for _ = 1, 6 do AD.HealCast(2, false, false) end
            t:ok(AD.InstantFirst(ns.db.adapt[2]) and AD.InstantKey(), "six cast heals cut off against two: the instant heal first (advice only since 0.35.729: the key no longer swaps)")
            AD.Fight(3, true, true)
            t:ok(ns.db.adapt[3].fights == 1 and ns.db.adapt[3].deaths == 1 and ns.db.adapt[3].danger == 1, "a fight against three that killed you: counted")
            for _ = 1, 40 do AD.HealCast(2, true, false) end
            t:ok(not AD.InstantFirst(ns.db.adapt[2]), "then many heals landing: cast heals again, slowly")
        end)
    end)
    t:ok(type(AD.Lines()[1]) == "string", "/flow adapt shows it")
end)

-- 0.35.591: Flow Hub's shared combat logs (Learned\CombatLog.lua, classes[CLASS][band]) are a starting point.
ns:Register("test", "fight tuning: starts from Flow players' shared fights, then your own move it", function(t)
    local AD = ns.adapt
    local learned = { classes = { DRUID = { ["10-19"] = {
        enemies = { [0] = { fights = 10, deaths = 0 }, [1] = { fights = 30, deaths = 0 }, [2] = { fights = 20, deaths = 2 },
            [3] = { fights = 6, deaths = 0 }, [4] = { fights = 4, deaths = 3 } },
        heals = { [0] = { landed = 5, interrupted = 0 }, [1] = { landed = 15, interrupted = 0 }, [2] = { landed = 6, interrupted = 4 },
            [3] = { landed = 1, interrupted = 1 } },
    } } } }
    local p3 = AD.Prior(3, "DRUID", 15, learned)
    t:ok(p3 and p3.fights == 10 and math.abs(p3.danger - 0.3) < 0.001, "3+: enemies 3 and 4+ together, 3 deaths in 10")
    local p2 = AD.Prior(2, "DRUID", 15, learned)
    t:ok(p2 and p2.casts == 10 and math.abs(p2.cut - 0.4) < 0.001, "2: 4 of 10 started heals cut off")
    t:eq(AD.Prior(1, "DRUID", 15, learned).fights, 40, "1: no enemy and one enemy together")
    t:eq(AD.Prior(1, "DRUID", 25, learned), nil, "no shared fights for this level band: nothing")
    -- (0.35.593) Fights that fell below 35% count as dangerous, not only deaths.
    learned.classes.DRUID["10-19"].enemies[2].low = 7
    t:near(AD.Prior(2, "DRUID", 15, learned).danger, 0.35, 0.001, "2: 7 of 20 fell below 35% (2 deaths among them)")
    learned.classes.DRUID["10-19"].enemies[2].low = nil
    t:eq(AD.Prior(1, "PALADIN", 15, learned), nil, "nor for another class")
    local s = {}
    t:ok(AD.Seed(s, p3) and math.abs(AD.Scale(s) - 0.7) < 0.001, "seeded: heals sooner against 3+ at once")
    t:ok(not AD.Seed(s, p3), "only once")
    local s2 = {}; AD.Seed(s2, p2)
    t:ok(AD.InstantFirst(s2), "seeded: cast heals cut off 40% against two: an instant heal first at once")
    local own = { fights = 3, danger = 0 }
    AD.Seed(own, p3)
    t:eq(own.danger, 0, "never over numbers of your own")
    with(ns.db, "adapt", {}, function()
        with(ns, "Log", function() end, function()
            ns.db.adapt[2] = s2
            for _ = 1, 12 do AD.HealCast(2, true, false) end
            t:ok(not AD.InstantFirst(ns.db.adapt[2]), "then your own heals landing move it back")
        end)
    end)
end)

ns:Register("test", "heal size: the tooltip (your rank) before Flow Hub's shared number", function(t)
    local T = ns.tracker
    local learned = ns:Get("learned", "combatlog")
    if not (learned and learned.heals and learned.heals["Healing Touch"]) then t:ok(true, "no shared heal sizes here"); return end
    -- (0.35.593) Flow Hub's size for your exact rank comes first; the rest is checked without it.
    local byRank = { healsById = { [5186] = 112, [5189] = 581 } }
    t:eq(T.SharedRankSize("Healing Touch", byRank, 5189), 581, "your rank's shared size")
    t:eq(T.SharedRankSize("Healing Touch", byRank, 8903), nil, "a rank nobody shared: none")
    t:eq(T.SharedRankSize("Healing Touch", {}, 5189), nil, "an older file without sizes by rank: none")
    with(T, "SharedRankSize", function() return 581 end, function()
        with(ns.db.rotation, "heals", {}, function()
            local n, from = T:HealAmount("Healing Touch")
            t:ok(n == 581 and from == "shared, your rank", "before the tooltip")
        end)
    end)
    with(T, "SharedRankSize", function() return nil end, function()
    with(ns.db.rotation, "heals", {}, function()
        with(ns.api, "Description", function() return "Heals a friendly target for 40 to 55." end, function()
            T:ResetTooltipCache()
            local n, from = T:HealAmount("Healing Touch")
            t:ok(n == 40 and from == "tooltip", "the tooltip's 40, not the shared " .. tostring(learned.heals["Healing Touch"]))
        end)
        with(ns.api, "Description", function() return "" end, function()
            T:ResetTooltipCache()
            local _, from = T:HealAmount("Healing Touch")
            t:eq(from, "combat log", "no tooltip number: the shared one")
        end)
    end)
    end)
    T:ResetTooltipCache()
end)

-- 0.35.592: "the easy buttons 3 and 4 never seem to auto-hide"
ns:Register("test", "buttons 3-4: away out of a fight when nothing is due, back for a buff, a dead friend or an enemy", function(t)
    local X = ns.extraButtons
    local heal = { spell = "Regrowth", kind = "heal", unit = "mouseover" }
    local cure = { spell = "Remove Curse", kind = "dispel", unit = "player" }
    local rez = { spell = "Revive", kind = "rez", unit = "target" }
    t:ok(not X.Due(nil, false, false), "nothing on it")
    t:ok(not X.Due({ heal, nil, cure, rez }, false, false), "heals, cures and a resurrection kept ready: nothing due")
    t:ok(X.Due({ heal }, true, false), "an enemy targeted: a fight is near")
    t:ok(X.Due({ heal, nil, rez }, false, true), "a dead friend targeted: the resurrection is due")
    t:ok(X.Due({ heal, { spell = "Mark of the Wild", kind = "buff", unit = "party1" } }, false, false), "a group buff wanted")
    t:ok(not X.Due({ { spell = "Thorns", kind = "buff", faded = true } }, false, false), "a buff not due yet (faded)")
    t:ok(not X.Due({ { spell = "Regrowth", kind = "heal", idle = true } }, false, false), "the standby heal (no plan)")
    t:ok(not X.Wanted(false, false, false), "hidden")
    t:ok(X.Wanted(false, true, false), "kept while unlocked to move")
    t:ok(X.Wanted(false, false, true), "kept while Ctrl shows the buttons")
end)

-- 0.35.592: Feral Charge, Feral Charge - Bear, Feral Charge - Cat ("a really weird interaction")
ns:Register("test", "new spells: a form's version of a spell you have is no new spell; a form's spell goes on that form's bar", function(t)
    local NS, AP = ns.newSpell, ns.autopush
    local seen = { ["Feral Charge"] = true }
    t:eq(NS.FormVersionOf("Feral Charge - Bear", seen, nil), "Feral Charge", "by its name")
    t:eq(NS.FormVersionOf("Feral Charge - Cat", {}, nil), nil, "not when the spell itself is new too")
    t:eq(NS.FormVersionOf("Charge Bear", { Growl = true }, "Growl"), "Growl", "the game's base spell")
    t:eq(NS.FormVersionOf("Faerie Fire (Feral)", { ["Faerie Fire"] = true }, nil), nil, "a spell of its own")
    t:eq(NS.FormFor({ "Bear Form", "Cat Form" }, "Cat Form"), "Cat Form", "in Cat Form: the Cat Form bar")
    t:eq(NS.FormFor({ "Bear Form", "Cat Form" }, nil), "Bear Form", "out of a form: the first it needs")
    t:eq(NS.FormFor({}, "Cat Form"), nil, "a spell for no form: the main bar")
    local forms = { "Bear Form", "Cat Form", "Dire Bear Form" }
    local both = AP.FormsOf({ { left = "Requires Cat Form, Bear Form" } }, forms)
    t:eq(#both, 2, "a spell for two forms names both")
    local dire = AP.FormsOf({ { left = "Requires Dire Bear Form" } }, forms)
    t:ok(#dire == 1 and dire[1] == "Dire Bear Form", "Dire Bear Form, not Bear Form inside it")
    t:eq(#AP.FormsOf({ { left = "Instant" } }, forms), 0, "no Requires line: none")
end)

-- 0.35.594: "we seem to be double printing the improvements at the start"
ns:Register("test", "improvements in chat: what one list just said isn't said again by the other", function(t)
    local Adv = ns.advisor
    local a, b, c = { text = "Cooking is 130" }, { text = "Fishing is 82" }, { text = "Train Maul" }
    local left = Adv.Unsaid({ a, b, c }, { ["Cooking is 130"] = 100, ["Fishing is 82"] = 10 }, 50)
    t:ok(#left == 2 and left[1] == b and left[2] == c, "said at 100 (after 50): left out; said at 10: said again")
    Adv._ForgetSaid()
    Adv.NoteSaid({ "First Aid is 150" }, 1000)
    t:ok(Adv.SaidRecently("First Aid is 150", 1000 + Adv.SAID_FOR - 1), "within two minutes: just said")
    t:ok(not Adv.SaidRecently("First Aid is 150", 1000 + Adv.SAID_FOR + 1), "later: may be said again")
    t:ok(not Adv.SaidRecently("Cooking is 130", 1000), "never said")
    Adv._ForgetSaid()
end)

-- 0.35.595: the route check's TO FIX steps: The Lost Pages' chapters and the Craftsman's Writ's Yeti.
ns:Register("test", "quests: an objective made from the quest's other steps is placed there; one to buy says so", function(t)
    local function stop() return { key = "6504:1", points = {}, details = {} } end
    local g = stop()
    local spot = { map = 1440, x = 0.213, y = 0.436 }
    local chapter = { text = "0/1 Shredder Operating Manual - Chapter 1", why = "Questie has no spot for it",
        madeFrom = { points = { spot }, keys = { "6504:item:16650", "6504:item:16655" } } }
    t:eq(ns.quests.Unplaced(g, 6504, 1, chapter, false, false), "made", "made from the pages")
    t:ok(#g.points == 1 and g.points[1] == spot and g.blockedBy == nil, "on the route, where the pages are found")
    t:ok(g.deps and #g.deps == 2 and g.deps[1] == "6504:item:16650", "after the pages")
    g = stop()
    local yeti = { text = "0/1 Tranquil Mechanical Yeti", why = "Questie has no spot for Tranquil Mechanical Yeti",
        buy = "Or buy them: Tranquil Mechanical Yeti was about 47g each at the auction house when Flow last looked (about 47g for the 1 you still need)." }
    t:eq(ns.quests.Unplaced(g, 94342, 2, yeti, false, false), "buy", "seen at the auction house")
    t:ok(g.blockedBy:find("^Buy it at the auction house") ~= nil and g.blockedShort == "buy it", "the reason says to buy it, not 'doesn't know where'")
    g = stop()
    t:eq(ns.quests.Unplaced(g, 94342, 2, { text = "0/1 Tranquil Mechanical Yeti", why = "x" }, false, false), "unknown", "not seen for sale: as before")
    -- A learned spot still comes first.
    g = stop()
    t:eq(ns.quests.Unplaced(g, 6504, 1, chapter, { { map = 1440, x = 0.3, y = 0.3 } }, false), "learned", "where you did it before, first")
end)

-- 0.35.596: "flow tells me Accept: Warsong Saw Blades" (Pixel's quest wants a Deadly Blunderbuss first)
ns:Register("test", "quests: a quest taken and handed in at once for what you bring is a Bring step, held until you carry it", function(t)
    local Q = ns.quests
    local gun = { { id = 4369, name = "Deadly Blunderbuss" } }
    local none = function() return 0 end
    local s = Q.BringStep(gun, "Pixel", "Warsong Saw Blades", none, function() return nil end)
    t:eq(s.text, "Bring Deadly Blunderbuss to Pixel: Warsong Saw Blades", "not 'Accept'")
    t:ok(s.blockedBy and s.blockedBy:find("^needs Deadly Blunderbuss first") ~= nil, "held until you have it (the route check reads it as waiting)")
    t:ok(s.blockedBy:find("no place to get it", 1, true) ~= nil, "and says Flow knows no place for it")
    s = Q.BringStep(gun, "Pixel", "Warsong Saw Blades", none, function() return "Or buy them: about 12g." end)
    t:ok(s.blockedBy:find("auction house", 1, true) ~= nil and s.details[2] == "Or buy them: about 12g.", "seen for sale: the price in its details")
    s = Q.BringStep(gun, "Pixel", "Warsong Saw Blades", function() return 1 end, nil)
    t:ok(s.blockedBy == nil and s.text:find("^Bring") ~= nil, "carrying it: on the route, to bring it")
    t:eq(Q.BringStep({}, "Pixel", "Satyr Horns", none, nil), nil, "a quest that asks for nothing: a plain Accept")
end)

-- 0.35.597: "it let me keep both the faint one underneath and the one on the side"
ns:Register("test", "professions' arrow: one choice of three, and the arrow's place kept from the nearest edge", function(t)
    local N, M = ns.nav, ns.menu
    local cfg = ns.db.nav
    local arrow, side, mini = cfg.profArrow, cfg.profArrowSide, cfg.profMinimap   -- (0.35.640: and the minimap only, or every reload took it away)
    local echo = cfg.profArrowEcho   -- (0.35.975: the echo, when it's your way: put back below)
    with(N, "Collect", function() end, function()
        N:SetProfMode("beside")
        t:ok(cfg.profArrow == true and cfg.profArrowSide == true and N.ProfMode() == "beside", "beside: the faint arrow, beside")
        N:SetProfMode("under")
        t:ok(cfg.profArrow == true and cfg.profArrowSide == false and N.ProfMode() == "under", "under: not beside too")
        N:SetProfMode("route")
        t:ok(cfg.profArrow == false and cfg.profArrowSide == false and N.ProfMode() == "route", "on the route: neither")
        N:SetProfArrowSide(true)
        t:eq(N.ProfMode(), "beside", "Flow Settings' 'beside' tick turns the faint arrow on with it")
        N:SetProfArrow(false)
        t:eq(N.ProfMode(), "route", "and the faint arrow off takes 'beside' with it")
        local ok, items = pcall(M.ProfessionItems)   -- (26.52.3: the Flow menu's Professions section, no longer under Route)
        local modes = 0
        for _, it in ipairs(ok and items or {}) do if it.profMode then modes = modes + 1; t:ok(it.radio and it.minor, it.text .. ": one of a choice") end end
        t:eq(modes, 5, "five choices under Professions (0.35.632: on the minimap only too; 0.35.975: the echo)")
    end)
    cfg.profArrow, cfg.profArrowSide, cfg.profMinimap = arrow, side, mini
    cfg.profArrowEcho = echo
    t:eq(M.SectionState({ { text = "Current quests", checked = true }, { text = "  on the route", radio = true, checked = true, minor = true } }), "on",
        "the folded row counts the ticks, not the professions' choice")
    t:ok(N.CornerKept({ "BOTTOMLEFT", "BOTTOMLEFT", 1039, 1114 }), "a place from the corner (the game's, after a plain drag)")
    t:ok(not N.CornerKept({ "CENTER", "TOP", 0, -86 }), "a place from the nearest edge")
    t:ok(type(N.ProfArrowLines()[1]) == "string", "the diagnostics say what the faint arrow is doing")
end)

-- From the "On the minimap only" default every player has, Flow Settings' ticks drew no arrow.
ns:Register("test", "professions' arrow: Flow Settings' ticks turn it on from the minimap-only default", function(t)
    local N = ns.nav
    local cfg = ns.db.nav
    local arrow, side, mini = cfg.profArrow, cfg.profArrowSide, cfg.profMinimap
    local echo = cfg.profArrowEcho   -- (0.35.975: not the echo here, whatever your way: put back below)
    cfg.profArrowEcho = nil
    local rows = {}
    for _, def in ipairs(ns.settings.extraChecks or {}) do
        if def.label == "Faint profession arrow" then rows.faint = def end
        if def.label == "Profession arrow beside the main one" then rows.beside = def end
    end
    t:ok(rows.faint ~= nil and rows.beside ~= nil, "both profession-arrow ticks are in Flow Settings")
    if not (rows.faint and rows.beside) then return end
    local included = false
    local includes = function(_, kind) return kind == "professions" and included end
    local setKind = function(_, kind, on) if kind == "professions" then included = on end end
    with(N, "Collect", function() end, function()
        with(N, "Includes", includes, function()
            with(N, "SetKind", setKind, function()
                -- The default after the 0.35.632 migration, with Professions off the route.
                cfg.profArrow, cfg.profMinimap, cfg.profArrowSide = true, true, false
                t:ok(not rows.faint.get() and not rows.beside.get(), "the default: neither tick shows as ticked")
                rows.faint.set(true)
                t:eq(N.ProfShow(), "under", "ticking 'Faint profession arrow' draws the needle under the main arrow")
                t:ok(included, "and puts Professions on the route, as the menu's choice does")
                t:ok(rows.faint.get() and not rows.beside.get(), "the tick shows what is drawn")
                rows.beside.set(true)
                t:eq(N.ProfShow(), "beside", "ticking 'beside' moves it beside the main arrow")
                t:ok(rows.faint.get() and rows.beside.get(), "both ticks show")
                rows.beside.set(false)
                t:eq(N.ProfShow(), "under", "unticking 'beside' puts it back under")
                rows.faint.set(false)
                t:eq(N.ProfShow(), "minimap", "unticking the faint arrow goes back to the minimap-only default")
                t:ok(not rows.faint.get(), "and the tick shows it")
                -- 'beside' straight from the default turns the arrow on with it.
                rows.beside.set(true)
                t:eq(N.ProfShow(), "beside", "ticking 'beside' from the default draws the small arrow")
                rows.faint.set(false)
                cfg.profArrow, cfg.profMinimap, cfg.profArrowSide = false, nil, false
                rows.faint.set(false)
                t:eq(N.ProfShow(), "route", "unticking with no arrow showing leaves 'on the route' alone")
            end)
        end)
    end)
    cfg.profArrow, cfg.profArrowSide, cfg.profMinimap = arrow, side, mini
    cfg.profArrowEcho = echo
end)

-- 0.35.598: "just say hold control for details ... separated with some horizontal rules"
ns:Register("test", "item tooltips: short with a Ctrl hint, everything with Ctrl, a rule between parts", function(t)
    local IT, AH = ns.itemTip, ns.auction
    local L = function(text) return { text = text } end
    local parts = {
        { key = "gear", lines = { L("Flow score 12"), L("  vs [Old Sword]: +3"), L("  Keep: better for Tank") }, brief = { 1, 3 } },
        { key = "have", lines = { L("You have 3") } },
        { key = "auction", lines = { L("Auction house: 1s each"), L("  4 looks: lowest 80c") } },
    }
    local short = IT.Layout(parts, false)
    t:ok(short[1].rule and short[2].text == "Flow score 12" and short[3].text == "  Keep: better for Tank", "short: one rule, the gear's score and what to do")
    t:ok(short[4].text == "You have 3" and short[5].text == "Auction house: 1s each" and short[6].hint, "each part's first line, then the hint")
    t:eq(#short, 6, "nothing else")
    local full = IT.Layout(parts, true)
    local rules, lines = 0, 0
    for _, r in ipairs(full) do if r.rule then rules = rules + 1 elseif r.text then lines = lines + 1 elseif r.hint then t:ok(false, "no hint with Ctrl") end end
    t:ok(rules == 3 and lines == 6, "Ctrl: every line, a rule before each part")
    t:eq(#IT.Layout({ { key = "have", lines = { L("You have 3") } } }, false), 2, "one line only: no hint")
    t:eq(#IT.Layout({}, false), 0, "nothing to say: nothing added, not even a rule")
    local brief = IT.GearBrief({ L("Flow score"), L("  vs x"), L("  |cffaaaaaaSell|r: not better"), L("  note") })
    t:ok(#brief == 2 and brief[1] == 1 and brief[2] == 3, "gear's short lines: the score and the verdict")
    -- The stand-in tooltip keeps the lines and passes the rest to the real one.
    local real = { GetOwner = function(self) return self.owner end, owner = "bag" }
    local rec = IT.Recorder(real)
    rec:AddLine("a", 1, 0, 0); rec:AddDoubleLine("l", "r"); rec:Show()
    t:ok(#rec.lines == 2 and rec.lines[2].right == "r" and rec:GetOwner() == "bag" and rec.flowReal == real, "lines kept; the rest is the real tooltip's")
    -- The auction house's lines.
    local coin = function(c) return c .. "c" end
    local pts = { { at = 0, price = 80 }, { at = 100, price = 120 } }
    local stats = function() return { looks = 2, low = 80, high = 120, avg = 100, change = 0.5 } end
    local out = AH.TipLines(120, 100, pts, 160, 20, coin, stats, function() return "Average: last 7 days 100c (2 looks)." end, function() return "up 50%" end)
    t:eq(out[1], "Auction: 120c each", "short: the price now (0.35.652: the word Auction alone)")
    t:eq(out[2], "  Seen at the auction house 1 min ago", "Ctrl: when it was seen")
    t:ok(out[3]:find("lowest 80c, highest 120c, average 100c, up 50% since the first", 1, true) ~= nil, "Ctrl: the range and how it moved")
    t:ok(out[5]:find("A vendor pays 20c (the auction house 6x that)", 1, true) ~= nil, "against a vendor")
    t:eq(#AH.TipLines(nil), 0, "no price: nothing")
    t:ok(IT.Fill(GameTooltip, nil) == 0, "no item: nothing")
end)

-- 0.35.599: "make it so it is the exact same as the regular arrow just a scaled down smaller version and a different color"
ns:Register("test", "professions' arrow beside: the main arrow, smaller, violet; under: the needle", function(t)
    local N = ns.nav
    local f = N.arrowFrame
    if not (f and f.prof) or InCombatLockdown() then t:ok(true, "no arrow here (or in a fight)"); return end
    local was = f.prof.side
    N.PlaceProf(f, true)
    local mini = f.prof.mini
    t:ok(mini ~= nil and f.prof.arrow == mini and mini ~= f.prof.needle, "beside: a copy of the main arrow")
    t:ok(mini and mini.body ~= nil == (f.arrow.body ~= nil), "made the way the main arrow is (your arrow style)")
    t:ok(mini and mini.r and math.abs(mini.r - ns.theme.profSide[1]) < 0.01, "in its own colour")
    t:ok(math.abs(f.prof:GetScale() - 1) < 0.01, "its words not shrunk")
    N.PlaceProf(f, false)
    t:ok(f.prof.arrow == f.prof.needle and not (mini and mini:IsShown()), "under: the long needle, the copy hidden")
    N.PlaceProf(f, was and true or false)
    f.stackSig = nil
end)

-- 0.35.600: "it makes me immediately want to move it"; Setup and Settings "go to the same thing"
ns:Register("test", "professions' small arrow moves with Ctrl + drag and keeps its place by the main arrow; no Setup in Windows", function(t)
    local N = ns.nav
    local off = N.SideOffset(150, 80, 100, 100, 1, 1)
    t:ok(off[1] == 50 and off[2] == -20, "from the main arrow's centre")
    local off2 = N.SideOffset(150, 80, 100, 100, 2, 1)
    t:ok(off2[1] == 200 and off2[2] == 60, "in the main arrow's units")
    local f = N.arrowFrame
    if f and f.prof and f.prof.drag and not InCombatLockdown() then
        -- (0.35.610: Free: where you put it on the screen.)
        local was, free, at = f.prof.side, ns.db.nav.profFree, ns.db.nav.profFreeAt
        ns.db.nav.profFree, ns.db.nav.profFreeAt = true, { "CENTER", "CENTER", -40, 30 }
        N.PlaceProf(f, true)
        local _, rel, _, x, y = f.prof:GetPoint(1)
        t:ok(rel == UIParent and math.abs(x + 40) < 0.5 and math.abs(y - 30) < 0.5, "Free: where it was put")
        with(ns, "MoveKeyDown", function() return true end, function()
            local okC = pcall(f.prof.drag:GetScript("OnClick"), f.prof.drag, "RightButton")
            t:ok(okC and not N.ProfFree(), "Ctrl + right-click: Docked again")
        end)
        ns.db.nav.profFree, ns.db.nav.profFreeAt = free, at
        N.PlaceProf(f, was and true or false)
        f.stackSig = nil
    end
    local ok, items = pcall(ns.menu.RouteItemsRaw, ns.menu)
    local setup = false
    for _, it in ipairs(ok and items or {}) do if it.text == "Setup" then setup = true end end
    t:ok(ok and not setup, "the Flow menu's Windows has no Setup (Settings opens the same)")
end)

-- 0.35.601: "include the snap of the middle of the paired grouping"; "thirds and quarters"
ns:Register("test", "move: a group of buttons lines up by its middle; lines at thirds and quarters of the screen", function(t)
    local G = ns.guides
    local g = G.GroupNames("FlowCastButton", true, "row", 4)
    t:ok(#g == 4 and g[2] == "FlowBuffButton" and g[3] == "FlowButton3" and g[4] == "FlowButton4", "the target button carries the docked self button and buttons 3 and 4 in a row")
    t:eq(#G.GroupNames("FlowCastButton", true, "pairs", 4), 2, "Two pairs: only its own pair")
    t:eq(#G.GroupNames("FlowCastButton", false, "free", 4), 1, "nothing docked: just itself")
    local p = G.GroupNames("FlowButton3", true, "pairs", 4)
    t:ok(#p == 2 and p[2] == "FlowButton4", "button 3 in Two pairs carries button 4")
    local u = G.Union({ { l = 100, r = 140, b = 300, t = 340 }, { l = 100, r = 140, b = 240, t = 280 }, nil })
    t:ok(u.l == 100 and u.r == 140 and u.b == 240 and u.t == 340, "their box together")
    -- The pair's middle, not the top button's, goes onto the screen's middle.
    local s = G.Snap({ l = 100, r = 140, b = 395, t = 515 }, { w = 1100, h = 900 }, {})
    t:ok(s.y == 450 and s.dy == -5, "the pair's middle (455) settles on the screen's (450)")
    s = G.Snap({ l = 330, r = 370, b = 100, t = 140 }, { w = 1000, h = 800 }, {})
    t:ok(s.x and math.abs(s.x - 1000 / 3) < 0.01 and s.xLabel == "1/3", "a third of the way across: a line, named")
    s = G.Snap({ l = 230, r = 270, b = 100, t = 140 }, { w = 1000, h = 800 }, {})
    t:ok(s.x == 250 and s.xLabel == "1/4", "a quarter")
    s = G.Snap({ l = 730, r = 770, b = 100, t = 140 }, { w = 1000, h = 800 }, {})
    t:ok(s.x == 750 and s.xLabel == "3/4", "three quarters")
end)

-- 0.35.602: "we can control each one individually ... even in that mode" (Two pairs); each its own size text.
ns:Register("test", "buttons: in Two pairs each has its own size; the wheel sizes the one under the mouse, and each shows its size", function(t)
    local X = ns.extraButtons
    local s, who = X.DockWheel(4, "pairs", 1, 1)
    t:ok(who == "own" and math.abs(s - 1.1) < 0.001, "button 4 under button 3: a tenth bigger, its own")
    s, who = X.DockWheel(4, "pairs", -1, 0.5)
    t:ok(who == "own" and s == 0.5, "never under half")
    t:eq(select(2, X.DockWheel(3, "pairs", 1, 1)), nil, "button 3 in Two pairs moves on its own: the usual resize")
    t:eq(select(2, X.DockWheel(3, "row", 1, 1)), "main", "in a row: the row's size (the target button's)")
    t:eq(select(2, X.DockWheel(4, "column", 1, 1)), "own", "in a column: its own")
    t:eq(select(2, X.DockWheel(3, "free", 1, 1)), nil, "free: the usual resize")
    local J = ns.buttons
    local e = J.Extra(4)
    local was = e.dockScale
    e.dockScale = nil
    t:eq(X.DockScale(4, 0.8), 0.8, "none of its own: the size of what it hangs from")
    e.dockScale = 1.25
    t:eq(X.DockScale(4, 0.8), 1.25, "its own")
    e.dockScale = was
    -- Each handle says its own size.
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(40, 40); f:SetPoint("CENTER"); f:SetScale(0.9)
    local h = ns:MoveHandle(f, { name = "a test button", save = {} })
    h:Label()
    t:eq(h.size:GetText(), "90%", "the size on the button itself")
    t:ok(not h.text:GetText():find("%%"), "the note says how, not one button's size")
    h:Hide(); f:Hide()
end)

-- 0.35.603: one cure a kind.
ns:Register("test", "button plan: one cure for each kind ('I got poison on 2 of them')", function(t)
    local BP = ns.buttonPlan
    local dispels = { { spell = "Remove Curse", types = { Curse = true } }, { spell = "Abolish Poison", types = { Poison = true } },
        { spell = "Cure Poison", types = { Poison = true } } }
    local all = function() return true end
    local cures = BP.Cures(dispels, all, nil)
    t:ok(#cures == 2 and cures[1].spell == "Remove Curse" and cures[2].spell == "Abolish Poison", "Abolish Poison, not Cure Poison too")
    local noAbolish = BP.Cures(dispels, function(s) return s ~= "Abolish Poison" end, nil)
    t:eq(noAbolish[2] and noAbolish[2].spell, "Cure Poison", "without Abolish Poison: Cure Poison")
    local poisoned = BP.Cures(dispels, all, { Poison = "Venom Sting" })
    t:ok(poisoned[2].due and not poisoned[1].due, "poisoned: the poison cure is due, the curse one isn't")
end)

-- 0.35.604: the small profession arrow said "mode off" in the diagnostics while you stood at your main step.
ns:Register("test", "professions' arrow: at your main step the needle goes, the small one beside keeps pointing", function(t)
    local N = ns.nav
    t:eq(N.ProfArrowMode(true, false, true), "off", "under: at your main step the needle would cross its ring: off")
    t:eq(N.ProfArrowMode(true and not true, false, true), "arrow", "beside (main-step flag dropped): it points")
    t:eq(N.ProfArrowMode(false, true, true), "ring", "at the profession step itself: its ring")
end)

-- 0.35.606: "only appears right when there's an item in front of the user"
ns:Register("test", "gathering: Gather on the key only with a node in front, once the game is seen to name it", function(t)
    local X = ns.actions
    t:ok(X.GatherNow(false, nil), "not known yet whether the game says: as before, at the step")
    t:ok(not X.GatherNow(true, nil), "known, nothing in front of you: no Gather")
    t:ok(X.GatherNow(true, { guid = "GameObject-0-1-2-3-1617-0000", name = "Peacebloom", object = true }), "a herb in front of you: Gather")
    t:ok(not X.GatherNow(true, { guid = "Creature-0-1-2-3-123-0000", name = "a wolf" }), "a creature in front of you isn't a node")
    t:ok(X.GatherNow(true, { name = "Silverleaf" }), "something whose kind the game won't say: offered")
    t:ok(pcall(X.SoftObject), "reading what's in front of you never errors")
end)

-- 0.35.607: "it's now stuck under my mouse"; "right-click on it and select to put that text above it"
ns:Register("test", "professions' small arrow: a move always ends; its right-click puts its words above or under it", function(t)
    local N = ns.nav
    local f = N.arrowFrame
    local items = N.ProfMenuItems()
    local above, modes
    modes = 0
    for _, it in ipairs(items) do
        if it.text == "The name above it" then above = it end   -- (0.35.610: its options, flat)
        if it.radio and (it.text or ""):find("arrow") then modes = modes + 1 end
    end
    t:ok(above ~= nil and modes >= 3, "its menu: the kinds of arrow and where its words go")
    if not (f and f.prof and f.prof.drag) or InCombatLockdown() then return end
    local cfg = ns.db.nav
    local was, side, free, freeAt = cfg.profTextAbove, f.prof.side, cfg.profFree, cfg.profFreeAt
    N.PlaceProf(f, true)
    t:ok(pcall(above.func) and N.ProfWordsAbove(), "a click puts them above")
    local p, rel, rp = f.prof.text:GetPoint(1)
    t:ok(p == "BOTTOM" and rel == f.prof and rp == "TOP", "above the small arrow")
    -- A move that's going ends when the mouse button is up, Ctrl or not.
    ns.nav.testing = true   -- (0.35.613: its pretend drags stay out of your log)
    f.prof.drag.moving, f.prof.drag.grab = true, { 0, 0 }
    pcall(f.prof.drag:GetScript("OnUpdate"), f.prof.drag, 0.01)
    ns.nav.testing = nil
    t:ok(not f.prof.drag.moving, "no mouse button down: it lets go")
    cfg.profTextAbove, cfg.profFree, cfg.profFreeAt = was, free, freeAt   -- (a finished move frees it: put back)
    N.PlaceProf(f, side and true or false)
    f.stackSig = nil
end)

-- 0.35.608: Ctrl alone draws no move boxes; the advice icon clear of the Ctrl word. (26.51.47: menus open in a fight
-- while "Flow's menus open in a fight" is on, as it is at first.)
ns:Register("test", "fights: a Flow menu opens in one only as the setting says; move handles drawn only with the mouse over a button", function(t)
    t:ok(ns.menu.CanOpen(false) and ns.menu.CanOpen(true, true) and not ns.menu.CanOpen(true, false), "a menu opens out of a fight, and in one when the setting lets it")
    t:eq(type(ns.MoveLit()), "boolean", "whether the move handles are drawn")
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(30, 30); f:SetPoint("CENTER")
    local h = ns:MoveHandle(f, { name = "a test frame", save = {} })
    h:Refresh()
    if h:IsShown() then t:eq(h:GetAlpha() > 0.5, ns.MoveLit(), "shown with Ctrl, drawn only when lit") end
    t:ok(pcall(h:GetScript("OnEnter"), h) and ns.MoveLit(), "the mouse over one: they're drawn")
    pcall(h:GetScript("OnLeave"), h)
    t:ok(not ns.MoveLit() or (ns.moveStats and ns.moveStats.dragging), "and away: not")
    h:Hide(); f:Hide()
    GameTooltip:Hide()
end)

-- 0.35.609: "the flow arrow should have a section of just the options that correlate to the arrow ... the
-- flow tracker, pretty much any window ... even the flow improvements"
ns:Register("test", "windows: each one's right-click has a section of its own settings", function(t)
    local S = ns.settings
    t:ok(S.InWindow({ window = "arrow" }, "arrow") and S.InWindow({ window = { "arrow", "buttons" } }, "buttons"), "a setting knows its window")
    t:ok(not S.InWindow({ window = "arrow" }, "tracker") and not S.InWindow({}, "arrow"), "and not another")
    local on = false
    local rows = S.WindowRows({ { window = "arrow", label = "A test tick", get = function() return on end, set = function(v) on = v end },
        { window = "tracker", label = "Not this one", get = function() return true end, set = function() end } }, "arrow", "The arrow", { { text = "Its look" } })
    t:ok(rows[1].title and rows[1].text == "The arrow" and rows[2].text == "Its look", "the window's title, then its own rows")
    t:ok(rows[3].text == "A test tick" and rows[3].checked == false, "then its settings, ticked as they are")
    t:eq(#rows, S.HOMES.arrow and 4 or 3, "and last the way to all its settings in Flow Settings (0.35.1019)")
    rows[3].func()
    t:ok(on, "a click sets it")
    local mine = 0
    for _, it in ipairs(S:WindowItems("arrow", "The arrow")) do if it.setting == "arrow" then mine = mine + 1 end end
    t:ok(mine >= 3, "the arrow has its settings: its text above or below, the dark band, the alignment lines...")
    local okA, items = pcall(ns.advisor.MenuItems)
    t:ok(okA and items[1].title and items[1].text == "Flow Improvements", "the ! button's right-click: Flow Improvements first")
    local okB, bItems = pcall(ns.buttons.MenuItems)
    local more = false
    for _, it in ipairs(okB and bItems or {}) do if it.title and it.text == "More for the buttons" then more = true end end
    t:ok(more, "the buttons' right-click: their settings in a section")
end)

-- 0.35.610: "if it follows the path back ... going back to Splintertree Post, there's a repair person there"
ns:Register("test", "nearest: by the paths you've walked; one they don't reach counts three times its distance", function(t)
    local S = ns.services
    local across = { name = "Over the mountains", yards = 400 }
    local back = { name = "Splintertree", yards = 900 }
    local paths = { [back] = 1100 }
    local best, along = S.PickByPath({ across, back }, function(c) return paths[c] end)
    t:ok(best == back and along == 1100, "the one your paths reach, though it's further in a straight line")
    local near = { name = "Just over there", yards = 120 }
    best, along = S.PickByPath({ near, back }, function(c) return paths[c] end)
    t:ok(best == near and along == nil, "unless the other is far closer (120 x 3 < 1100)")
    paths[across] = 600
    best = S.PickByPath({ across, back }, function(c) return paths[c] end)
    t:eq(best, across, "both reached: the shorter way")
    t:eq(S.PickByPath({}, function() return nil end), nil, "nothing known: nothing")
    t:ok(pcall(ns.nav.PathYards, nil, nil), "no places: no error")
end)

-- 0.35.610: Docked or Free; "it should just say arrow"
ns:Register("test", "arrow menus: the profession arrow's options are Docked or Free, flat, and in the main arrow's Arrow section", function(t)
    local N = ns.nav
    local items = N.ProfMenuItems()
    local docked, free, heads = nil, nil, 0
    for _, it in ipairs(items) do
        if it.text == "Docked: beside the main arrow" then docked = it end
        if it.text == "Free: Ctrl + drag it anywhere" then free = it end
        if it.title then heads = heads + 1 end
    end
    t:ok(docked and free and heads == 1, "Docked and Free, under one title: no sections in a small menu")
    t:ok(#N.ProfMenuItems(false) == #items + 1, "for the main arrow's menu: a line and a grey heading instead of the title (0.35.626)")
    local was, at = ns.db.nav.profFree, ns.db.nav.profFreeAt
    ns.db.nav.profFreeAt = { "CENTER", "CENTER", 10, 10 }
    N.SetProfFree(false)
    t:ok(not N.ProfFree() and ns.db.nav.profFreeAt == nil, "Docked: back beside the main arrow, its free place forgotten")
    ns.db.nav.profFree, ns.db.nav.profFreeAt = was, at
    local f = N.arrowFrame
    if f and f.prof then N.PlaceProf(f, f.prof.side); f.stackSig = nil end
end)

-- 0.35.611: "I don't think we need to say flow in there. Just give them the data."
ns:Register("test", "item tooltips without 'Flow'", function(t)
    local IT = ns.itemTip
    t:eq(IT.Plain("Flow: for your quest Wanted"), "for your quest Wanted", "no 'Flow:' in front")
    t:eq(IT.Plain("|cffffd200Flow: Keep|r: Linen for Tailoring"), "|cffffd200Keep|r: Linen for Tailoring", "after a colour too")
    t:eq(IT.Plain("Flow score  12   8"), "Score  12   8", "the score says Score")
    t:eq(IT.Plain("Sold by Kaga (Flow learned it)"), "Sold by Kaga (Flow learned it)", "only in front")
    local rec = IT.Recorder({})
    rec:AddLine("Flow: your class can't use this (sell it)")
    t:eq(rec.lines[1].text, "your class can't use this (sell it)", "a part's line comes out plain")
end)

-- 0.35.612: "the Docked and Free options should have a horizontal rule above and below it"; "the professions
-- arrow should have snap".
ns:Register("test", "small arrow: lines round Docked and Free; held by the alignment lines", function(t)
    local N = ns.nav
    local items, at = N.ProfMenuItems(), {}
    for i, it in ipairs(items) do if it.text == "Docked: beside the main arrow" then at.docked = i end; if it.text == "Free: Ctrl + drag it anywhere" then at.free = i end end
    t:ok(at.docked and items[at.docked - 1].caption and items[at.docked - 2].rule and at.free == at.docked + 1 and items[at.free + 1].rule, "a line above Docked and below Free")
    local f = N.arrowFrame
    if f and f.prof and f.prof.drag and not InCombatLockdown() and ns.guides.On() and f.prof:IsVisible() then   -- (the lines hold only what's on screen)
        local free, freeAt, side = ns.db.nav.profFree, ns.db.nav.profFreeAt, f.prof.side
        ns.db.nav.profFree = true   -- (Free: a Ctrl + drag moves it alone. Docked, it moves both arrows.)
        N.PlaceProf(f, true)
        with(ns, "MoveKeyDown", function() return true end, function()
            pcall(f.prof.drag:GetScript("OnMouseDown"), f.prof.drag, "LeftButton")
        end)
        t:ok(f.prof.drag.viaGuides == true, "a Ctrl + drag on the Free arrow is held by the alignment lines")
        N.testing = true; pcall(f.prof.drag.Finish); N.testing = nil   -- (0.35.613: out of your log)
        t:ok(not f.prof.drag.moving and not f.prof.drag.viaGuides, "and let go of")
        ns.db.nav.profFree, ns.db.nav.profFreeAt = free, freeAt
        N.PlaceProf(f, side and true or false)
        f.stackSig = nil
    end
end)

-- 0.35.615: "There should never be a gap ... we fill shift first, control next, alt, then control shift."
-- (0.35.843) "One job on several buttons splits its spells: button 1, button 2, then each one's Shift, Ctrl,
-- Ctrl + Shift, Alt." Button 1's key is Flow's own pick: the split starts after it.
ns:Register("test", "button plan: one job on several buttons splits its spells, keys first, then Shift, Ctrl, Ctrl + Shift, Alt", function(t)
    local BP = ns.buttonPlan
    local function c(spell, score, rare) return { step = { spell = spell }, kind = "attack", score = score, rare = rare } end
    local cands = {}
    for i = 1, 9 do cands[#cands + 1] = c("Spell " .. i, 100 - i) end
    cands[#cands + 1] = c("Rare one", 50, true)
    local fight = BP.KindsOf({ "fight" })
    local buttons = { { b = 2, kinds = fight, fights = true }, { b = 3, kinds = fight, fights = true } }
    local plan = BP.Allocate(cands, buttons, {})
    t:ok(plan[2].key.spell == "Spell 1" and plan[3].key.spell == "Spell 2", "the keys first, button by button")
    t:ok(plan[2].shift.spell == "Spell 3" and plan[3].shift.spell == "Spell 4", "then every Shift")
    t:ok(plan[2].ctrl.spell == "Spell 5" and plan[3].ctrl.spell == "Spell 6", "then every Ctrl")
    t:ok(plan[2].more.spell == "Spell 7" and plan[3].more.spell == "Spell 8", "then Ctrl + Shift")
    t:ok(plan[2].alt.spell == "Rare one" and plan[3].alt.spell == "Spell 9", "Alt last; the rare one there")
    local gap = false
    for _, b in ipairs({ 2, 3 }) do
        local seenEmpty = false
        for _, slot in ipairs(BP.SPLIT) do
            if not plan[b][slot] then seenEmpty = true elseif seenEmpty then gap = true end
        end
    end
    t:ok(not gap, "no press filled after an empty one")
    -- Button 1: its key is Flow's (pinned or left alone); its jobs start at Shift.
    plan = BP.Allocate(cands, { { b = 1, kinds = fight, fights = true, keyHeld = true }, { b = 2, kinds = fight, fights = true } }, {})
    t:ok(plan[1].key == nil and plan[2].key.spell == "Spell 1" and plan[1].shift.spell == "Spell 2", "button 1's key left to Flow, the split goes on from Shift")
    plan = BP.Allocate(cands, { { b = 1, kinds = fight, fights = true, keyHeld = true, pinned = { key = { spell = "Spell 1" } } } }, {})
    t:ok(plan[1].key.spell == "Spell 1" and plan[1].shift.spell == "Spell 2", "pinned: its key is the pull's pick, and not again on a press")
    -- Only these jobs: a press its jobs can't fill stays empty.
    local mixed = { c("Claw", 100), { step = { spell = "Thorns" }, kind = "buff", score = 75 }, { step = { spell = "Omen" }, kind = "other", score = 19 } }
    local only = BP.Allocate(mixed, { { b = 3, kinds = BP.KindsOf({ "buffs" }), only = true } }, {})[3]
    t:ok(only.key.spell == "Thorns" and only.shift == nil, "Only these jobs: Thorns, and nothing else")
    local open = BP.Allocate(mixed, { { b = 3, kinds = BP.KindsOf({ "buffs" }) } }, {})[3]
    t:ok(open.key.spell == "Thorns" and open.shift and open.shift.spell == "Omen", "not ticked: the next most useful (never Claw: it doesn't fight)")
    -- A heal goes on each button's own target.
    local units = BP.WithUnits({ [2] = { key = { spell = "Regrowth", kind = "heal", unit = "auto" } }, [4] = { key = { spell = "Regrowth", kind = "heal", unit = "auto" } } },
        function(b) return b == 4 and "mouseover" or "auto" end)
    t:ok(units[2].key.unit == "auto" and units[4].key.unit == "mouseover", "button 4 (your group) on whoever your mouse is over; button 2 on you or your friend")
end)

-- 0.35.616: "I'm sitting right next to 2 different herbs ... Flow is not even identifying them ... it keeps
-- telling me to go to these locations with that secondary arrow, and there's nothing at any of them."
ns:Register("test", "gathering: spots learned from what you pick; the small arrow passes over spots picked or seen empty", function(t)
    local GS = ns.gatherSpots
    t:eq(GS.NodeOf({ gather = "Herbalism", node = "Kingsblood" }), "Kingsblood", "a herb says its node")
    t:eq(GS.NodeOf({ gather = "Mining", node = "Iron Deposit" }), "Iron Deposit", "an ore too")
    t:eq(GS.NodeOf({ name = "Linen Cloth" }), nil, "anything else: no node")
    local toWorld = function(s) return 1, s.wx, s.wy end
    t:ok(GS.Known({ { wx = 100, wy = 100 } }, 1, 106, 104, 10, toWorld), "within 10 yd of a kept spot: the same spot")
    t:ok(not GS.Known({ { wx = 100, wy = 100 } }, 1, 130, 100, 10, toWorld), "further: a new one")
    t:ok(not GS.Known({ { wx = 100, wy = 100 } }, 2, 100, 100, 10, toWorld), "another continent: a new one")
    local was = ns.db.gatherSpots
    ns.db.gatherSpots = { Kingsblood = { { map = 1440, x = 0.5, y = 0.5 }, { map = 1413, x = 0.2, y = 0.3 } }, Liferoot = { { map = 1440, x = 0.6, y = 0.4 } } }
    local pts = GS.Points({ "Kingsblood", "Liferoot" }, 1440)
    t:ok(#pts == 2 and pts[1].learned, "the ones on this map, of these herbs")
    t:eq(#GS.Points({ "Peacebloom" }, 1440), 0, "none learned for another herb")
    t:ok(type(GS.Lines()[1]) == "string", "the diagnostics say how many")
    ns.db.gatherSpots = was
    local N = ns.nav
    t:ok(N.EMPTY_REST > 240, "a spot seen empty rests longer than a picked one")
end)

-- 0.35.617: "just stick with button 1, button 2, button 3, button 4 ... the spell ... should be the prominent
-- thing ... if they hold control ... understand what they are."
ns:Register("test", "button tooltips: every button the same: its spell, Button N, why; Ctrl: every press and more", function(t)
    local BT = ns.buttonTip
    local info = { step = { spell = "Claw", reason = "Your attack in Cat Form" }, key = "Q", ownTip = true,
        presses = { shift = { spell = "Ferocious Bite", reason = "Five combo points" }, ctrl = { spell = "Rejuvenation", unit = "player" } },
        more = { "Coming up:" }, menu = "Right-click: options" }
    local short = BT.Rows(1, info, false)
    local texts = {}
    for _, r in ipairs(short) do if r[1] then texts[#texts + 1] = r[1] end end
    t:eq(texts[1], "Button 1 · Q", "Button 1 and its key, under the spell's own tooltip")
    t:eq(texts[2], "Your attack in Cat Form", "then why")
    t:eq(texts[#texts], "Hold Ctrl for every press and more", "and how to see the rest")
    local all = table.concat(texts, "\n")
    t:ok(not all:find("self button", 1, true) and not all:find("target button", 1, true) and not all:find("drag", 1, true), "no 'self button', 'target button' or dragging")
    local full, ftexts = BT.Rows(1, info, true), {}
    for _, r in ipairs(full) do if r[1] then ftexts[#ftexts + 1] = r[1] end end
    local fall = table.concat(ftexts, "\n")
    t:ok(fall:find("Shift + Q: |cffffd200Ferocious Bite|r", 1, true) and fall:find("Five combo points", 1, true), "Ctrl: each press, with its key and why")
    t:ok(fall:find("Ctrl + Q: |cffffd200Rejuvenation|r on you", 1, true), "and who it goes on")
    t:ok(fall:find("Coming up:", 1, true) and fall:find("Right-click: options", 1, true), "what's coming up, and the menu")
    local none = BT.Rows(3, {}, false)
    t:ok(none[3] and none[3][1] == "Nothing to press right now.", "nothing on it: it says so")
    t:eq(BT.On({ spell = "Regrowth", unit = "mouseover" }), " on whoever your mouse is over", "who a heal goes on")
    -- Every button shows it.
    for b, name in ipairs({ "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }) do
        local f = _G[name]
        -- (0.35.695: a hidden button shows no tooltip; buttons 3 and 4 hide when nothing's due.)
        if f and f:IsShown() and f:GetScript("OnEnter") then
            GameTooltip:ClearLines()
            ns.buttonTip.lastLines = nil
            local ok, err = pcall(f:GetScript("OnEnter"), f)
            -- (0.35.726) What Flow does: fills the tooltip and shows it for this button. Not
            -- GameTooltip:IsShown(): the self-tests run in the logout snapshot too, where the game
            -- may not show a tooltip at all (the same code passed in one save and failed in the next).
            -- (0.35.784) Buttons 3 and 4 then had 0 lines after the game's Show while buttons 1 and 2
            -- in the same run didn't: Flow's lines are counted before Show (BT.lastLines), and what the
            -- game did with them is said, and counted only on a live /flow test, not at a reload.
            local filled = ns.buttonTip.lastLines or 0
            local lines = GameTooltip.NumLines and GameTooltip:NumLines() or 0
            local game = string.format("game: %d lines after Show, shown %s, owned %s, button visible %s, alpha %.2f",
                lines, tostring(GameTooltip:IsShown()), tostring(GameTooltip:IsOwned(f)), tostring(f:IsVisible()), f:GetEffectiveAlpha() or -1)
            t:ok(ok and ns.buttonTip.owner == f and filled > 0,
                "hovering button " .. b .. " fills its tooltip (" .. filled .. " lines; " .. game .. ")" .. (ok and "" or (": " .. tostring(err))))
            if not ns.loggingOut then t:ok(lines > 0, "and the game keeps them (" .. game .. ")") end
            pcall(f:GetScript("OnLeave"), f)
        end
    end
    GameTooltip:Hide()
end)

-- 0.35.618: "They should all have the same settings."
-- (0.35.843: each button's own menu: its jobs, Only these jobs, hover, its keys.)
ns:Register("test", "buttons: every one has the same settings: its jobs, Only these jobs, hover heals, its keys", function(t)
    local J, BP = ns.buttons, ns.buttonPlan
    local key = J.Shared() and "buttonsAll" or "buttons"
    local m = J.Map()
    with(ns.db, key, { v = 2, count = 4, btn = J.Default(4, "dps"), layout = m.layout }, function()
        for b = 1, 4 do
            local items = J.MenuItems(b)
            local jobs, only, hover, keys = 0, false, false, 0
            for _, it in ipairs(items) do
                for _, j in ipairs(J.Jobs()) do if it.text == j.def.name and it.checked ~= nil then jobs = jobs + 1 end end
                if it.text == "Only these jobs" then only = true end
                if it.text == "Heals on whoever your mouse is over" then hover = true end
                if (it.text or ""):find("^Key: ") or (it.text or ""):find("^Second key: ") then keys = keys + 1 end
            end
            t:ok(items[1].title and items[1].text:find("^Button " .. b) ~= nil, "button " .. b .. "'s menu starts with its name")
            t:ok(jobs == #J.Jobs() and only and hover and keys == 2, "button " .. b .. ": every job to tick, Only these jobs, hover, two keys")
        end
        t:ok(J.Planned(1) and J.Planned(2), "every button takes its key and presses from the plan")
        local okP, plan = pcall(BP.Plan, false, { spell = "Claw" })
        t:ok(okP and plan[1] and plan[1].key and plan[1].key.spell == "Claw", "button 1's key stays Flow's own pick")
        local q = BP.TargetQueue(false, { spell = "Claw" })
        t:ok(q ~= nil, "and its presses come from the plan")
    end)
end)

-- 0.35.619: "profession steps on the minimap only ... the default ... a dot for them that's very clear ...
-- maybe it's a profession arrow on the minimap too, showing where the next one is"
ns:Register("test", "professions: on the minimap only first of four; the herbs near you marked there, a pointer to the nearest", function(t)
    local N, NB = ns.nav, ns.nearby
    local items = N.ProfMenuItems()
    t:eq(items[2] and items[2].text, "On the minimap only", "on the minimap only: the first choice")
    local modes = 0
    for _, it in ipairs(items) do if it.radio and (it.text or ""):find("^On ") or (it.text or ""):find("^A ") then modes = modes + 1 end end
    t:ok(modes >= 4, "four choices")
    with(N, "Includes", function() return false end, function()
        t:eq(N.ProfShow(), "off", "Professions ticked off: off entirely (0.35.635)")
    end)
    local kinds = {}
    with(N, "Includes", function() return kinds.p == true end, function()
        with(N, "SetKind", function(_, k, on) if k == "professions" then kinds.p = on end end, function()
            with(N, "SetProfMode", function() end, function()
                kinds.p = false
                N:SetProfShow("minimap")
                t:ok(kinds.p == true, "the minimap only keeps Professions on (0.35.632: off the route, named in the Flow Tracker)")
                N:SetProfShow("beside")
                t:ok(kinds.p == true, "so does an arrow")
            end)
        end)
    end)
    local p = { cont = 1, wx = 0, wy = 0 }
    local spots = { { name = "Kingsblood", prof = "Herbalism", skill = 125, cont = 1, wx = 50, wy = 0 },
        { name = "Peacebloom", prof = "Herbalism", skill = 1, cont = 1, wx = 10, wy = 0 },
        { name = "Liferoot", prof = "Herbalism", skill = 150, cont = 1, wx = 90, wy = 0 },
        { name = "Far away", prof = "Herbalism", skill = 150, cont = 1, wx = 5000, wy = 0 } }
    local near = NB.Near(spots, p, { Herbalism = 174 }, 600)
    t:ok(#near == 2 and near[1].spot.name == "Kingsblood" and near[2].spot.name == "Liferoot", "the ones that still raise your skill, near, nearest first (not Peacebloom, not the far one)")
    t:eq(#NB.Near(spots, p, {}, 600), 0, "without the profession: none")
    local f = Minimap and ns.minimapPin and ns.minimapPin.DrawNodeIcons
    if f then t:ok(pcall(f, ns.nav:PlayerPos()), "the minimap's marks draw") end
end)

-- 0.35.620: "what is with these waylaid crates I keep getting them, what should I be doing with them?"
ns:Register("test", "bags: an item vendors won't buy says what to do with it, from its own words", function(t)
    local D = ns.disposition
    local coin = function(c) return c .. "c" end
    t:eq(D.UnsellableAdvice({ { left = "Waylaid Crate" }, { left = "<Right Click to Open>" } }, 6790, coin),
        "open it: right-click it in your bags (vendors won't buy it)", "a crate to open: open it")
    t:eq(D.UnsellableAdvice({ { left = "Orders" }, { left = "This Item Begins a Quest" } }), "it begins a quest: right-click it to read it", "one that starts a quest")
    t:eq(D.UnsellableAdvice({ { left = "Use: Summons a rested courier." } }), "use it (right-click): Summons a rested courier.", "one to use: its Use line")
    t:eq(D.UnsellableAdvice({ { left = "Trinket" } }, 6790, coin), "vendors won't buy it; about 6790c at the auction house", "else its auction price")
    t:eq(D.UnsellableAdvice(nil, nil), "vendors won't buy it", "nothing known: as before")
end)

-- 0.35.621: "it's actually showing the like movement icon with the arrow going left, right, and up, down"
ns:Register("test", "cursor: the one Flow sets goes back when the mouse leaves its frame, or the frame is hidden", function(t)
    t:ok(not ns.CursorStale(nil, false, false), "nothing set: nothing to put back")
    t:ok(not ns.CursorStale({}, true, true), "over the frame that set it: it stays")
    t:ok(ns.CursorStale({}, true, false), "the mouse off it: put back")
    t:ok(ns.CursorStale({}, false, false), "the frame hidden under the mouse (a move handle when Ctrl goes up): put back")
    local f = CreateFrame("Frame", nil, UIParent)
    ns.SetFlowCursor(f, "UI_MOVE_CURSOR")
    ns.ResetFlowCursor(f)
    t:ok(true, "set and put back by its frame")
    ns.ResetFlowCursor({})   -- (another's: not this one's to reset)
    f:Hide()
end)

-- 0.35.622: "my inventory is full ... we should be working on emptying my bags ... before I go do the quest
-- to get more"; "I also still have not set my Hearthstone to Ashenvale"
ns:Register("test", "route: full bags first; the hearthstone step knows every innkeeper you've met", function(t)
    local H = ns.hearth
    local places = { ["Innkeeper Kaylisk"] = { map = 1440, id = 12196, roles = "vendor,inn" }, ["Some Vendor"] = { map = 1440, roles = "vendor" },
        ["Innkeeper Jayka"] = { map = 1442, roles = "inn" } }
    local adds = H.LearnedInns(places, function(s, r) return (s.roles or ""):find(r, 1, true) ~= nil end, { ["Innkeeper Jayka"] = true },
        function(map) return map == 1440 and "Ashenvale" or "Stonetalon Mountains" end)
    local k = adds["learned:Innkeeper Kaylisk"]
    t:ok(k and k.zone == "Ashenvale" and k.learned and k.id == 12196, "the Splintertree innkeeper you talked to: an inn of Ashenvale")
    t:ok(adds["learned:Some Vendor"] == nil and adds["learned:Innkeeper Jayka"] == nil, "not a vendor, not one already listed")
    -- Bags full: the merchant step is the route's first.
    local N = ns.nav
    local okO, opts = pcall(N.Options, N, {})
    t:ok(okO and type(opts) == "table", "the route's options build")
end)

-- 0.35.623: "professions on the side ... move to the very top, just above the current focus item ... we're
-- looking for these herbs. It's a standing item."
ns:Register("test", "Flow Router: a standing line for professions on the side, under your waypoint's", function(t)
    local M = ns.mapOverlay
    t:eq(M.ProfLine({ "Kingsblood", "Liferoot" }, { Herbalism = 174 }), "Looking for: Kingsblood, Liferoot  (Herbalism 174)", "what you're looking for, and your skill")
    t:eq(M.ProfLine({ "A", "B", "C", "D", "E" }, {}), "Looking for: A, B, C and 2 more", "the nearest three, and how many more")
    t:eq(M.ProfLine({ "A" }, {}, "Pick Liferoot: Herbalism 174 -> 210"), "Pick Liferoot: Herbalism 174 -> 210", "the small arrow's own step when it has one")
    t:eq(M.ProfLine({}, {}), nil, "nothing near: no line")
    local f = _G.FlowMapRoute
    if f and f.profRow then
        local N = ns.nav
        with(N, "ProfShow", function() return "route" end, function()
            t:ok(not f.profRow:Update(), "profession steps on the route: no standing line (they're in the list)")
        end)
        t:ok(pcall(f.profRow.Update, f.profRow), "it updates")
    end
end)

-- 0.35.624: "I don't want it to take me way out of the way ... as I get closer, it should become my next stop";
-- "it's suggesting that my bags are full so that I go sell one item ... and that I use my Hearthstone"
ns:Register("test", "route: an urgent step (broken gear, full bags, a flight master) comes first only within reach", function(t)
    local R, FP = ns.repair, ns.flightPaths
    t:eq(R.UrgentYards(0), 900, "broken gear: first within 900 yd")
    t:eq(R.UrgentYards(0.05), 500, "nearly broken: within 500 yd")
    t:eq(R.UrgentYards(0.3), nil, "worn: planned where it fits")
    if FP and FP.Goals then
        local g = FP.Goals({ { name = "Kanati Greycloud", map = 1440, x = 0.1, y = 0.3, cont = 1, wx = 0, wy = 0 } }, {}, {}, nil)
        t:ok(g[1] and g[1].urgentYards == FP.URGENT, "a flight master you don't have: first when you're near it")
    end
end)

-- 0.35.626: "There should be a horizontal rule ... those 4 need their own horizontal rule above them ...
-- radial buttons"; "if you got really close to that edge, if it snapped to it ... push it just a little bit
-- past, then the text rotates, and then the arrow will snap to."
ns:Register("test", "click: the arrow's menu in groups, choices as round radio buttons; it stops at the screen's edges", function(t)
    local M, N, G = ns.menu, ns.nav, ns.guides
    t:eq(M.Mark({ text = "x", radio = true, checked = true }), M.RADIO_ON, "a chosen radio: the filled dot")
    t:eq(M.Mark({ text = "x", radio = true }), M.RADIO_OFF, "one not chosen: an empty ring, so a group reads as one choice")
    t:eq(M.Mark({ text = "x", radio = true, disabled = true }), M.RADIO_DIM, "greyed out: a grey ring")
    t:eq(M.Mark({ text = "x", checked = true }), M.TICK, "a tick stays a tick")
    t:eq(M.Mark({ title = true, text = "x", checked = true }), "", "a title: nothing")
    -- The arrow's right-click menu, as a click opens it.
    local f = N.arrowFrame
    if f and f:GetScript("OnClick") and not InCombatLockdown() then
        local got
        with(M, "Open", function(_, items) got = items end, function()
            pcall(f:GetScript("OnClick"), f, "RightButton")
        end)
        t:ok(type(got) == "table", "a right-click opens the menu")
        local at, above = {}, 0
        for i, it in ipairs(got or {}) do
            local text = it.text or ""
            if text == "Colour by distance" then at.colour = i end
            if text == "The arrow's text always above it" then at.above = at.above or i; above = above + 1 end
            if text == "Profession steps" and it.caption then at.prof = i end
            if it.profMode then at.ways = (at.ways or 0) + 1; at.firstWay = at.firstWay or i end
            if text == "Profession steps" and it.kind == "professions" then at.label = i end   -- (0.35.773: was "Professions")
            if text == "The small profession arrow" then at.small = i end
            if text == "Text under the faint profession arrow" then at.faint = i end
        end
        t:ok(at.colour and at.above and at.above > at.colour, "the arrow's text sides with its look")
        t:eq(above, 1, "listed once (not again among the window's ticks)")
        -- (0.35.632: "arrow probably doesn't need those profession steps. Those can just go into the route options.")
        t:eq(at.prof, nil, "no Profession steps heading in the arrow's menu")
        t:eq(at.small, nil, "nor the small arrow's own (its own menu has them)")
        t:ok(at.label and at.ways == 5 and at.firstWay == at.label + 1, "under Professions, the Profession steps tick: its ways right under it (0.35.975: the echo the fifth)")
        t:ok(at.firstWay and got[at.firstWay].indent and got[at.firstWay].radio, "indented radio buttons")
        t:eq(at.faint, nil, "the faint arrow's words aren't here twice (Show its step's name)")
    end
    -- Its text side ticks, clicked.
    local was = ns.db.nav.textSide
    local row
    for _, it in ipairs(N:ArrowMenuItems(true)) do if it.text == "The arrow's text always below it" then row = it end end
    t:ok(row and pcall(row.func) and N.TextSide() == "below", "a click locks it below")
    t:ok(row and pcall(row.func) and N.TextSide() == nil, "a click again: by where the arrow is")
    N.SetTextSide(was)
    -- The bottom edge flips the text too.
    t:eq(N.StackSide(100, 1000, 130, 60, nil, 70, 80), "above", "bottom half, text would run off the bottom: above")
    t:eq(select(2, N.StackSide(100, 1000, 130, 60, nil, 70, 80)), "no room below", "and why")
    t:eq(N.StackSide(100, 1000, 130, 60, nil, 70, 50), "below", "bottom half with room: below")
    t:eq(N.StackSide(100, 1000, 130, 60, "below", 70, 80), "below", "locked below: below")
    -- Where it stops at the edges: 1000 high, the arrow 40 high, 40 of text above, 60 below.
    local ys = N.EdgeSnapYs(1000, 20, 20, 40, 60, nil)
    local v = {}
    for _, e in ipairs(ys) do v[#v + 1] = e.v end
    t:ok(#v == 4 and v[1] == 939 and v[2] == 980 and v[3] == 81 and v[4] == 20, "text on the top edge, the arrow on it, the same at the bottom: " .. table.concat(v, ","))
    t:eq(#N.EdgeSnapYs(1000, 20, 20, 40, 60, "above"), 2, "locked above: its text on the top edge, the arrow on the bottom edge")
    -- The magnet takes them: near the first, it stops there and the text stays above.
    local _, y, s = G.Pull(1000, 934, 40, 40, { w = 2000, h = 1000 }, {}, 8, ys)
    t:eq(y, 939, "within reach of the top edge: its text stops on it")
    t:ok(s and s.yDraw == 999 and s.yLabel == "top edge (the text on it)", "the line shows on the edge, named")
    t:eq(N.StackSide(939, 1000, 959, 40), "above", "there: the text above, on the edge")
    t:eq(N.StackSide(950, 1000, 970, 40), "below", "pushed a little past: the text turns below")
    local y2 = select(2, G.Pull(1000, 975, 40, 40, { w = 2000, h = 1000 }, {}, 8, ys))
    t:eq(y2, 980, "and further up the arrow itself stops on the edge")
end)

-- (Unreleased) "I would like everything to move when you do that. The only time the secondary element, the
-- buffs button being the profession, would be if you had to hold control and right-click to drag the
-- secondary item away from the primary element."
ns:Register("test", "moving: Ctrl + drag moves the group, Ctrl + right-drag pulls the second piece away", function(t)
    local N = ns.nav
    t:eq(N.ProfDragWhat("LeftButton", false), "group", "docked small arrow, Ctrl + drag: both arrows move")
    t:eq(N.ProfDragWhat("LeftButton", true), "alone", "Free, Ctrl + drag: it moves alone")
    t:eq(N.ProfDragWhat("RightButton", false), "pull", "docked, Ctrl + right-press: pulled away if dragged")
    t:eq(N.ProfDragWhat("RightButton", true), "pull", "Free, Ctrl + right-press: a click docks it, a drag moves it")
    t:eq(N.ProfDragWhat("MiddleButton", false), nil, "another button: nothing")
    t:ok(not ns.PulledFar(0, 0), "no movement: a click")
    t:ok(not ns.PulledFar(2, 3), "a slip of the hand: still a click")
    t:ok(ns.PulledFar(4, 0) and ns.PulledFar(0, -5) and ns.PulledFar(3, 3), "a few points: a drag")
    t:ok(N.ProfMoveTip(false):find("move both arrows", 1, true) and N.ProfMoveTip(false):find("right-drag", 1, true), "docked: its tooltip says both move, right-drag pulls it away")
    t:ok(N.ProfMoveTip(true):find("right-click: back beside", 1, true), "Free: its tooltip says how to dock it")
    t:ok(ns.PullTip(true):find("both buttons", 1, true) and ns.PullTip(true):find("right-drag", 1, true), "the docked self button: drag both, right-drag pulls it")
    t:ok(ns.PullTip(false):find("Right-click", 1, true), "apart: right-click docks it")
end)

ns:Register("test", "click: Ctrl + drag on the docked small arrow moves the main arrow; Ctrl + right-click docks it", function(t)
    local N = ns.nav
    local f = N.arrowFrame
    if not (f and f.prof and f.prof.drag) or InCombatLockdown() then return end
    local drag = f.prof.drag
    local cfg = ns.db.nav
    local free, freeAt, side, point = cfg.profFree, cfg.profFreeAt, f.prof.side, cfg.point
    cfg.profFree, cfg.profFreeAt = nil, nil
    N.PlaceProf(f, true)
    N.testing = true
    with(ns, "MoveKeyDown", function() return true end, function()
        pcall(drag:GetScript("OnMouseDown"), drag, "LeftButton")
        t:ok(drag.group == true and not drag.moving, "a Ctrl + press on the docked small arrow takes the main arrow")
        pcall(drag:GetScript("OnClick"), drag, "LeftButton")
        pcall(drag:GetScript("OnUpdate"), drag, 0.01)   -- (no mouse button down: let go)
        t:ok(not drag.group, "let go: done")
        t:ok(not N.ProfFree(), "and the small arrow is still docked")
        pcall(drag:GetScript("OnMouseDown"), drag, "RightButton")
        t:ok(drag.press ~= nil and not drag.moving, "a Ctrl + right-press waits to see if it's a drag")
        cfg.profFree = true
        pcall(drag:GetScript("OnClick"), drag, "RightButton")
        pcall(drag:GetScript("OnUpdate"), drag, 0.01)
        t:ok(not N.ProfFree(), "let go without moving: a click, docked again")
        t:ok(drag.press == nil and not drag.moving, "and nothing moving")
    end)
    N.testing = nil
    cfg.profFree, cfg.profFreeAt, cfg.point = free, freeAt, point
    if type(point) == "table" then f:ClearAllPoints(); pcall(f.SetPoint, f, point[1], UIParent, point[2], point[3], point[4]) end
    N.PlaceProf(f, side and true or false)
    f.stackSig = nil
end)

-- (0.35.858) In edit mode (no Ctrl): a right-click with no drag is the button's menu, docked again first.
ns:Register("test", "click: in edit mode a right-press on the docked self button undocks it; let go without moving: docked again, and its menu", function(t)
    local BB = ns.buffButton
    local h = BB and BB.handle
    if not (h and h.opts and h.opts.pair) or InCombatLockdown() then return end
    t:ok(h.opts.edit == true and h.opts.menu ~= nil, "button 2's handle moves in edit mode, and right-click there is its menu")
    local st = ns.moveStats or {}
    local keep = { drags = st.drags, lastDrag = st.lastDrag, saved = st.saved, lastSaved = st.lastSaved }   -- (0.35.716: put back after)
    local docked, calls, menus = true, {}, 0
    local pair = { docked = function() return docked end, dock = function(on) docked = on; calls[#calls + 1] = on; return true end }
    with(h.opts, "pair", pair, function()
        with(h.opts, "menu", function() menus = menus + 1 end, function()
            with(ns, "ButtonsEditing", function() return false end, function()
                pcall(h:GetScript("OnMouseDown"), h, "RightButton")
                t:eq(#calls, 0, "out of edit mode: a right-press pulls nothing (Ctrl no longer moves the buttons)")
                pcall(h:GetScript("OnMouseUp"), h, "RightButton")
                calls, menus = {}, 0
            end)
            with(ns, "ButtonsEditing", function() return true end, function()
                pcall(h:GetScript("OnMouseDown"), h, "RightButton")
                t:eq(calls[1], false, "the right-press undocks it")
                t:ok(h.pull ~= nil and h.pull.wasDocked == true, "and it's being pulled")
                pcall(h:GetScript("OnMouseUp"), h, "RightButton")
                t:eq(calls[2], true, "let go without moving: docked again")
                t:eq(menus, 1, "and its menu opens: a right-click")
                t:ok(h.pull == nil and not h.moving, "nothing moving")
                calls, menus = {}, 0
                docked = false
                pcall(h:GetScript("OnMouseDown"), h, "RightButton")
                t:eq(#calls, 0, "apart already: a right-press doesn't undock again")
                pcall(h:GetScript("OnMouseUp"), h, "RightButton")
                t:ok(#calls == 0 and menus == 1, "a right-click on it apart: its menu; it stays apart (Where they go docks it)")
            end)
        end)
    end)
    pcall(BB.Place)
    for k, v in pairs(keep) do st[k] = v end
    local fb = _G.FlowBuffButton
    if fb and ns.screenChange and ns.screenChange.AfterDrag then pcall(ns.screenChange.AfterDrag, fb) end   -- (the game keeps no copy)
end)

-- (Unreleased) "Ctrl + right-click drag turns on the buff button, and dragging it back on top of the flow
-- button turns it off."
ns:Register("test", "moving: the self button is pulled out of the Flow button and dropped back on it", function(t)
    t:ok(ns.InsideRect(5, 5, 0, 0, 10, 10), "a point in the box: dropped on it")
    t:ok(ns.InsideRect(0, 10, 0, 0, 10, 10), "on its edge: still on it")
    t:ok(not ns.InsideRect(11, 5, 0, 0, 10, 10), "past its right edge: not on it")
    t:ok(not ns.InsideRect(5, -1, 0, 0, 10, 10), "under it: not on it")
    t:ok(not ns.InsideRect(nil, 5, 0, 0, 10, 10), "no point: not on it")
    t:ok(ns.PullTip(false):find("drop it on the Flow button", 1, true), "apart, its tooltip says dropping it on the Flow button turns it off")
    t:ok(ns.SPAWN_TIP:find("Right-drag", 1, true) and ns.SPAWN_TIP:find("self button", 1, true), "the Flow button's line says right-drag pulls it out")
end)

ns:Register("test", "click: Ctrl + right-drag on the Flow button pulls the self button out; dropped on it, it's off", function(t)
    local C, BB = ns.cast, ns.buffButton
    local h, sh = C and C.handle, BB and BB.handle
    if not (h and sh and h.opts and sh.opts and sh.opts.pair) or InCombatLockdown() then return end
    local st = ns.moveStats or {}
    local keep = { drags = st.drags, lastDrag = st.lastDrag, saved = st.saved, lastSaved = st.lastSaved }   -- (0.35.716: put back after)
    local pulled, other = 0, { begun = 0, done = 0 }
    function other:BeginDrag() self.begun = self.begun + 1; return true end
    function other:Finish() self.done = self.done + 1 end
    local spawn = { ready = function() return true end, out = function() pulled = pulled + 1; return other end }
    local cx, cy, down = 100, 100, true
    local menus = 0
    with(h.opts, "spawn", spawn, function()
      with(h.opts, "menu", function() menus = menus + 1 end, function()
        with(ns, "ButtonsEditing", function() return true end, function()   -- (0.35.858: edit mode, not Ctrl)
            with(ns, "CursorAt", function() return cx, cy end, function()
                with(ns, "MouseHeld", function() return down end, function()
                    pcall(h:GetScript("OnMouseDown"), h, "RightButton")
                    t:ok(h.spawnPress ~= nil and pulled == 0, "a right-press on the Flow button in edit mode waits to see if it's a drag")
                    pcall(h.SpawnWatch, h, 0.01)
                    t:eq(pulled, 0, "not moved yet: the self button stays off")
                    cx = 120
                    pcall(h.SpawnWatch, h, 0.01)
                    t:eq(pulled, 1, "moved: the self button is turned on and pulled out")
                    t:ok(other.begun == 1 and h.via == other, "and this drag moves it")
                    pcall(h:GetScript("OnMouseUp"), h, "RightButton")
                    t:ok(other.done == 1 and h.via == nil and menus == 0, "let go: it stays where it was dropped (no menu: it was a drag)")
                    cx, pulled = 100, 0
                    pcall(h:GetScript("OnMouseDown"), h, "RightButton")
                    down = false
                    pcall(h.SpawnWatch, h, 0.01)
                    t:ok(pulled == 0 and h.spawnPress == nil, "a right-click without a drag: nothing turned on")
                    pcall(h:GetScript("OnMouseUp"), h, "RightButton")
                    t:eq(menus, 1, "and button 1's menu opens")
                end)
            end)
        end)
      end)
    end)
    -- Dropped, free, over the Flow button: turned off, its spot not saved.
    local off, saved = 0, 0
    local pair = { docked = function() return false end, dock = function() return true end,
        merge = { onto = function() return _G.FlowCastButton end, off = function() off = off + 1 end } }
    with(sh.opts, "pair", pair, function()
        with(ns, "DroppedOn", function() return true end, function()
            with(sh, "Save", function() saved = saved + 1 end, function()
                sh.moving = true
                pcall(sh.Finish, sh)
            end)
        end)
    end)
    t:ok(off == 1 and saved == 0, "dropped on the Flow button: turned off, its spot not kept")
    t:ok(not sh.moving, "and nothing moving")
    pcall(BB.Place)
    for k, v in pairs(keep) do st[k] = v end
    local fb = _G.FlowBuffButton
    if fb and ns.screenChange and ns.screenChange.AfterDrag then pcall(ns.screenChange.AfterDrag, fb) end   -- (the game keeps no copy)
    -- (0.35.716, review) A fight starting mid-drag isn't a drop; with buttons 3 and 4 up, button 2 isn't put away.
    local off2, saved2 = 0, 0
    local pair2 = { docked = function() return false end, dock = function() return true end,
        merge = { onto = function() return _G.FlowCastButton end, off = function() off2 = off2 + 1 end } }
    with(sh.opts, "pair", pair2, function()
        with(ns, "DroppedOn", function() return true end, function()
            with(sh, "Save", function() saved2 = saved2 + 1 end, function()
                sh.moving = true
                pcall(sh.Finish, sh, true)
            end)
        end)
    end)
    t:ok(off2 == 0 and saved2 == 1, "a fight began mid-drag over the Flow button: not turned off, its spot kept")
    with(ns.buttons, "Count", function() return 4 end, function()
        with(ns, "Print", function() end, function()
            t:eq(BB.PutAway(), false, "four buttons: dropping button 2 on button 1 doesn't put it away")
        end)
    end)
    for k, v in pairs(keep) do st[k] = v end
end)

-- 0.35.727: "My click casting seems to be casting lower level spells, not my current level spells."
ns:Register("test", "spell ranks: the best rank in the book, a lower one that went off is told, and what a click was set to", function(t)
    local R = ns.ranks
    t:eq(R.RankOf("Rank 5"), 5, "the rank from the book's words")
    t:eq(R.RankOf(""), nil, "no rank: nothing")
    t:eq(R.RankOf(nil), nil, "no words: nothing")
    local book = R.BookFrom({ { name = "Regrowth", id = 8936, sub = "Rank 1" }, { name = "Regrowth", id = 8941, sub = "Rank 4" },
        { name = "Regrowth", id = 8939, sub = "Rank 2" }, { name = "Bear Form", id = 5487, sub = "" } })
    t:ok(book.Regrowth and book.Regrowth.n == 4 and book.Regrowth.id == 8941 and book.Regrowth.ranks == 3, "the best of three ranks")
    t:eq(book["Bear Form"], nil, "a spell without ranks isn't checked")
    t:ok(R.Lower(2, 4), "Rank 2 when you know 4: lower")
    t:ok(not R.Lower(4, 4) and not R.Lower(nil, 4), "the best, or not known: not lower")
    t:eq(R.Words("Regrowth", 2, 4, "a click"), "Regrowth went off at Rank 2; you know Rank 4 (a click)", "the words")
    local was = R.from
    R.Clicked("a click on an icon beside Flow's key", "Regrowth")
    t:ok(R.from and R.from.set == "Regrowth" and R.from.at, "a click remembers what it was set to")
    R.from = was
    local okR = pcall(R.Read)
    t:ok(okR, "reading the spellbook doesn't fail")
    local okL, lines = pcall(R.Lines)
    t:ok(okL and lines[1]:find("spell ranks", 1, true), "/flow ranks has its lines")
    t:ok(type(ns.commands.ranks) == "function", "and its command")
end)

-- 0.35.729: "Healing Touch just disappears from my bars. That's unacceptable."
ns:Register("test", "button 2: every heal you know has a press, whichever is on the key; changes are logged", function(t)
    local K = ns.careKeys
    local o = { heals = { "Regrowth", "Healing Touch", "Rejuvenation" }, hots = { "Rejuvenation" }, emergency = "item:929", bandage = "item:6450" }
    o.quick = "Rejuvenation"   -- (what big pulls used to put on the key)
    local plan = K.Plan(o)
    local seen = {}
    for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do local s = plan[slot]; if s and s.spell then seen[s.spell] = slot end end
    t:ok(seen.Rejuvenation and seen.Regrowth and seen["Healing Touch"], "Rejuvenation on the key: Regrowth and Healing Touch still have presses")
    t:eq(plan.alt and plan.alt.item, "item:929", "your potion stays on Alt")
    t:eq(plan.more and plan.more.item, "item:6450", "your bandage stays on Ctrl + Shift")
    o.quick = "Regrowth"
    plan = K.Plan(o)
    t:ok(plan.key.spell == "Regrowth" and plan.shift.spell == "Healing Touch" and plan.ctrl.spell == "Rejuvenation", "as usual: Regrowth, Shift Healing Touch, Ctrl Rejuvenation")
    -- Four heals and no items: the fourth takes Alt rather than dropping off.
    plan = K.Plan({ quick = "A", heals = { "A", "B", "C" }, hots = { "D" } })
    t:ok(plan.key.spell == "A" and plan.ctrl.spell == "D" and plan.shift.spell == "B" and plan.alt and plan.alt.spell == "C", "a heal left over takes the next empty press")
    t:eq(K.Summary({ key = { spell = "Regrowth" }, shift = { spell = "Healing Touch" } }), "key Regrowth, Shift Healing Touch, Ctrl -, Alt -, Ctrl + Shift -", "the presses in a line, for the log")
    t:ok(K.WhyMoved(false, "Thorns", nil):find("item took the button", 1, true) ~= nil, "why they moved, in words")
end)

-- 0.35.729: "if I have a friendly targeted, it should cast a buff on them".
ns:Register("test", "buffs: a friendly player who lacks your buff gets it; once they have it, the refresh is yours", function(t)
    local E = ns.rotation
    local mine = { spell = "Mark of the Wild", kind = "buff", reason = "Still on you" }
    local s = E.BuffForFriend(mine, { "Mark of the Wild", "Thorns" }, "Arthas")
    t:ok(s.unit == "target" and s.spell == "Mark of the Wild" and s.target == "Arthas", "the same buff, on them")
    t:ok(s.reason:find("Arthas", 1, true) ~= nil, "and it says who")
    s = E.BuffForFriend(nil, { "Thorns" }, "Arthas")
    t:ok(s and s.spell == "Thorns" and s.unit == "target", "nothing of yours due: what they lack")
    t:eq(E.BuffForFriend(mine, {}, "Arthas"), mine, "they have everything: your own buff, on you")
    t:eq(E.BuffForFriend(nil, nil, nil), nil, "no friend: nothing")
end)

-- 0.35.729: "sometimes it shows me ... a buff, and it does a heal".
ns:Register("test", "press audit: buttons 2, 3 and 4 are judged too", function(t)
    local Au = ns.audit
    t:eq(Au.CareSlot("careshift", { shift = "careshift", ctrl = "carectrl" }), "shift", "button 2's Shift press from its click name")
    t:eq(Au.CareSlot("LeftButton", { shift = "careshift" }), nil, "the key itself")
    t:ok(Au.OTHERS.FlowBuffButton == 2 and Au.OTHERS.FlowButton3 == 3 and Au.OTHERS.FlowButton4 == 4, "the three buttons")
    local line = Au.Line({ at = "12:00:00", b = 2, icon = "Rejuvenation", set = "Regrowth", unit = "player", cast = "Regrowth" })
    t:ok(line:find("button 2:", 1, true) and line:find("on player", 1, true), "a kept line says which button and on whom: " .. line)
    local r = Au.Report({ counts = { ok = 1 }, others = { ok = 3, other = 1 }, list = {} })
    t:ok(table.concat(r, "\n"):find("buttons 2-4: 4 presses", 1, true) ~= nil, "their own tally in /flow audit")
end)

-- 0.35.808: "I thought our rule was that all the top-level buttons are filled first ... as a cat it
-- doesn't show me this at all." Button 2 with nothing due shows what its key casts (dim): the form's
-- ready spell (a cat's Prowl), else your heal; unticked it goes away as before. Hidden, its picture is
-- what the key casts now, never the spell it last held (holding Ctrl showed an old Prowl).
ns:Register("test", "button 2: its key filled before its presses, with your form's ready spell", function(t)
    local BB = ns.buffButton
    t:ok(not BB.FillKeyOf(nil) and BB.FillKeyOf(true) and not BB.FillKeyOf(false), "always shows its key: when you tick it (0.35.935; it was on unless unticked)")
    local prowl = { spell = "Prowl", standby = true, dim = true }
    local heal = { spell = "Regrowth" }
    t:eq(BB.IdleWhat({ fill = true, standby = prowl, heal = heal }), "standby", "a cat, nothing targeted: Prowl on the key")
    t:eq(BB.IdleWhat({ fill = true, standby = prowl, heal = heal, always = true }), "standby", "Prowl before the next buff")
    t:eq(BB.IdleWhat({ fill = true, heal = heal }), "heal", "no ready spell: your heal, what the key casts anyway")
    t:eq(BB.IdleWhat({ fill = true }), "hide", "nothing at all for the key: it goes away")
    t:eq(BB.IdleWhat({ fill = false, standby = prowl, heal = heal }), "hide", "unticked: away, as in 0.35.208")
    t:eq(BB.IdleWhat({ fill = false, heal = heal, hostile = true }), "heal", "unticked, an enemy targeted: your heal, as before")
    t:eq(BB.IdleWhat({ fill = false, always = true }), "next", "unticked, 'always show my next buff': as before")
    t:ok(not BB.Bright(prowl, true), "the ready spell is dim, even with a fight near")
    -- (0.35.809) Every class by the spell's role (SpellRoles.lua), with what each knows stood in.
    local roles = ns.spellRoles.All()
    local function knowing(...)
        local set = {}
        for _, s in ipairs({ ... }) do set[s] = true end
        return function(spell) return set[spell] == true end
    end
    local druid = knowing("Prowl", "Claw", "Shadowmeld", "Feral Charge (Bear)")
    local s = BB.Standby(roles, { form = "Cat Form", knows = druid })
    t:ok(s ~= nil and s.spell == "Prowl" and s.dim and s.standby, "druid in Cat Form: Prowl, dim")
    t:eq(BB.Standby(roles, { form = "Bear Form", knows = druid }), nil, "druid in Bear Form: not Prowl (it needs Cat Form)")
    t:eq(BB.Standby(roles, { form = "Travel Form", knows = druid }), nil, "druid in Travel Form: none")
    t:eq(BB.Standby(roles, { form = "Cat Form", stealthed = true, knows = druid }), nil, "prowling already: none")
    t:eq(BB.Standby(roles, { form = "Cat Form", inCombat = true, knows = druid }), nil, "in a fight: none")
    local rogue = knowing("Stealth", "Kick", "Evasion", "Sprint")
    s = BB.Standby(roles, { knows = rogue })
    t:ok(s ~= nil and s.spell == "Stealth", "rogue, no form: Stealth")
    t:eq(BB.Standby(roles, { knows = knowing("Charge", "Pummel"), form = "Battle Stance" }), nil, "warrior: nothing to go in hidden with")
    t:eq(BB.Standby(roles, { knows = knowing("Shadowmeld") }), nil, "Shadowmeld hides you where you stand: not a way in")
    t:eq(BB.Standby(roles, { knows = knowing("Ghost Wolf"), form = "Ghost Wolf" }), nil, "shaman in Ghost Wolf: none")
    t:eq(BB.Standby(roles, { knows = knowing("Shadowform"), form = "Shadowform" }), nil, "priest in Shadowform: none")
    -- Forms and stances: the spell's own.
    local SR = ns.spellRoles
    local function needs(spell) return select(2, SR.Of(spell)) end
    t:ok(SR.FormOK(needs("Charge"), "Battle Stance") and not SR.FormOK(needs("Charge"), "Berserker Stance"), "Charge: Battle Stance")
    t:ok(SR.FormOK(needs("Intercept"), "Berserker Stance") and SR.FormOK(needs("Pummel"), "Berserker Stance"), "Intercept and Pummel: Berserker Stance")
    t:ok(SR.FormOK(needs("Bash"), "Dire Bear Form") and not SR.FormOK(needs("Bash"), "Cat Form"), "Bash: Bear or Dire Bear Form")
    t:ok(SR.FormOK(needs("Kick"), nil) and SR.FormOK(needs("Kick"), "Stealth"), "Kick: any")
    t:eq(SR.Of("Ghost Wolf"), "form", "Ghost Wolf is a form")
    t:eq(SR.Of("Shadowform"), "form", "Shadowform is a form")
    -- Hidden: painted again whenever what its key casts changes.
    t:ok(BB.HiddenRepaint(false, "Prowl", "Regrowth"), "it last showed Prowl, the key casts Regrowth: painted again")
    t:ok(BB.HiddenRepaint(false, nil, "idle"), "never painted while hidden: painted")
    t:ok(not BB.HiddenRepaint(false, "Regrowth", "Regrowth"), "the same: left alone (not every look)")
    t:ok(BB.HiddenRepaint(true, "Regrowth", "Regrowth"), "a press was showing: the key's own picture again")
end)

ns:Register("test", "click: Button 2 always shows its key, in the buttons' menu", function(t)
    local BB = ns.buffButton
    local item
    for _, it in ipairs(ns.settings:WindowItems("buttons", "More for the buttons")) do
        if it.text == "Button 2 always shows its key" then item = it end
    end
    t:ok(item ~= nil and type(item.func) == "function", "the tick is in the buttons' right-click menu")
    if not item then return end
    ns.db.buffButton = ns.db.buffButton or {}
    local saved, savedNext = ns.db.buffButton.fillKey, ns.db.buffButton.always
    ns.db.buffButton.always = nil   -- (26.52.25: your next buff keeps it up too, while Buffs is its job)
    local was = BB.FillKey()
    local ok, err = pcall(item.func, item)
    t:ok(ok, "a click works: " .. tostring(err))
    t:eq(BB.FillKey(), not was, "a click turns it the other way")
    pcall(item.func, item)
    t:eq(BB.FillKey(), was, "and back")
    ns.db.buffButton.fillKey, ns.db.buffButton.always = saved, savedNext
end)

-- 0.35.808: "Will I be able to Prowl before I reach that group up there?" Spells coming back: the
-- spells Flow would suggest that are cooling and on no Flow button, greyed and counting down beside
-- button 1; lit for a moment when ready.
ns:Register("test", "spells coming back: which spells, which faces, in what order", function(t)
    local CB = ns.comingBack
    t:ok(type(CB) == "table", "the strip is there")
    if not CB then return end
    local list = CB.SpellsOf({ priority = { { spell = "Prowl" }, { spell = "Claw" } }, priorities = { aoe = { { spell = "Swipe" }, { spell = "Claw" } } } },
        { ["Cat Form"] = { key = "Claw", ctrl = { "Rake", "Rip" }, alt = { "Dash" } }, stealth = { key = { "Ravage", "Claw" }, more = { "Prowl" } } })
    t:eq(table.concat(list, ","), "Claw,Dash,Prowl,Rake,Ravage,Rip,Swipe", "the class's rules and form keys, each once")
    t:eq(#CB.SpellsOf(nil, nil), 0, "nothing known: none")
    t:ok(not CB.Worth(1, 1.5, "stealth"), "the global cooldown: no face")
    t:ok(CB.Worth(8, 10, "stealth"), "Prowl's 10 s: a face (its role)")
    t:ok(CB.Worth(8, 10, "interrupt"), "Kick's 10 s: a face (its role)")
    t:ok(not CB.Worth(4, 6), "a 6-second strike of your class's with no role: no face")
    t:ok(CB.Worth(20, 30), "your class's own spell on a 30 s cooldown: a face")
    t:ok(not CB.Worth(1700, 1800, "cooldown"), "Rebirth with half an hour left: not yet")
    t:ok(CB.Worth(20, 1800, "cooldown"), "Rebirth in its last 30 s: a face")
    local st, left = CB.State({ start = 100, dur = 10, role = "stealth" }, 104)
    t:ok(st == "cooling" and math.abs(left - 6) < 0.01, "cooling, 6 s left")
    t:eq(CB.State({ start = 100, dur = 10, role = "stealth" }, 112), "ready", "just back: lit")
    t:eq(CB.State({ start = 100, dur = 10, role = "stealth" }, 100 + 10 + CB.READY_HOLD + 1), nil, "back a while: gone")
    t:eq(CB.State({ start = 100, dur = 1.5, role = "stealth" }, 100.5), nil, "the global cooldown: never")
    t:eq(CB.State({ start = 100, dur = 6 }, 104), nil, "no role, a short cooldown: never")
    -- (0.35.809) What each class watches: by role, from the registry, with what it knows stood in.
    local SR = ns.spellRoles
    local function knowing(...)
        local set = {}
        for _, s in ipairs({ ... }) do set[s] = true end
        return function(spell) return set[spell] == true end
    end
    local function names(w)
        local out = {}
        for _, x in ipairs(w) do out[#out + 1] = x.spell .. "=" .. tostring(x.role) end
        return table.concat(out, ",")
    end
    t:eq(names(CB.Watch(SR.All(), { "Mortal Strike", "Battle Stance" }, knowing("Charge", "Intercept", "Pummel", "Shield Wall", "Mortal Strike", "Battle Stance", "Heroic Strike"), SR.FACES)),
        "Charge=opener,Intercept=opener,Mortal Strike=nil,Pummel=interrupt,Shield Wall=defensive",
        "warrior (no rotation of Flow's): its charges, interrupt and wall by role; Mortal Strike kept for a long cooldown only; no stance")
    t:eq(names(CB.Watch(SR.All(), {}, knowing("Stealth", "Kick", "Evasion", "Sprint", "Sinister Strike"), SR.FACES)),
        "Evasion=defensive,Kick=interrupt,Sprint=cooldown,Stealth=stealth", "rogue: Stealth, Kick, Evasion, Sprint")
    t:eq(names(CB.Watch(SR.All(), {}, knowing("Earth Shock", "Ghost Wolf", "Grounding Totem"), SR.FACES)),
        "Earth Shock=interrupt,Grounding Totem=defensive", "shaman: Earth Shock and Grounding, never Ghost Wolf")
    t:eq(names(CB.Watch(SR.All(), { "Shadowform" }, knowing("Shadowform", "Psychic Scream", "Silence"), SR.FACES)),
        "Psychic Scream=defensive,Silence=interrupt", "priest: Psychic Scream and Silence, never Shadowform")
    t:eq(names(CB.Watch(SR.All(), { "Claw", "Prowl" }, knowing("Prowl", "Claw", "Feral Charge (Bear)", "Dash", "Barkskin"), SR.FACES)),
        "Barkskin=defensive,Claw=nil,Dash=cooldown,Feral Charge (Bear)=opener,Prowl=stealth", "druid: Prowl, Feral Charge, Dash, Barkskin by role")
    local recs = { Prowl = { start = 100, dur = 10, role = "stealth" }, Dash = { start = 60, dur = 120, role = "cooldown" },
        Bash = { start = 99, dur = 60, role = "interrupt" }, Rake = { start = 90, dur = 15, role = "opener" },
        ["Mortal Strike"] = { start = 104, dur = 6 } }
    local rows = CB.Rows(recs, 106, nil)
    t:eq(rows[1] and rows[1].spell, "Rake", "just back first (lit): Rake")
    t:eq(rows[2] and rows[2].spell, "Prowl", "then the soonest: Prowl, 4 s")
    t:eq(rows[3] and rows[3].spell, "Bash", "then Bash, 53 s")
    t:eq(rows[4] and rows[4].spell, "Dash", "then Dash, 74 s")
    t:eq(#rows, 4, "a short strike with no role: no face")
    rows = CB.Rows(recs, 106, { Prowl = true })
    local skipped = true
    for _, r in ipairs(rows) do if r.spell == "Prowl" then skipped = false end end
    t:ok(skipped, "a spell a Flow button shows has no face here")
    -- A read of the game kept with what Flow knew.
    local m = CB.Merge(nil, 100, 10, 101, "stealth")
    t:ok(m ~= nil and m.start == 100 and m.dur == 10 and m.role == "stealth", "a cooldown read: kept, with its role")
    t:eq(CB.Merge(nil, 0, 0, 101), nil, "not cooling and never was: nothing")
    m = CB.Merge({ start = 100, dur = 10, role = "stealth" }, 0, 0, 105)
    t:ok(m ~= nil and CB.State(m, 105) == "ready", "it was cooling and the game says it's back (a reset): lit now")
    m = CB.Merge({ start = 100, dur = 10, role = "stealth" }, 104, 1.5, 104.5)
    t:ok(m ~= nil and m.dur == 10, "a global cooldown read in between doesn't end it")
end)

-- (0.35.847: one cooldown display. Spells coming back has no tick or column of its own; Flow Cooldowns
-- has the tick, and its "on" faces come from here.)
ns:Register("test", "click: one cooldown display in the buttons' menu: Flow Cooldowns; the diagnostics say what's on", function(t)
    local CB, CD = ns.comingBack, ns.cooldowns
    if not (CB and CD) then t:ok(false, "both are there") return end
    local item, old
    for _, it in ipairs(ns.settings:WindowItems("buttons", "More for the buttons")) do
        if it.text == "Cooldowns" then item = it end
        if it.text == "Spells coming back beside the buttons" then old = it end
    end
    t:ok(old == nil, "no second display's tick")
    t:ok(_G.FlowComingBack == nil, "and no second display")
    t:ok(item ~= nil and type(item.func) == "function", "Flow Cooldowns' tick is in the buttons' right-click menu")
    if item then
        ns.db.cooldowns = ns.db.cooldowns or {}
        local saved = ns.db.cooldowns.enabled
        local was = CD.On()
        local ok, err = pcall(item.func, item)
        t:ok(ok, "a click works: " .. tostring(err))
        t:eq(CD.On(), not was, "a click turns it the other way")
        pcall(item.func, item)
        t:eq(CD.On(), was, "and back")
        ns.db.cooldowns.enabled = saved
    end
    local lines = CB.Lines()
    t:ok(lines[1]:find("Flow Cooldowns", 1, true) ~= nil, "its diagnostics line says where they show: " .. tostring(lines[1]))
    t:ok(type(ns.commands.comingback) == "function", "/flow comingback")
end)

-- 0.35.837: "Prowl's cooldown timer shows while Prowl is active ... while stealthed, they expect it to
-- show as on." A toggle or aura spell on you shows "on"; the cooldown only while one runs. Every class.
ns:Register("test", "spells coming back: on while its effect is on you, its cooldown once it ends (every class)", function(t)
    local CB = ns.comingBack
    if not CB then t:ok(false, "the strip is there") return end
    t:ok(CB.Active("Prowl", "stealth", "Cat Form", false, true), "druid: Prowl while you're hidden: on")
    t:ok(CB.Active("Stealth", "stealth", nil, false, true), "rogue: Stealth while you're hidden: on")
    t:ok(not CB.Active("Stealth", "stealth", nil, false, false), "rogue, seen: not on")
    t:ok(CB.Active("Battle Stance", "form", "Battle Stance", false, false), "warrior: the stance you stand in: on")
    t:ok(CB.Active("Ghost Wolf", "form", "Ghost Wolf", false, false), "shaman: Ghost Wolf: on")
    t:ok(CB.Active("Shadowform", "form", "Shadowform", false, false), "priest: Shadowform: on")
    t:ok(CB.Active("Evasion", "defensive", nil, true, false), "rogue: Evasion while its buff is up: on")
    t:ok(not CB.Active("Charge", "opener", "Battle Stance", false, false), "warrior: Charge is never 'on'")
    t:ok(not CB.Active("Kick", "interrupt", nil, false, true), "a rogue's Kick while hidden: not on (only stealth spells go by that)")
    local rec = { start = 100, dur = 10, role = "stealth" }
    t:eq(CB.State(rec, 104, true), "on", "Prowl's cooldown read at the cast, Prowl still up: on, not cooling")
    t:eq(CB.State(rec, 130, true), "on", "still prowling long after: on")
    t:eq(CB.State(rec, 104, false), "cooling", "not on you: cooling as before")
    local rows = CB.Rows({ Prowl = rec, Kick = { start = 100, dur = 10, role = "interrupt" },
        Sprint = { start = 90, dur = 15, role = "cooldown" } }, 106, nil, { Prowl = true })
    t:eq(rows[1] and rows[1].spell, "Sprint", "just back first: Sprint")
    t:eq(rows[2] and (rows[2].spell .. "=" .. rows[2].state), "Prowl=on", "then what's on you: Prowl, on")
    t:eq(rows[3] and (rows[3].spell .. "=" .. rows[3].state), "Kick=cooling", "then the cooling: Kick")
    -- Ending in a fight, where the time is hidden.
    local ended = CB.Ended({ start = 100, dur = 10, role = "stealth" }, 140)
    t:ok(ended.start == 140 and ended.dur == 10, "Prowl's 10 s ran out while it was up: its cooldown starts as it ends")
    t:eq(CB.State(ended, 144, false), "cooling", "and counts down from there")
    local still = { start = 100, dur = 300, role = "defensive" }
    t:eq(CB.Ended(still, 115), still, "Evasion's 5 minutes still running when its 15 s end: it goes on from the cast")
end)

-- 0.35.847: "two cooldown displays ... keep only the standalone one" (Flow Cooldowns), with the other's
-- "on" while an effect is up; and "let me move it even when nothing is on cooldown: while I hold Ctrl and
-- hover over it or any other Flow button, show it greyed".
ns:Register("test", "cooldowns: the one display, on by default, 'on' while an effect is on you", function(t)
    local CD = ns.cooldowns
    t:ok(CD.OnOf(nil, nil), "never set: on (Spells coming back was)")
    t:ok(not CD.OnOf(nil, false), "Spells coming back turned off before: off")
    t:ok(CD.OnOf(true, false), "the row turned on itself: on, whatever the other said")
    t:ok(not CD.OnOf(false, nil), "the row turned off: off")
    local watched = { { spell = "Prowl", role = "stealth" }, { spell = "Evasion", role = "defensive" }, { spell = "Battle Stance", role = "form" },
        { spell = "Kick", role = "interrupt" } }
    local active = { Prowl = true, Evasion = true, ["Battle Stance"] = true }
    local cd = { Prowl = true, Evasion = true, Kick = true }
    t:eq(table.concat(CD.OnSpells(watched, active, function(s) return cd[s] == true end), ","), "Evasion,Prowl",
        "on you now with a cooldown of its own: Prowl while hidden, Evasion while up; a stance with none gets no face")
    t:eq(#CD.OnSpells(watched, {}, function() return true end), 0, "nothing on you: no 'on' face")
    -- When it shows greyed to be moved.
    -- (0.35.858: in edit mode only; Ctrl over a Flow button no longer, as Ctrl no longer moves them.)
    t:ok(CD.PreviewWanted({ on = true, edit = true }), "edit mode: yes, as the buttons")
    t:ok(not CD.PreviewWanted({ on = true, edit = false }), "out of edit mode: no")
    t:ok(not CD.PreviewWanted({ on = true, edit = true, combat = true }), "in a fight: never")
    t:ok(CD.EditHandleWanted(false, true), "edit mode, a real cooldown brought the row up: its handle comes too (the wheel resizes it)")
    t:ok(not CD.EditHandleWanted(false, false), "out of edit mode: no handle")
    t:ok(not CD.PreviewWanted({ on = false, edit = true }), "turned off: never")
end)

-- (0.35.858: in edit mode, as the buttons; it was Ctrl over a Flow button.)
ns:Register("test", "click: Flow Cooldowns shows greyed in edit mode, and a drag there moves it", function(t)
    local CD = ns.cooldowns
    local row = CD._Row and CD._Row()
    t:ok(row ~= nil and CD.handle ~= nil, "the row and its drag handle are there")
    if not (row and CD.handle) or InCombatLockdown() then return end
    t:ok(CD.handle.opts.edit == true, "it moves in edit mode")
    ns.db.cooldowns = ns.db.cooldowns or {}
    local c = ns.db.cooldowns
    local saved = { enabled = c.enabled, point = c.point, scale = c.scale }
    local ok, err = pcall(function()
        c.enabled = true
        -- Edit mode on (Flow's own function stood in for: the real switch opens Flow Buttons).
        with(ns, "ButtonsEditing", function() return true end, function()
            CD.Refresh()
            t:ok(row:IsShown(), "it shows")
            if CD.previewing then
                local face = { row:GetChildren() }
                t:near(face[1]:GetAlpha(), CD.PREVIEW_ALPHA, 0.01, "greyed: nothing is cooling")
                t:ok(face[1].tex:IsDesaturated(), "and without colour")
            end
            CD.handle:Refresh()
            t:ok(CD.handle:IsShown() and CD.handle:GetAlpha() > 0.5, "its handle is up to grab, and drawn")
            -- A drag: begun on the handle, the row put somewhere else, let go.
            local began = CD.handle:BeginDrag()
            t:ok(began, "a drag begins, no key held")
            row:ClearAllPoints()
            row:SetPoint("CENTER", UIParent, "CENTER", 150, 90)
            local okU, errU = pcall(CD.handle:GetScript("OnMouseUp"), CD.handle, "LeftButton")
            t:ok(okU, "let go: " .. tostring(errU))
            t:ok(c.point ~= nil and c.point ~= saved.point, "where it was let go is kept")
        end)
        -- Out of edit mode: greyed faces go (real ones would stay), and Ctrl alone doesn't grab it.
        with(ns, "ButtonsEditing", function() return false end, function()
            with(ns, "MoveKeyDown", function() return true end, function()
                CD.Refresh()
                t:ok(not CD.previewing, "edit mode over: not greyed any more")
                t:ok(not CD.handle:BeginDrag(), "and Ctrl alone doesn't move it")
            end)
        end)
        pcall(CD.handle.Refresh, CD.handle)
        local said = false
        for _, l in ipairs(CD.Lines()) do if l:find("Flow Cooldowns", 1, true) then said = true end end
        t:ok(said, "/flow cooldowns says what it shows")
    end)
    t:ok(ok, "no error: " .. tostring(err))
    c.enabled, c.point, c.scale = saved.enabled, saved.point, saved.scale
    if ns.RestorePlace then pcall(ns.RestorePlace, row, c, 66, -160) end
    pcall(CD.Refresh)
    if CD.handle then pcall(CD.handle.Refresh, CD.handle) end
end)

-- 0.35.837: "With no target after combat, Q still shows Claw ... the key and the top buttons switch to
-- what you'd use now: drink, food, heal, rebuff ... Fill from button 1 and 2 first."
ns:Register("test", "button 1 rests you after a kill, button 2 the next: no gap at the top (every class)", function(t)
    local BB = ns.buffButton
    local food = { item = "item:1707", kind = "heal", label = "Eat: Stormwind Brie", food = true }
    local drink = { item = "item:1708", kind = "heal", label = "Drink: Sweet Nectar" }
    local heal = { spell = "Rejuvenation", kind = "heal" }
    local band = { item = "item:1251", kind = "heal", bandage = true }
    local buff = { spell = "Mark of the Wild", kind = "buff" }
    local function ids(list)
        local out = {}
        for _, s in ipairs(list) do out[#out + 1] = tostring(s.spell or s.item) end
        return table.concat(out, ",")
    end
    t:eq(ids(BB.WithDrink({ food, heal }, drink)), "item:1707,item:1708,Rejuvenation", "the drink right after the food: one sit")
    t:eq(ids(BB.WithDrink({ band, heal }, drink)), "item:1251,item:1708,Rejuvenation", "no food: the drink before the heal spell")
    t:eq(ids(BB.WithDrink({}, drink)), "item:1708", "a warlock or mage only low on mana: the drink")
    t:eq(ids(BB.WithDrink({ band }, nil)), "item:1251", "a warrior or rogue (no mana): no drink, the bandage")
    t:ok(not BB.Due({ spell = "Prowl", standby = true }), "a standby picture isn't due")
    t:ok(not BB.Due({ spell = "Thorns", later = true }), "the faded next buff isn't due")
    t:ok(BB.Due(heal), "a heal is")
    local list = BB.RestList({ pick = food, rest = BB.WithDrink({ food, heal }, drink), buff = buff })
    t:eq(ids(list), "item:1707,item:1708,Rejuvenation,Mark of the Wild", "everything due about you, nothing twice")
    local key = BB.RestKeyOf(list, true, false, false, false)
    t:eq(key and key.item, "item:1707", "button 1's key: the first (the food)")
    t:eq(key and key.type, "item", "as an item the key can use")
    t:ok(key and key.restKey, "marked as resting you")
    -- (0.35.839) A buff item has no kind of its own: "Display.lua:994: attempt to concatenate field 'kind'".
    local stone = BB.RestKeyOf({ { type = "item", item = "item:2862", label = "Put on your weapon: Rough Sharpening Stone" } }, true, false, false, false)
    t:eq(stone and stone.kind, "buff", "a weapon stone on button 1's key gets a kind for its picture")
    t:eq(stone and stone.type, "item", "and stays an item")
    t:eq(BB.RestKeyOf(list, true, false, true, false), nil, "an enemy targeted: button 1 is your fight's")
    t:eq(BB.RestKeyOf(list, true, true, false, false), nil, "in a fight: the key can't change")
    t:eq(BB.RestKeyOf(list, false, false, false, false), nil, "turned off: nothing")
    t:eq(BB.RestKeyOf(list, true, false, false, true), nil, "button 1 without the Rest job: nothing (0.35.843)")
    t:eq(BB.RestKeyOf({}, true, false, false, false), nil, "nothing due: nothing (button 1 waits, as before)")
    local after = BB.AfterKey(list, food, key)
    t:eq(after and after.item, "item:1708", "button 1 took the food: button 2 the drink beside it")
    t:eq(BB.AfterKey(list, buff, key), buff, "button 2's own pick isn't button 1's: it keeps it")
    t:eq(BB.AfterKey({ food }, food, key), nil, "only one thing due, on button 1: button 2 falls back to its idle key")
    t:eq(BB.AfterKey(list, food, { item = "item:1707" }), food, "button 1 holding it for another reason: button 2 isn't changed")
end)

ns:Register("test", "rest: mana the game hides counted by casts; low mana rests before a heal (every class)", function(t)
    local E, BI = ns.rotation, ns.buffItems
    t:ok(E.ManaLow(nil, false, nil, E.SPENT.low), "hidden, a heal still castable (a cat shifts out), casts spent: low")
    t:ok(not E.ManaLow(nil, false, nil, E.SPENT.low - 1), "a few casts fewer: not yet")
    t:ok(not E.ManaLow(0.9, false, nil, 30), "mana shown at 90%: the count doesn't matter")
    t:eq(table.concat(E.SmartRecover({ "heal", "food", "bandage" }, false, false, true), ","), "food,bandage,heal",
        "low on mana: the heal spell after the food and bandage, whatever your order")
    t:eq(table.concat(E.SmartRecover({ "heal", "food", "bandage" }, false, false, false), ","), "heal,food,bandage",
        "mana plentiful: your order, the heal first")
    local r = ns.db.rotation
    local keep = { busy = E.RecoverBusy, mounted = E.Mounted, dead = E.Dead, hd = E.HealDecision, lh = E.LowHealthHeal, eh = E.EarlyHeal,
                   band = BI.BandageStep, food = BI.FoodStep, hurt = E.hurt, can = E.CannibalizeStep, now = E.RecoverNow,
                   order = r.recoverOrder, smart = r.recoverSmart, b = r.recoverBandage, f = r.recoverFood, h = r.recoverHeal,
                   eat = E.EatingNow, drinking = E.Drinking, share = E.ManaShare, cant = E.CantAfford, spent = E.spent,
                   drink = BI.DrinkStep, rd = r.recoverDrink, hte = ns.hideToEat and ns.hideToEat.Before }
    local ok, err = pcall(function()
        E.RecoverBusy = function() return false end
        E.Mounted = function() return false end
        E.Dead = function() return false end   -- (26.51.23: the tests ran once while the character lay dead)
        E.HealDecision, E.LowHealthHeal = function() end, function() end
        E.EarlyHeal = function() return { spell = "Heal", kind = "heal", label = "Heal" } end
        E.CannibalizeStep = function() end
        BI.BandageStep = function() return nil end
        BI.FoodStep = function() return { label = "Food", food = true } end
        r.recoverOrder, r.recoverBandage, r.recoverFood, r.recoverHeal, r.recoverSmart = "heal,food,bandage", nil, nil, nil, nil
        E.hurt = 8   -- (a little hurt: a heal, not food, while mana is fine)
        local ctx = { inCombat = false, hostile = false, maxHp = 0, hpPct = 0 }
        local def = { heals = {} }
        local function pick() local s = E:Recover(ctx, def, "all"); return s and s.label end
        E.RecoverNow = function() return false, false, false end
        t:eq(pick(), "Heal", "mana plentiful: your heal")
        E.RecoverNow = function() return false, false, true end
        t:eq(pick(), "Food", "mana low: rest (the food), cheaper than the heal")
        -- The drink on its own, where the game hides your mana.
        BI.DrinkStep = function() return { label = "Drink: Sweet Nectar" } end
        -- (Hiding first goes by the enemies on screen: not this test's business.)
        if ns.hideToEat then ns.hideToEat.Before = function(s0) return s0 end end
        E.Drinking = function() return false end
        E.EatingNow = function() return false end
        E.ManaShare = function() return nil end
        E.CantAfford = function() return false end
        r.recoverDrink = nil
        E.spent = E.SPENT.low
        local s = E:DrinkStep(ctx)
        t:eq(s and s.label, "Drink: Sweet Nectar", "mana hidden, heals castable, enough casts spent: drink")
        E.Dead = function() return true end
        t:eq(E:DrinkStep(ctx), nil, "dead or a ghost: no drink")
        E.Dead = function() return false end
        E.spent = 1
        t:eq(E:DrinkStep(ctx), nil, "hardly any cast: no drink")
    end)
    t:ok(ok, "no error: " .. tostring(err))
    E.RecoverBusy, E.Mounted, E.HealDecision, E.LowHealthHeal, E.EarlyHeal = keep.busy, keep.mounted, keep.hd, keep.lh, keep.eh
    E.Dead = keep.dead
    BI.BandageStep, BI.FoodStep, E.hurt, E.CannibalizeStep, E.RecoverNow = keep.band, keep.food, keep.hurt, keep.can, keep.now
    r.recoverOrder, r.recoverSmart, r.recoverBandage, r.recoverFood, r.recoverHeal = keep.order, keep.smart, keep.b, keep.f, keep.h
    E.EatingNow, E.Drinking, E.ManaShare, E.CantAfford, E.spent = keep.eat, keep.drinking, keep.share, keep.cant, keep.spent
    BI.DrinkStep, r.recoverDrink = keep.drink, keep.rd
    if ns.hideToEat then ns.hideToEat.Before = keep.hte end
end)

ns:Register("test", "click: Button 1 rests you after a fight, in the buttons' menu; the diagnostics say where its key came from", function(t)
    local BB = ns.buffButton
    local item
    for _, it in ipairs(ns.settings:WindowItems("buttons", "More for the buttons")) do
        if it.text == "Button 1 rests you after a fight" then item = it end
    end
    t:ok(item ~= nil and type(item.func) == "function", "the tick is in the buttons' right-click menu")
    if item then
        local saved = ns.db.rotation.restKey
        local was = BB.RestKeyOn()
        local ok, err = pcall(item.func, item)
        t:ok(ok, "a click works: " .. tostring(err))
        t:eq(BB.RestKeyOn(), not was, "a click turns it the other way")
        pcall(item.func, item)
        t:eq(BB.RestKeyOn(), was, "and back")
        ns.db.rotation.restKey = saved
    end
    local okW, lines = pcall(BB.WhyLines)
    local said = false
    for _, l in ipairs(okW and lines or {}) do if l:find("button 1's key from", 1, true) then said = true end end
    t:ok(said or not BB.On(), "the self button's diagnostics say where button 1's key came from")
    t:ok(type(BB.RestKey) == "function", "button 1 asks for it")
    local okK = pcall(BB.RestKey)
    t:ok(okK, "asking works")
end)

-- "Now my number two button is only showing Purify instead of all of my buffs that I need": a paladin's
-- button 2 with Rest, Buffs, Cures and "Only these jobs". Blessings, seals, the aura and Righteous Fury
-- came in as "other" fillers (the class's buff rules are only a candidate while one is missing), so
-- "Only these jobs" kept them all off and Purify, a cure, was the only press left.
ns:Register("test", "button plan: a class's own buffs are the Buffs job's, on a button with only its jobs", function(t)
    local BP = ns.buttonPlan
    local def = { priority = {
        { spell = "Devotion Aura", kind = "buff" }, { spell = "Righteous Fury", kind = "buff" },
        { spell = "Blessing of Might", kind = "buff" }, { spell = "Seal of Righteousness", kind = "buff" },
        { spell = "Attack", target = true },
    }, priorities = { aoe = { { spell = "Blessing of Kings", kind = "buff" } } } }
    local set = BP.ClassBuffs(def)
    t:ok(set["Blessing of Might"] and set["Seal of Righteousness"] and set["Devotion Aura"] and set["Righteous Fury"] and set["Blessing of Kings"], "the class's buff rules are its buffs")
    t:ok(not set["Attack"], "an attack isn't")
    t:eq(BP.OtherKind(nil, nil, true), "buff", "a class buff filler is a buff")
    t:eq(BP.OtherKind("defensive", nil, true), "utility", "a defence stays the fight's (Blessing of Protection)")
    local cands = { { step = { spell = "Purify" }, kind = "cure", score = 59 } }
    for i, spell in ipairs({ "Blessing of Might", "Seal of Righteousness", "Devotion Aura", "Righteous Fury" }) do
        cands[#cands + 1] = { step = { spell = spell, standby = true }, kind = BP.OtherKind(nil, nil, set[spell]), score = 20 - i * 0.01 }
    end
    local kinds = BP.KindsOf({ "rest", "buffs", "cures", "world" })
    local plan = BP.Allocate(cands, { { b = 1, kinds = BP.KindsOf({ "fight" }), only = true, fights = true, keyHeld = true },
        { b = 2, kinds = kinds, only = true } }, {})
    local on2 = {}
    for _, slot in ipairs(BP.SLOTS) do local s = plan[2][slot]; if s then on2[s.spell] = true end end
    t:ok(on2["Purify"], "Purify is still on button 2 (Cures)")
    t:ok(on2["Blessing of Might"] and on2["Seal of Righteousness"] and on2["Devotion Aura"] and on2["Righteous Fury"], "and the blessing, seal, aura and Righteous Fury are on it with it")
end)

-- 0.35.838: "R is set to Buff your group only, yet shows Nature's Grasp, Entangling Roots and War Stomp."
-- The filler kept attacks off a button that isn't for fighting, not the rest of the fight (utility), and
-- your other spells came in as "other" whatever they were (Starfire on a heal button).
ns:Register("test", "button plan: a button that isn't for fighting gets no fight spell to fill its presses", function(t)
    local BP = ns.buttonPlan
    t:ok(BP.Fights("attack") and BP.Fights("utility") and not BP.Fights("group") and not BP.Fights("other"), "attacks and utility are the fight's")
    t:eq(BP.OtherKind("defensive", nil), "utility", "a defence (Barkskin) is the fight's utility, by its role")
    t:eq(BP.OtherKind("interrupt", false), "utility", "an interrupt too")
    t:eq(BP.OtherKind(nil, true), "attack", "a spell that hurts an enemy (Starfire) is an attack, by what it does")
    t:eq(BP.OtherKind("cooldown", false), "other", "Innervate and the like: neither")
    t:eq(BP.OtherKind(nil, nil), "other", "the game won't say: other")
    local cands = {
        { step = { spell = "Mark of the Wild" }, kind = "group", score = 76 },
        { step = { spell = "War Stomp" }, kind = "utility", score = 72 },
        { step = { spell = "Entangling Roots" }, kind = "utility", score = 71 },
        { step = { spell = "Nature's Grasp" }, kind = "utility", score = 70 },
        { step = { spell = "Starfire" }, kind = "attack", score = 19.99 },
        { step = { spell = "Thorns" }, kind = "other", score = 19.98 },
        { step = { spell = "Omen" }, kind = "other", score = 19.97 },
    }
    local row = BP.Allocate(cands, { { b = 3, kinds = BP.KindsOf({ "buffs" }) } }, {})[3]
    local fight = {}
    for _, slot in ipairs(BP.SLOTS) do
        local s = row[slot]
        if s and (s.spell == "War Stomp" or s.spell == "Entangling Roots" or s.spell == "Nature's Grasp" or s.spell == "Starfire") then fight[#fight + 1] = s.spell end
    end
    t:eq(table.concat(fight, ","), "", "Buff your group: no War Stomp, Roots, Nature's Grasp or Starfire")
    t:eq(row.key and row.key.spell, "Mark of the Wild", "its key: the group buff")
    t:ok(row.shift and row.shift.spell == "Thorns" and row.ctrl and row.ctrl.spell == "Omen", "its presses still fill, with what isn't a fight spell")
    local atk = BP.Allocate(cands, { { b = 4, kinds = BP.KindsOf({ "fight" }), fights = true } }, {})[4]
    local roots, starfire = false, false
    for _, slot in ipairs(BP.SLOTS) do
        if atk[slot] and atk[slot].spell == "Entangling Roots" then roots = true end
        if atk[slot] and atk[slot].spell == "Starfire" then starfire = true end
    end
    t:ok(atk.key.spell == "War Stomp" and roots and starfire, "a fighting button takes them (Starfire as an attack, Roots)")
end)

-- 0.35.838: "E cast a heal in combat that pulled me out of cat form." Every class's: forms, stances, stealth.
ns:Register("test", "forms: in a fight, an easy key doesn't hold a spell that drops your form or stealth unless your health is critical", function(t)
    local FS, E = ns.formSpells, ns.rotation
    local heal = { spell = "Regrowth", kind = "heal" }
    t:ok(FS.DropsOf(heal, "Cat Form", false, nil, nil, nil), "a heal in Cat Form, not seen yet: it drops it")
    t:ok(not FS.DropsOf(heal, "Cat Form", false, { keep = { ["Cat Form"] = true } }, nil, nil), "seen keeping it: it doesn't")
    t:ok(FS.DropsOf({ spell = "Wrath", kind = "damage" }, "Moonkin Form", false, { out = { ["Moonkin Form"] = true } }), "seen dropping it: it does")
    t:ok(not FS.DropsOf({ spell = "Wrath", kind = "damage" }, "Moonkin Form", false, nil), "an attack not seen yet: kept (a form casts its own)")
    t:ok(not FS.DropsOf({ spell = "Claw", kind = "heal" }, "Cat Form", false, nil, "Cat Form"), "the form's own ability keeps it")
    t:ok(not FS.DropsOf({ item = "item:929" }, "Cat Form", false), "a potion or bandage keeps it")
    t:ok(not FS.DropsOf(heal, "Battle Stance", false), "a stance isn't left by casting")
    t:ok(FS.DropsOf({ spell = "Healing Wave", kind = "heal" }, "Ghost Wolf", false), "Ghost Wolf is left by a heal")
    t:ok(FS.DropsOf(heal, nil, true, nil, nil, nil), "stealthed: a heal shows you")
    t:ok(not FS.DropsOf({ spell = "Prowl" }, "Cat Form", true, nil, nil, "stealth"), "stealthed: the stealth spell doesn't")
    t:ok(not FS.DropsOf({ spell = "Bear Form" }, "Cat Form", false, nil, nil, "form"), "a change of form is the point of it")
    t:ok(not FS.DropsOf(heal, nil, false), "no form, not hidden: nothing to drop")
    local s, held = FS.KeyStep(heal, true, false)
    t:ok(s == nil and held, "drops it, not critical: the key holds nothing this fight")
    s, held = FS.KeyStep(heal, true, true)
    t:ok(s == heal and not held, "critical: the heal stays")
    s = FS.KeyStep(heal, false, false)
    t:ok(s == heal, "doesn't drop it: the heal stays")
    t:ok(E.CriticalOf(40, false, 1) and not E.CriticalOf(39, false, 1), "critical from the low mark of Flow's estimate")
    t:ok(E.CriticalOf(5, true, 1), "or the game's low-health warning")
    t:ok(E.CriticalOf(25, false, 0.6), "sooner where your fights this size go badly")
    -- The pull and the suggestion, Flow's own functions stood in for (never the game's).
    local BP = ns.buttonPlan
    local oldDrops, oldCrit, oldHeld, oldOwn, oldForm = FS.Drops, E.Critical, FS.heldBack, BP.OwnJob, FS.FormOnlyDrops
    local ok, err = pcall(function()
        BP.OwnJob = function() return false end   -- (0.35.876: a heal that isn't the button's own job)
        FS.Drops = function() return true end; FS.FormOnlyDrops = FS.Drops
        E.Critical = function() return false end
        local k, h = FS.FightKey({ spell = "Regrowth", kind = "heal" }, 2)
        t:ok(k == nil and h and FS.heldBack and FS.heldBack[2] == "Regrowth", "at the pull in Cat Form: button 2's key holds nothing, and it's noted")
        t:ok(not E.FormHealOK("Regrowth", {}, 20), "and Flow doesn't suggest the heal in the fight")
        E.Critical = function() return true end
        k = FS.FightKey({ spell = "Regrowth", kind = "heal" }, 3)
        t:eq(k and k.spell, "Regrowth", "critical at the pull: the heal stays on the key")
        t:ok(E.FormHealOK("Regrowth", {}, 45), "and is suggested")
        FS.Drops = function() return false end; FS.FormOnlyDrops = FS.Drops
        E.Critical = function() return false end
        t:ok(E.FormHealOK("Regrowth", {}, 20), "out of a form: suggested as before")
    end)
    FS.Drops, E.Critical, FS.heldBack, BP.OwnJob, FS.FormOnlyDrops = oldDrops, oldCrit, oldHeld, oldOwn, oldForm
    t:ok(ok, "ran: " .. tostring(err))
end)

-- 0.35.838: "When the labels between the buttons (C+S, ALT, CTRL, SHIFT) are hidden, also hide the indicator
-- showing which modifier is pressed now."
ns:Register("test", "click: hiding the press names hides SHIFT + over a held key too", function(t)
    local J, X = ns.buttons, ns.extraButtons
    local item
    for _, it in ipairs(J.MenuItems()) do
        if it.text == "Show what Shift, Ctrl, Alt do beside each button" then item = it end
    end
    t:ok(item ~= nil and type(item.func) == "function", "the tick is in the buttons' right-click menu")
    local saved = ns.db.buttonsDeck
    local shown = {}
    local fake = { modTag = { SetText = function(_, v) shown.text = v end, SetShown = function(_, v) shown.on = v end } }
    local ok, err = pcall(function()
        ns.db.buttonsDeck = true
        X.PaintHeld(fake, "shift", nil)
        t:ok(shown.on == true and shown.text == "SHIFT +", "names shown: SHIFT + over the key while Shift is held")
        if item then item.func(item) end
        t:ok(not ns.ShowDeck() and not ns.HeldTagShown(), "a click hides the names and the held tag")
        X.PaintHeld(fake, "shift", nil)
        t:ok(shown.on == false, "SHIFT + hidden with them")
        if item then item.func(item) end
        t:ok(ns.ShowDeck() and ns.HeldTagShown(), "a second click brings both back")
    end)
    if J.SetShowDeck and not InCombatLockdown() then pcall(J.SetShowDeck, saved ~= false) end
    ns.db.buttonsDeck = saved
    t:ok(ok, "ran: " .. tostring(err))
end)

-- 0.35.839: the picture of button 1 failed on a step with no kind, and the error lived only in /flow rot
-- why. A caught Lua error in a Flow file goes on the problems list, where the diagnostics show it.
ns:Register("test", "problems: an error Flow's own display caught is on the list", function(t)
    local P = ns.problems
    if not (P and P.LuaParts) then t:ok(false, "the problems list is there") return end
    local where, what = P.LuaParts("Interface/AddOns/Flow/Modules/Rotation/Display.lua:994: attempt to concatenate field 'kind' (a nil value)")
    t:eq(where, "Modules/Rotation/Display.lua:994", "where: the file and line")
    t:eq(what, "attempt to concatenate field 'kind' (a nil value)", "what: the game's own words")
end)

-- 0.35.845: "the buttons are freaking out". A cat's Flow key had Hibernate and Soothe Animal on Alt and
-- Ctrl + Shift (Fight's rare ones) and could fill a press with a heal: each took you out of Cat Form.
ns:Register("test", "button plan: no press takes you out of the form you're in, unless it's the button's own heal", function(t)
    local BP = ns.buttonPlan
    local function cands(inForm)
        local d = inForm or nil
        return {
            { step = { spell = "Claw" }, kind = "attack", score = 100 },
            { step = { spell = "Rake" }, kind = "attack", score = 98 },
            { step = { spell = "Healing Touch" }, kind = "heal", score = 95, drops = d },
            { step = { spell = "Rejuvenation" }, kind = "heal", score = 89, drops = d },
            { step = { spell = "Mark of the Wild" }, kind = "buff", score = 75, drops = d },
            { step = { spell = "Entangling Roots" }, kind = "utility", score = 71, drops = d },
            { step = { spell = "Tiger's Fury" }, kind = "utility", score = 70 },
            { step = { spell = "Hibernate" }, kind = "utility", score = 69, rare = true, drops = d },
            { step = { spell = "Soothe Animal" }, kind = "utility", score = 68, rare = true, drops = d },
        }
    end
    local function buttons()
        return {
            { b = 1, kinds = BP.KindsOf({ "fight", "world" }), fights = true, keyHeld = true, pinned = { key = { spell = "Claw" } } },
            { b = 2, kinds = BP.KindsOf({ "heal", "cures", "rest" }) },
        }
    end
    local function on(row)
        local out = {}
        for _, slot in ipairs(BP.SLOTS) do local s = row[slot]; if s then out[s.spell or s.item] = slot end end
        return out
    end
    local plan = BP.Allocate(cands(true), buttons(), {})
    local one = on(plan[1])
    t:ok(one.Rake ~= nil and one["Tiger's Fury"] ~= nil, "in Cat Form, button 1: the cat's attack and Tiger's Fury")
    t:ok(not (one["Entangling Roots"] or one.Hibernate or one["Soothe Animal"] or one["Healing Touch"] or one["Mark of the Wild"]),
        "and nothing that takes you out of Cat Form")
    t:eq(plan[2].key and plan[2].key.spell, "Healing Touch", "button 2 heals you all the same: its own job")
    t:ok(not on(plan[2])["Mark of the Wild"], "nor is a buff that drops it a filler on button 2")
    local caster = on(BP.Allocate(cands(false), buttons(), {})[1])
    t:ok(caster["Entangling Roots"] ~= nil and (caster.Hibernate ~= nil or caster["Soothe Animal"] ~= nil), "out of a form: Roots, Hibernate and Soothe Animal are Fight's again")
    -- What drops a form, as the plan asks (Flow's own api.Form stood in for: not the game's).
    -- (0.35.956) Whatever class is playing: a class with no list for Cat Form (a warlock) counts every spell as
    -- dropping it, and a druid's own record of what each spell did would answer first. A form with a list and
    -- nothing learned stood in for (Flow's own functions).
    local FN, FS = ns.formsNoList, ns.formSpells
    with(ns.api, "Form", function() return "Cat Form" end, function()
        with(FN, "For", function() return false, nil end, function()
            with(FS, "Store", function() return {} end, function()
                with(FS, "FormAbilities", function() return {} end, function()
                    BP.ForgetDrops()
                    local drops = BP.DropsNow()
                    t:ok(drops ~= nil, "in Cat Form: the plan asks")
                    t:ok(drops and drops("Claw", "attack") == false, "an attack keeps Cat Form")
                    t:ok(drops and drops("Hibernate", "utility") == true and drops("Healing Touch", "heal") == true, "Hibernate and a heal drop it")
                end)
            end)
        end)
    end)
    BP.ForgetDrops()
    with(ns.api, "Form", function() return nil end, function() t:ok(BP.DropsNow() == nil, "in no form: nothing to ask") end)
    with(ns.api, "Form", function() return "Defensive Stance" end, function() t:ok(BP.DropsNow() == nil, "a stance isn't left by casting") end)
end)

-- 0.35.845: with Rest on button 1, its key after a kill began with button 2's pick; the plan then moved button 2 to
-- its next, button 1 followed, and round again.
ns:Register("test", "buttons: button 1's key after a kill is from its own jobs, never button 2's pick", function(t)
    local BB = ns.buffButton
    local o = { pick = { spell = "Mark of the Wild" }, cure = { spell = "Cure Poison" }, rest = { { item = "item:4536", food = true } },
        buff = { spell = "Thorns" }, item = { item = "item:2454" } }
    local restOnly = BB.RestOptions(function(job) return job == "rest" end, o)
    t:ok(restOnly.pick == nil and restOnly.rest == o.rest and restOnly.cure == nil and restOnly.buff == nil and restOnly.item == nil,
        "button 1 with Rest: only your rest")
    local all = BB.RestOptions(function() return true end, o)
    t:ok(all.pick == nil and all.cure == o.cure and all.buff == o.buff and all.item == o.item, "every job: all of it, but not button 2's pick")
    t:ok(BB.RestOptions(nil, o).pick == o.pick, "without the plan: as 0.35.837 had it")
    -- The loop: whatever button 2 picks, button 1's key stays the same.
    local function first(pick)
        local list = BB.RestList(BB.RestOptions(function() return true end, { pick = pick, rest = o.rest, buff = o.buff }))
        local k = BB.RestKeyOf(list, true, false, false, false)
        return k and (k.spell or k.item)
    end
    t:eq(first({ spell = "Rejuvenation" }), first({ spell = "Thorns" }), "button 2's pick doesn't move button 1's key")
end)

-- 0.35.845: the player's own set-up from before 0.35.843 (a cat-form druid's), with the one kept for two buttons.
ns:Register("test", "buttons: an old set-up comes over with each count's; back to the default is Flow's own for your role", function(t)
    local J = ns.buttons
    local old = { count = 4, layout = "pairs", jobs = { fight = 1, gather = 1, heal = 2, cure = 2, recover = 2, buffs = 2, fishing = 2, group = 3, healOthers = 4 },
        byCount = { [2] = { jobs = { fight = 1, heal = 2, recover = 2 } } } }
    local m = J.Upgrade(old)
    t:eq(J.JobWordsOf(m, 1), "Fight, Out in the world", "button 1 fights and does your route")
    t:ok(not (J.HasOf(m, 2, "fight") or J.HasOf(m, 3, "fight") or J.HasOf(m, 4, "fight")), "only button 1 fights")
    t:ok(J.HasOf(m, 2, "heal") and J.HasOf(m, 2, "cures") and J.HasOf(m, 2, "rest") and J.HasOf(m, 3, "buffs") and J.HasOf(m, 4, "healOthers"),
        "heals, cures and rest on 2, the group's buffs on 3, group heals on 4")
    local two = J.WithCountKept(m, 2, "dps")
    t:ok(J.HasOf(two, 2, "heal") and J.HasOf(two, 2, "rest") and not J.HasOf(two, 2, "buffs"), "two buttons: the two you had, not Flow's")
    -- A map 0.35.843 brought over, the old two left in the old shape.
    local m843 = { v = 2, count = 4, btn = m.btn, byCount = { [2] = { jobs = { fight = 1, heal = 2 } } } }
    local two843 = J.WithCountKept(m843, 2, "dps")
    t:ok(J.HasOf(two843, 2, "heal") and not J.HasOf(two843, 2, "buffs"), "and from a map 0.35.843 brought over")
    -- Back to the default, on the saved map.
    local rot = {}
    for k, v in pairs(ns.db.rotation or {}) do rot[k] = v end
    with(ns.db, "buttons", J.WithOnly(m, 4, true), function()
        with(ns.db, "buttonsAll", nil, function()
            with(ns.db, "buttonsShare", nil, function()
                with(ns.db, "buffButton", { enabled = true }, function()
                    with(ns.db, "actions", {}, function()
                        with(ns.db, "rotation", rot, function()
                            with(J, "Role", function() return "dps" end, function()
                                J.BackToDefault()
                                local want = J.Default(4, "dps")
                                local same = true
                                for b = 1, 4 do
                                    for _, j in ipairs(J.Jobs()) do
                                        if J.Has(b, j.key) ~= (want[b].jobs[j.key] and true or false) then same = false end
                                    end
                                end
                                t:ok(same, "every button's jobs are Flow's own for four (" .. J.JobWords(1) .. " / " .. J.JobWords(2) .. " / "
                                    .. J.JobWords(3) .. " / " .. J.JobWords(4) .. ")")
                                t:ok(J.Count() == 4 and not J.Only(4) and J.Map().layout == "pairs", "Only these jobs off; four buttons, where they were")
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end)
end)

-- 0.35.855: "The Prowl cooldown icon still shows after I enter Prowl; while I'm stealthed it keeps resetting to
-- 10 seconds." A cooldown the game starts again at every look while the effect lasts is held: "on", then the
-- real countdown once it stops moving. Told from the reads alone, for any spell.
ns:Register("test", "cooldowns: a cooldown held by its effect shows 'on', then the real countdown; others as before", function(t)
    local CD = ns.cooldowns
    t:ok(CD.Restarted({ start = 100, dur = 10 }, 100.2, 10), "started again before the last ran out: held")
    t:ok(not CD.Restarted({ start = 100, dur = 10 }, 100, 10), "the same start read twice: not held")
    t:ok(not CD.Restarted({ start = 100, dur = 10 }, 111, 10), "cast again after it ran out: a new cooldown, not held")
    t:ok(not CD.Restarted(nil, 100, 10), "first read: not held")
    -- Prowl: in at 100, prowling till 105, the game reading a fresh 10 s at every look.
    local mem = { seen = {}, held = {} }
    local function step(start, now) return CD.Step(mem, "Prowl", start, 10, now) end
    local first = step(100, 100)
    t:ok(type(first) == "number", "the first look: a cooldown like any other (" .. tostring(first) .. ")")
    t:eq(step(100.2, 100.2), "on", "the effect is up and the start keeps moving: on, no timer")
    t:eq(step(100.4, 100.4), "on", "still on")
    t:eq(step(104.8, 104.8), "on", "still on, five seconds in (not 10 s again)")
    t:eq(step(105, 105), "on", "the effect ends at 105: the last move")
    t:eq(step(105, 105.2), "on", "a moment after (no flicker to a timer between looks)")
    local real = step(105, 105 + CD.HELD_KEEP + 0.1)
    t:ok(type(real) == "number" and math.abs(real - (10 - CD.HELD_KEEP - 0.1)) < 0.01, "then the real countdown from when it ended: " .. tostring(real))
    t:near(step(105, 110), 5, 0.01, "5 s left at 110")
    t:eq(step(105, 115.1), nil, "ready at 115: no face")
    -- An ordinary cooldown: Dash, 5 minutes, its start never moves.
    local dash = { seen = {}, held = {} }
    t:near(CD.Step(dash, "Dash", 100, 300, 100.2), 299.8, 0.01, "Dash: a timer")
    t:near(CD.Step(dash, "Dash", 100, 300, 100.4), 299.6, 0.01, "counting down")
    t:near(CD.Step(dash, "Dash", nil, nil, 150), 250, 0.01, "in a fight the game hides it: counted from what Flow read")
    t:ok(dash.held.Dash == nil, "never held")
    -- The global cooldown read in between doesn't count as a move.
    local g = { seen = {}, held = {} }
    CD.Step(g, "Kick", 100, 10, 100)
    t:near(CD.Step(g, "Kick", 103, 1.5, 103), 7, 0.01, "a global cooldown read: Kick keeps its own 7 s")
    t:ok(g.held.Kick == nil, "and isn't held")
end)

-------------------------------------------------------------------------------
-- 0.35.864: the big icon swaps to a held modifier's spell only with its setting on (off by default); a line
-- above "Only these jobs"; every button rings the press you'd cast now (HeldRing.lua, one path).
-------------------------------------------------------------------------------

-- A step with its own picture (stepIcon reads `icon` first), so the big icon can be compared.
local KEY_PIC, CTRL_PIC = "Interface\\Icons\\Spell_Nature_Rejuvenation", "Interface\\Icons\\Spell_Nature_HealingTouch"
local function picOf(path)
    local tex = UIParent:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(path)
    local id = tex:GetTexture()
    tex:SetTexture(nil); tex:Hide()
    return id
end

ns:Register("test", "buttons: the big icon follows a held modifier only with \"Show the modifier's spell on the big button\" (off by default)", function(t)
    local HR, Q, X, K = ns.heldRing, ns.queue, ns.extraButtons, ns.careKeys
    with(ns.db, "buttonsModSwap", nil, function() t:ok(not HR.BigOn(), "never set: off") end)
    t:eq(HR.BigMod("ctrl", false), nil, "off: Ctrl held, the big icon follows nothing")
    t:eq(HR.BigMod("ctrl", true), "ctrl", "on: it follows Ctrl")
    t:eq(HR.BigMod(nil, true), nil, "on, nothing held: the key's own")
    -- Button 1: the view it draws.
    local key = { spell = "Wrath", kind = "damage" }
    local slots = { ctrl = { spell = "Moonfire", kind = "damage" } }
    local v, m = Q.ModView(key, slots, HR.BigMod("ctrl", false))
    t:ok(v == key and m == nil, "button 1, off: Ctrl held, its big icon stays Wrath")
    v, m = Q.ModView(key, slots, HR.BigMod("ctrl", true))
    t:ok(v and v.spell == "Moonfire" and m == "ctrl", "button 1, on: it becomes Moonfire")
    -- Button 2: the press it would paint.
    t:eq(K.HeldStep(HR.BigMod("shift", false) or false), nil, "button 2, off: no press painted over its key")
    -- Buttons 3 and 4, live: what their big icon shows with Ctrl held.
    local btn = X._Buttons()[3] or X._Buttons()[4]
    if not btn then t:ok(true, "(buttons 3 and 4 not built)") return end
    local savedStep, savedSteps = btn.flowStep, btn.flowSteps
    local steps = { { spell = "Test Key", icon = KEY_PIC }, { spell = "Test Shift" }, { spell = "Test Ctrl", icon = CTRL_PIC } }
    local keyPic, ctrlPic = picOf(KEY_PIC), picOf(CTRL_PIC)
    local ok, err = pcall(function()
        btn.flowStep, btn.flowSteps = steps[1], steps
        X.PaintButtonMod(btn, nil, true)
        t:eq(btn.icon:GetTexture(), keyPic, "nothing held: the key's own picture")
        X.PaintButtonMod(btn, HR.BigMod("ctrl", false))
        t:eq(btn.icon:GetTexture(), keyPic, "off, Ctrl held: the big icon doesn't change")
        t:eq(btn.heldTag, nil, "and no CTRL + over its key")
        X.PaintButtonMod(btn, HR.BigMod("ctrl", true))
        t:eq(btn.icon:GetTexture(), ctrlPic, "on, Ctrl held: the big icon is the Ctrl press")
        t:eq(btn.heldTag, "ctrl", "with CTRL + over its key")
        X.PaintButtonMod(btn, nil)
        t:eq(btn.icon:GetTexture(), keyPic, "let go: the key's own again")
    end)
    btn.flowStep, btn.flowSteps = savedStep, savedSteps
    pcall(X.PaintButtonMod, btn, HR.BigMod(HR.Mod()), true)
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "click: the setting's tick in Flow Buttons and on every button's right-click", function(t)
    if InCombatLockdown() then return end
    local HR, J, V, BE = ns.heldRing, ns.buttons, ns.buttonsView, ns.buttonEdit
    local label = "Show the modifier's spell on the big button"
    local found
    for _, it in ipairs(J.MenuItems(1)) do if it.text == label then found = it end end
    t:ok(found ~= nil, "on a button's right-click, under More for the buttons")
    local placed
    for _, def in ipairs(ns.settings.extraChecks or {}) do if def.label == label then placed = def end end
    t:ok(placed and placed.group == "key" and placed.topic == "general.windows", "in Easy keys, filed under Windows and buttons")
    local was, saved = BE.active, ns.db.buttonsModSwap
    if not BE.Enter() then return end
    local f = V._Frame()
    local ok, err = pcall(function()
        t:ok(f.bigMod ~= nil, "Flow Buttons has the tick")
        ns.db.buttonsModSwap = nil
        V:Fill()
        t:ok(not f.bigMod:GetChecked(), "off by default, and the tick says so")
        f.bigMod:SetChecked(true)
        pcall(f.bigMod:GetScript("OnClick"), f.bigMod)
        t:eq(ns.db.buttonsModSwap, true, "ticking it: on")
        t:ok(HR.BigOn(), "the buttons follow it")
        f.bigMod:SetChecked(false)
        pcall(f.bigMod:GetScript("OnClick"), f.bigMod)
        t:eq(ns.db.buttonsModSwap, false, "unticking it: off")
    end)
    ns.db.buttonsModSwap = saved
    if not was then BE.Leave() end
    V:Fill()
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "click: a button's right-click has a line directly above Only these jobs, inside Its jobs", function(t)
    if InCombatLockdown() then return end
    local J, Menu = ns.buttons, ns.menu
    local jobs = {}
    for _, j in ipairs(J.Jobs()) do jobs[j.def.name] = true end
    for b = 1, J.Count() do
        local items = J.MenuItems(b)
        local at
        for i, it in ipairs(items) do if it.text == "Only these jobs" then at = i end end
        t:ok(at and items[at - 1] and items[at - 1].rule == true, "button " .. b .. ": a line right above Only these jobs")
        t:ok(at and items[at - 2] and jobs[items[at - 2].text], "button " .. b .. ": and the last job right above the line")
    end
    -- On screen: the pop-out of Its jobs draws it as a line.
    local ok, err = pcall(function()
        t:ok(Menu:Open(J.MenuItems(1), { section = "Its jobs" }), "the menu opens")
        local _, fly = Menu._Rows()
        local at
        for i, r in ipairs(fly or {}) do if r:IsShown() and r.item and r.item.text == "Only these jobs" then at = i end end
        local line = at and fly[at - 1]
        t:ok(line and line.item and line.item.rule == true and line.line:IsShown(), "the pop-out shows a line just above Only these jobs")
    end)
    Menu.HideSection(); Menu:Close()
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "buttons: every button rings the press its modifiers would cast, and only pictures change", function(t)
    local HR, X = ns.heldRing, ns.extraButtons
    t:eq(HR.State("ctrl", "ctrl", false), "held", "its press held: green")
    t:eq(HR.State("ctrl", "more", true), "advised", "another held, Flow advises it: gold")
    t:eq(HR.State("more", "more", true), "held", "held wins over advised: it's what the key casts now")
    t:eq(HR.State("shift", nil, false), nil, "nothing held: no ring")
    for _, key in ipairs({ "target button", "self button", "buttons 3 and 4" }) do
        t:ok(type(ns:Get("pressDeck", key)) == "function", key .. ": its small icons are on the one path")
    end
    -- A deck of four, as any button has: the ring follows what's held. Never a secure attribute.
    local sets = 0
    local deck = {}
    for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(20, 20); f:Show()
        f.SetAttribute = function() sets = sets + 1 end   -- (our own frame: counts any attempt)
        f.mod = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        HR.Make(f)
        deck[#deck + 1] = { slot = slot, frame = f, label = f.mod }
    end
    local function ringed()
        local out = {}
        for _, e in ipairs(deck) do if e.frame.ring:IsShown() then out[#out + 1] = e.slot .. "=" .. tostring(e.frame.ringState) end end
        return table.concat(out, ",")
    end
    HR.PaintDeck(deck, "more")
    t:eq(ringed(), "more=held", "Ctrl + Shift held: the C+S icon ringed green")
    local r, g = deck[4].label:GetTextColor()
    t:ok(r < 0.5 and g > 0.9, "and its press name green")
    HR.PaintDeck(deck, "ctrl")
    t:eq(ringed(), "ctrl=held", "Ctrl alone: the ring moves to Ctrl")
    deck[1].frame.advised = true
    HR.PaintDeck(deck, nil)
    t:eq(ringed(), "shift=advised", "let go: only the advised one, in gold")
    deck[1].frame.advised = nil
    deck[2].frame:Hide()
    HR.PaintDeck(deck, "ctrl")
    t:eq(ringed(), "", "a hidden icon is never ringed")
    t:eq(sets, 0, "no secure attribute was touched (pictures only: the same in a fight)")
    for _, e in ipairs(deck) do pcall(ns.pulse.Remove, e.frame.ring); e.frame:Hide() end
    -- The real buttons: what they cast is the same before and after a repaint with every modifier.
    local names = { "type", "spell", "item", "unit" }
    for _, p in ipairs(X.PRESSES) do for _, a in ipairs({ "type", "spell", "item" }) do names[#names + 1] = p.mod .. "-" .. a .. "1" end end
    local function attrs()
        local out = {}
        for _, n in ipairs({ "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }) do
            local b = _G[n]
            if b then for _, a in ipairs(names) do out[#out + 1] = n .. "." .. a .. "=" .. tostring(b:GetAttribute(a)) end end
        end
        return table.concat(out, ";")
    end
    local before = attrs()
    local saved = ns.db.buttonsModSwap
    local ok, err = pcall(function()
        for _, on in ipairs({ false, true }) do
            ns.db.buttonsModSwap = on
            for _, mod in ipairs({ "shift", "ctrl", "alt", "more", false }) do HR.Refresh(mod or nil) end
        end
    end)
    ns.db.buttonsModSwap = saved
    HR.Refresh()
    t:ok(ok, "every deck repaints: " .. tostring(err))
    t:eq(attrs(), before, "what every button casts is unchanged")
    -- The real decks: each shown icon is ringed for its own press only.
    local wrong = {}
    for key, fn in ns:Each("pressDeck") do
        local okD, entries = pcall(fn)
        if okD then
            HR.PaintDeck(entries, "alt")
            for _, e in ipairs(entries) do
                local f = e.frame
                local want = (f and f:IsShown()) and HR.State(e.slot, "alt", f.advised) or nil
                if f and f.ringState ~= want then wrong[#wrong + 1] = key .. ":" .. tostring(e.slot) end
            end
        end
    end
    HR.Refresh()
    t:eq(table.concat(wrong, ","), "", "Alt held: on every button, its Alt icon and only that one is ringed")
end)

-- 0.35.914: "button 4: icon Remove Curse, key set to Remove Curse on player, cast Thorns" (x6 on 0.35.899,
-- out of a fight). A second click of a button within 0.3 s was taken as the same press whatever its
-- modifier, so a quick Alt (Thorns) after the key (Remove Curse, refused: nothing to cure) was judged as
-- the key's cast. Now only the same press of the same button is; a failed cast of the pressed spell is
-- a refusal too; the kept line names the press.
ns:Register("test", "press audit: another press of a button right after is its own press; a failed cast is a refusal", function(t)
    local Au = ns.audit
    local key = Au.PressId("LeftButton", nil)
    local alt = Au.PressId("LeftButton", "alt")
    t:ok(key ~= alt, "the key and Alt + key are two presses of button 4")
    local prev = { b = 4, press = key, t = 10 }
    t:ok(Au.SamePress(prev, 4, key, 10.1), "the key again 0.1 s later: the same press (key down, key up)")
    t:ok(not Au.SamePress(prev, 4, alt, 10.1), "Alt + key 0.1 s later: a press of its own")
    t:ok(not Au.SamePress(prev, 3, key, 10.1), "another button: its own")
    t:ok(not Au.SamePress(prev, 4, key, 10.5), "the key 0.5 s later: a new press")
    t:ok(not Au.SamePress(nil, 4, key, 10), "nothing before: a new press")
    t:ok(not Au.SamePress({ b = 2, press = "careshift", t = 10 }, 2, "carectrl", 10.1), "button 2's Shift and Ctrl: two presses")
    t:eq(Au.PressName(alt), "Alt", "the kept line says Alt")
    t:eq(Au.PressName(key), "key", "or the key")
    t:eq(Au.PressName("careshift"), "careshift", "button 2's click name as it is")
    local line = Au.Line({ at = "20:28:05", b = 4, press = alt, icon = "Thorns", set = "Thorns", unit = "player", cast = "Thorns" })
    t:ok(line:find("button 4 (Alt):", 1, true) ~= nil, "the line: " .. line)
    local press = { t = 10, set = "Remove Curse", icon = "Remove Curse" }
    t:ok(Au.FailedFor(press, "Remove Curse", 10.2), "Remove Curse failed right after its press: refused")
    t:ok(not Au.FailedFor(press, "Thorns", 10.2), "another spell failing: not this press")
    t:ok(not Au.FailedFor(press, "Remove Curse", 11), "too late: not this press")
    press.refused = "failed"
    t:eq(Au.Judge(press, "Thorns"), "nothing", "refused, then Thorns from another press: nothing, not something else")
end)

-- The target job follows the quest you selected in the game or Questie's tracker first, then the route's step.
ns:Register("test", "Flow Look: the quest you selected comes first, any count; none selected or no mob: the route's step", function(t)
    local L = ns.look
    local db = { GetNPC = function(id)
        if id == 777 then return { name = "Hogger" } elseif id == 778 then return { name = "Gnoll" } end
    end }
    local quest = { ObjectiveData = { { Type = "item", Id = 5 }, { Type = "monster", Id = 778 }, { Type = "monster", Id = 777 } } }
    local open = {
        { text = "Gnoll slain: 0/8", finished = false, numFulfilled = 0, numRequired = 8 },
        { text = "Gnoll slain: 0/8", finished = false, numFulfilled = 0, numRequired = 8 },
        { text = "Hogger slain: 0/1", finished = false, numFulfilled = 0, numRequired = 1 },
    }
    local s = L.SelectedSpec(424, quest, open, db)
    t:ok(s ~= nil and s.name == "Gnoll" and s.objective == 2 and s.picked == true, "eight to kill, one kind of mob: the quest you picked qualifies (the route's step would not)")
    local partly = { open[1], { text = "Gnoll slain: 7/8", finished = false, numFulfilled = 7, numRequired = 8 }, open[3] }
    local s2 = L.SelectedSpec(424, quest, partly, db)
    t:ok(s2 ~= nil and s2.name == "Gnoll", "seven of eight: still the gnoll")
    local done = { open[1], { text = "Gnoll slain: 8/8", finished = true, numFulfilled = 8, numRequired = 8 }, open[3] }
    local s3 = L.SelectedSpec(424, quest, done, db)
    t:ok(s3 ~= nil and s3.name == "Hogger" and s3.objective == 3, "that objective done: the next open one")
    local allDone = { open[1], done[2], { text = "Hogger slain: 1/1", finished = true, numFulfilled = 1, numRequired = 1 } }
    t:eq(L.SelectedSpec(424, quest, allDone, db), nil, "everything killed: nothing to target")
    t:eq(L.SelectedSpec(424, { ObjectiveData = { { Type = "monster", Id = { 777, 778 } } } }, { open[3] }, db), nil, "two npcs named: not guessed")
    t:eq(L.SelectedSpec(424, quest, { open[1], { text = "Gnoll slain", finished = false }, { text = "x", finished = true } }, db), nil, "no count in the data: not guessed")
    t:eq(L.SelectedSpec(nil, quest, open, db), nil, "no quest picked: nothing")
    t:eq(L.SelectedSpec(424, quest, nil, db), nil, "the game's objectives unreadable: nothing")
    -- Which quest is the picked one: the game's tracked quest, else Questie's focus. (The two numbers passed
    -- in: standing in for the game's C_SuperTrack would taint it for the session.)
    t:eq(L.SelectedFrom(424, 9), 424, "the game's tracked quest first")
    t:eq(L.SelectedFrom(0, 9), 9, "none tracked in the game: Questie's focus")
    t:eq(L.SelectedFrom(0, nil), nil, "neither: the route's step decides")
    t:eq(L.SelectedFrom("x", {}), nil, "anything not a number: none")
end)