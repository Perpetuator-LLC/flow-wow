-- Self-tests for Flow HUD (Modules/EditPanes.lua, 26.53.219): one window with a tab each for the buttons, cooldowns, buffs, unit frames and
-- nameplates, the same with and without Flow Edit Mode, and every option of theirs in it.
-- Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local P, PG, C, R = ns.editPanes, ns.framePage, ns.frameChoices, ns.rowPages
local ALL = { "buttons", "cooldowns", "buffs", "castbar", "unitframes", "plates" }

-- fn(BE) with the window closed and Flow Edit Mode off; both as they were after.
local function closed(t, fn)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, back = ns.buttonEdit, ns.tests.HudWas()
    local was = BE.active
    if was then BE.Leave() end
    P.Close()
    local ok, err = pcall(fn, BE)
    if BE.active then BE.Leave() end
    back()
    if was then BE.Enter() end
    if not ok then error(err, 0) end
end
local function press(t, c, what) t:runs(what, c:GetScript("OnClick"), c, "LeftButton") end

ns:Register("test", "click: Flow HUD: a tab each, without Flow Edit Mode; \"Move them\" starts it where you are, Done ends it (26.53.219)", function(t)
    closed(t, function(BE)
        local list = P.List()
        for i, key in ipairs(ALL) do t:ok(list[i] and list[i].key == key, "tab " .. i .. ": " .. key) end
        t:eq(#list, #ALL, "and no more")
        for _, w in ipairs(P.WORDS) do
            t:runs("/flow hud " .. w[1], ns.commands.hud, w[1])
            t:ok(P.Shown(w[2]) and not BE.active, "open at it, no Flow Edit Mode")
        end
        t:runs("/flow hud", ns.commands.hud, "")
        t:ok(not P.Shown(), "no word: away again")
        P.Show("cooldowns")
        local f = P.frame
        t:eq(f.corner:GetText(), "Move them", "its corner")
        press(t, f.corner, "Move them")
        t:ok(BE.active and P.Shown("cooldowns") and f.corner:GetText() == "Done", "Flow Edit Mode, on the same tab")
        press(t, f.tabs.tabs.plates, "the tab Nameplates")
        t:ok(BE.active and P.Shown("plates"), "and it stays on from tab to tab")
        press(t, f.corner, "Done")
        t:ok(not BE.active and not P.Shown(), "Done: both away")
        P.Show("buffs")
        t:ok(P.Shown("buffs") and not BE.active, "opened again by itself")
        press(t, f.close, "its X")
        t:ok(not P.Shown(), "closed")
        P.Open("unitframes", "target")
        t:ok(BE.active and P.Shown("unitframes") and PG.picked == "target", "from a right-click: with Flow Edit Mode, at your target")
    end)
end)

ns:Register("test", "click: nothing runs out of Flow HUD, whatever is picked, and every tab fits the lowest screen (26.53.219)", function(t)
    closed(t, function()
        local picked, more, screen = PG.picked, PG.more, ns.db.screen
        local ok, err = pcall(with, ns.unitFrames, "Apply", function() end, function()
            ns.db.screen = setmetatable({ unitFrames = true }, { __index = screen })
            C.Forget()
            -- (The page with the most on it: every kind, with More.)
            PG.more = true
            local longest, most = PG.ALL, 0
            for _, k in ipairs(C.KINDS) do
                PG.picked = k.key
                for _, key in ipairs({ "debuffs", "buffs" }) do C.Set(k.key, key, "top") end
                C.Set(k.key, "buffWhich", "all")
                local n = #PG.Rows()
                if n > most then longest, most = k.key, n end
            end
            for _, key in ipairs(ALL) do
                for _, at in ipairs(key == "unitframes" and { PG.ALL, longest } or { false }) do
                    P.Show(key, at or nil)
                    local out = P.Outside(P.frame)
                    t:ok(#out == 0, key .. ": " .. (out[1] and string.format("\"%s\" %d outside", out[1][1], out[1][2]) or "all inside"))
                    t:ok(P.frame:GetHeight() <= 768 and P.frame:GetWidth() <= 1024, string.format("%s: %d x %d fits", key, P.frame:GetWidth(), P.frame:GetHeight()))
                end
            end
            local far = P.pages.plates:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            far:SetPoint("TOPLEFT", P.frame, "BOTTOMLEFT", 10, -20)
            far:SetText("too low")
            t:ok((P.Outside(P.frame)[1] or {})[1] == "too low", "one that runs out is named")
            far:Hide()
        end)
        ns.db.screen = screen
        C.Forget()
        PG.picked, PG.more = picked, more
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "hud: every option of the nameplates, unit frames, cooldowns, buffs and keys is in it, not only on Flow's page (26.53.219)", function(t)
    local S, K, V = ns.settings, ns.keyRules, ns.buttonsView
    local ours = { buttons = "buttons", cooldowns = "cooldowns", buffs = "buffs", unitframes = "unitframes" }
    local parts = { set = true, looks = true, show = true, keys = true }
    for _, j in ipairs(ns.buttons.Jobs()) do parts[j.key] = true end
    local n = 0
    for _, d in ipairs(S.extraChecks) do
        local home
        for w in pairs(ours) do if S.InWindow(d, w) then home = w end end
        if home == "buttons" then
            n = n + 1
            t:ok(d.part and parts[d.part], d.label .. ": on a tab of the buttons")
        end
    end
    t:ok(n > 30, n .. " of them")
    -- The rows that come from menus: the page draws the menu's own list.
    for _, key in ipairs({ "cooldowns", "buffs", "castbar" }) do
        local view, def, want, got = key == "buffs" and ns.buffStrip or key == "castbar" and ns.castBar or ns.cooldowns, ns:Get("editPane", key), 0, 0
        for _, it in ipairs(view.MenuRows()) do if not (it.sep or it.title or it.menuOnly) then want = want + 1 end end
        for _, r in ipairs(P.PaneRows(def.rows(), def.name)) do got = got + #(r.ticks or r.options or {}) end
        t:eq(got, want, def.name .. ": every row of its menu")
    end
    -- The nameplates' ticks.
    local has = {}
    for _, r in ipairs(ns.plateThreat.sample.Rows()) do
        if r.key then has[r.key] = true end
        for _, d in ipairs(r.ticks or {}) do has[d.key] = true end
    end
    for _, key in ipairs({ "use", "whose", "threat", "alone", "badge", "points" }) do t:ok(has[key], "Nameplates: " .. key) end
    t:ok(V ~= nil and #K.Rows() >= 4, "and the keys' lines")
end)

ns:Register("test", "click: Key rules on Flow HUD: each choice and tick does what it says (26.53.219)", function(t)
    closed(t, function()
        local K, V = ns.keyRules, ns.buttonsView
        P.Show("buttons")
        V.SetTab("keys")
        local lines = V._Frame().rules
        local db = ns.db
        local cast, act, rot, binds = {}, db.actions.enabled, db.rotation.groupBuffs, 0
        for _, k in ipairs({ "shiftHeal", "altItem", "ctrlTarget" }) do cast[k] = db.cast[k] end
        local ok, err = pcall(function()
            with(ns.cast, "_setEmergency", function() binds = binds + 1 end, function() with(ns.cast, "ApplyKey", function() binds = binds + 1 end, function() with(ns.buttons, "Noted", function() binds = binds + 1 end, function()
                for _, d in ipairs(K.OWN) do
                    if not d.options then
                        local c, was = lines:Find(d.key), d.get()
                        t:ok(c and c:IsVisible() and (c:GetChecked() and true or false) == was, d.label .. ": there, as it stands")
                        if c then
                            press(t, c, d.label)
                            t:eq(d.get(), not was, d.label .. ": the other way")
                            press(t, lines:Find(d.key), d.label)
                            t:eq(d.get(), was, "and back")
                        end
                    end
                end
            end) end) end)
            t:eq(binds, 6, "what goes by them is told: the potion, the key, the group's job")
            -- A choice: the row's own setter, with the value you clicked (the real one is a binding of the game's).
            local d = K.OWN[1]
            local said
            with(d, "set", function(v) said = v end, function() press(t, lines:Find("selfcast", "CTRL"), "Ctrl") end)
            t:eq(said, "CTRL", "cast on yourself: hold Ctrl")
            local n = 0
            for _, tick in ipairs(K.Checks()) do if lines:Find(tick.label) then n = n + 1 end end
            t:ok(n > 5 and n == #K.Checks(), n .. " added elsewhere, each there")
        end)
        for _, k in ipairs({ "shiftHeal", "altItem", "ctrlTarget" }) do db.cast[k] = cast[k] end
        db.actions.enabled, db.rotation.groupBuffs = act, rot
        V.SetTab("all")
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "click: the pages Cooldowns and Buffs: a sample that shows each choice at once (26.53.219)", function(t)
    closed(t, function()
        t:near(R.Scale(1, 100, 50, 812, 170), 1, 0.001, "room enough: its own size")
        t:near(R.Scale(2, 800, 50, 812, 170), 1, 0.001, "too wide: smaller")
        local cd, scr = ns.db.cooldowns, ns.db.screen
        local ok, err = pcall(function()
            P.Show("cooldowns")
            local s = P.pages.cooldowns.sample
            t:ok(#s.faces == #R.COOLING and s.faces[1]:IsVisible() and s.faces[1].timer:GetText() == "on" and s.faces[3].timer:GetText() == "34", "made-up cooldowns, one in use")
            t:ok(not s.faces[1]:IsMouseEnabled(), "nothing to click")
            ns.db.cooldowns = setmetatable({ grow = "left" }, { __index = cd })
            P.Fill()
            t:ok(s.faces[2]:GetLeft() < s.faces[1]:GetLeft(), "grows left: so does the sample")
            ns.db.cooldowns = setmetatable({ grow = "down" }, { __index = cd })
            P.Fill()
            t:ok(s.faces[2]:GetTop() < s.faces[1]:GetTop(), "down: and down")
            P.Show("buffs")
            local b = P.pages.buffs.sample
            local function shown() local n = 0 for _, f in ipairs(b.faces) do if f:IsShown() then n = n + 1 end end return n end
            local function look(l) ns.db.screen = setmetatable({ buffStripLook = l }, { __index = scr }); P.Fill() end
            look({ debuffs = "off" })
            local few = shown()
            look({ debuffs = "apart" })
            t:ok(few >= 6 and shown() > few, "your buffs, and your debuffs when they're shown")
            look({ collapse = true })
            local form
            for _, f in ipairs(b.faces) do if f:IsShown() and not f.name:IsShown() then form = f end end
            t:ok(form ~= nil, "folded: what's always on is an icon alone")
            t:ok(#P.Outside(P.frame) == 0, "in its box")
        end)
        ns.db.cooldowns, ns.db.screen = cd, scr
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "click: \"By its place\" says which way that is now, in Flow HUD and in the right-click menus, and follows a bar you drag (26.53.248)", function(t)
    t:eq(ns.ByPlaceText("up"), "By its place (up)", "in lower case, in brackets")
    t:eq(ns.ByPlaceText(nil), "By its place", "no bar to ask: nothing made up")
    closed(t, function()
        local CD, B, M, way = ns.cooldowns, ns.buffStrip, ns.menu, "up"
        local cd, scr = ns.db.cooldowns, ns.db.screen
        local wasB = B.Shown()
        if not _G.FlowBuffStrip then B.Set(true) end
        local function inMenu(rows, choice)
            for _, it in ipairs(rows) do if it.choice == choice and tostring(it.text):find(ns.BY_PLACE, 1, true) then return it end end
        end
        local function onPage(key, text)
            local pool = P.pages[key].lines.radios
            for i = 1, pool.n do if pool[i].option[2] == text then return pool[i] end end
        end
        local real = ns.GrowOf
        local ok, err = pcall(with, CD, "First", function() return 66, -160, false end, function() with(ns, "GrowOf", function(chosen) return ns.IsGrow(chosen) and chosen or way end, function()
            for _, x in ipairs({ { "cooldowns", CD, CD.CHOICES.grow, CD.frame }, { "buffs", B, B.CHOICES.grow, _G.FlowBuffStrip } }) do
                local key, bar, choice = x[1], x[2], x[3]
                if x[4] then
                    for _, chosen in ipairs({ false, "left" }) do
                        ns.db.cooldowns = setmetatable({ grow = chosen or nil }, { __index = function(_, k) if k ~= "grow" then return cd[k] end end })
                        ns.db.screen = setmetatable({ buffStripPlace = { grow = chosen or nil } }, { __index = scr })
                        local what = key .. (chosen and ", Left chosen" or ", nothing chosen")
                        way = "up"
                        t:eq(bar.Grow(), chosen or "up", what .. ": the bar")
                        local it = inMenu(bar.MenuRows(), choice)
                        t:eq(it and it.text, "By its place (up)", what .. ": the menu")
                        t:eq(it and it.checked, not chosen, what .. ": ticked only when it's what you chose")
                        P.Show(key)
                        t:ok(onPage(key, "By its place (up)") ~= nil, what .. ": its tab")
                        t:ok(not P.Watch(), what .. ": nothing moved, nothing drawn")
                        way = "right"
                        t:ok(P.Watch() and onPage(key, "By its place (right)") ~= nil and not onPage(key, "By its place (up)"), what .. ": dragged to another part of the screen, the tab follows")
                        t:ok(not P.Watch(), what .. ": once")
                        if it then it.refresh(it) end
                        t:eq(it and it.text, "By its place (right)", what .. ": so does a menu that's drawn again")
                        t:eq(#P.Outside(P.frame), 0, what .. ": the longer word fits")
                    end
                end
            end
            -- The row where Flow first puts it beside your unit frame goes right, whichever half that is: the word goes by the row's own rule.
            ns.db.cooldowns = setmetatable({}, { __index = function(_, k) if k ~= "grow" and k ~= "point" then return cd[k] end end })
            way = "left"
            if CD.frame then with(CD, "First", function() return 66, -250, true end, function() with(ns.ties, "Way", function() end, function()
                local it = inMenu(CD.MenuRows(), CD.CHOICES.grow)
                t:ok(CD.Grow() == "right" and it and it.text == "By its place (right)", "beside the unit frame: right, and it says so")
            end) end) end
        end) end)
        ns.db.cooldowns, ns.db.screen = cd, scr
        t:ok(ns.GrowOf == real and M.grows.cooldowns ~= nil, "put back")
        if B.Shown() ~= wasB then B.Set(wasB) end
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "click: \"Nameplates...\" on the right-click of Flow's target frame (26.53.219)", function(t)
    closed(t, function(BE)
        local function row(kind)
            for _, it in ipairs(ns.unitFrames.MenuRows(kind)) do if it.text == "Nameplates..." then return it end end
        end
        local it = row("target")
        t:ok(it ~= nil and row("player") == nil, "on your target's, not on yours")
        if it then t:runs("a click", it.func) end
        t:ok(P.Shown("plates") and not BE.active, "Flow HUD at Nameplates")
    end)
end)

ns:Register("test", "ui: lines of choices: what doesn't fit goes on the next line, and a click draws the page again", function(t)
    local at, lines = ns.ui.ChoiceFlow({ 100, 100, 100 }, 10, 220)
    t:ok(lines == 2 and at[2][1] == 110 and at[3][1] == 10 and at[3][2] == 2, "three in a room for two")
    local page = CreateFrame("Frame", nil, UIParent)
    page:SetSize(400, 200); page:SetPoint("CENTER")
    local v, on, again = "a", false, 0
    local L
    local rows = { { key = "one", label = "One", options = { { "a", "A" }, { "b", "B" } }, get = function() return v end, set = function(x) v = x end },
        { ticks = { { key = "tick", label = "Tick", get = function() return on end, set = function(x) on = x end } } } }
    local function draw() again = again + 1; L:Begin(); local y = L:Draw(rows, 0); L:End(); return y end
    L = ns.ui.ChoiceLines(page, { width = 400, again = draw })
    t:eq(draw(), 2 * L.row, "two lines high")
    press(t, L:Find("one", "b"), "B")
    press(t, L:Find("tick"), "the tick")
    t:ok(v == "b" and on and again == 3 and L:Find("one", "b"):GetChecked() and L:Find("tick"):GetChecked(), "chosen, drawn again and lit")
    table.remove(rows, 1)
    draw()
    t:ok(L:Find("one", "a") == nil and not L.radios[1]:IsShown() and not L.labels[1]:IsShown(), "a line that's gone is away")
    page:Hide()
end)

ns:Register("test", "ui: cards of choices: each row in its own, two columns, a card with nothing in it isn't there (26.53.239)", function(t)
    local page = CreateFrame("Frame", nil, UIParent)
    page:SetSize(600, 400); page:SetPoint("CENTER")
    local K, v, on = ns.ui.CARD, "a", false
    local L, foot
    local function row(key, card) return { key = key, label = key, card = card, options = { { "a", "A" }, { "b", "B" } }, get = function() return v end, set = function(x) v = x end } end
    local rows = { row("one", "left"), row("two", "right"), { label = "Said", said = true, card = "right", ticks = { { key = "tick", label = "Tick", get = function() return on end, set = function(x) on = x end } } } }
    local CARDS = { { key = "left", title = "Left", col = 1 }, { key = "empty", title = "Empty", col = 1 }, { key = "right", title = "Right", col = 2 }, { key = "more", title = "More", col = 2 } }
    local function draw() L:Begin(); foot = L:Cards(rows, CARDS, 10); L:End() end
    L = ns.ui.ChoiceLines(page, { width = 600, again = draw })
    draw()
    t:ok(L.grounds.n == 2 and L.heads.n == 2 and L.heads[1]:GetText() == "Left" and L.heads[2]:GetText() == "Right", "two cards with something in them")
    local a, b = L.grounds[1], L.grounds[2]
    t:near(a:GetHeight(), K.top + K.head + L.row + K.foot, 0.01, "one line high, and its heading")
    t:near(b:GetHeight() - a:GetHeight(), L.row, 0.01, "the other a line more")
    t:near(a:GetWidth(), b:GetWidth(), 0.01, "equally wide")
    t:near(b:GetLeft() - a:GetRight(), K.gap, 0.01, "side by side")
    t:near(foot, 10 + b:GetHeight(), 0.01, "where the next thing goes: under the higher one")
    t:near(L:CardsHigh(rows, CARDS), foot - 10, 0.01, "as it says beforehand")
    for _, d in ipairs({ { L:Find("one", "b"), a, "one" }, { L:Find("two", "b"), b, "two" }, { L:Find("tick"), b, "the tick" } }) do
        local c, g = d[1], d[2]
        t:ok(c:GetLeft() >= g:GetLeft() and c:GetRight() <= g:GetRight() and c:GetTop() <= g:GetTop() + 2 and c:GetBottom() >= g:GetBottom() - 2, d[3] .. " stands in its card")
    end
    t:eq(L.labels.n, 2, "a label the heading says already isn't said twice")
    press(t, L:Find("one", "b"), "B")
    press(t, L:Find("tick"), "the tick")
    t:ok(v == "b" and on and L:Find("one", "b"):GetChecked() and L:Find("tick"):GetChecked(), "a click works as on any line")
    rows[4] = row("three", "more")
    draw()
    t:eq(L.grounds.n, 3, "one more")
    t:near(L.grounds[3]:GetLeft(), b:GetLeft(), 0.01, "in the same column: nobody changes sides")
    t:near(b:GetBottom() - L.grounds[3]:GetTop(), K.gap, 0.01, "under the others of it")
    rows = { rows[1] }
    draw()
    t:ok(a:IsShown() and not b:IsShown() and not L.grounds[3]:IsShown() and not L.heads[2]:IsShown(), "a card that's gone is away, its heading too")
    page:Hide()
end)

ns:Register("test", "ui: every choice of the unit frames' and the nameplates' page stands in one of its cards, and all of it fits (26.53.239)", function(t)
    local PG, X, back = ns.framePage, ns.plateThreat.sample, ns.tests.HudWas()
    local picked, more = PG.picked, PG.more
    local function all(rows, cards, what, from)
        local there = {}
        for _, c in ipairs(cards) do there[c.key] = true end
        for i = from, #rows do t:ok(there[rows[i].card], what .. ": " .. tostring(rows[i].key or rows[i].label or i) .. " has a card") end
    end
    local ok, err = pcall(function()
        PG.Open("player")
        PG.more = true
        for _, k in ipairs({ PG.ALL, "player", "target", "targettarget", "pet", "party", "partypet", "raid", "boss" }) do
            PG.Pick(k)
            local rows, L = PG.Rows(), PG.page.lines
            all(rows, PG.Cards(), k, 1)
            local low = PG.BOX_Y + PG.page.box:GetHeight() + 10 + L:CardsHigh(rows, PG.Cards())
            t:ok(low <= PG.H - PG.FOOT + 10.01, k .. ": clear of the buttons under it: " .. low)
            t:ok(PG.page.box:GetHeight() >= PG.BOX_LEAST, k .. ": room for the sample")
        end
        ns.editPanes.Show("plates")
        all(X.Rows(), X.CARDS, "nameplates", 2)
    end)
    PG.picked, PG.more = picked, more
    ns.editPanes.Close()
    back()
    if not ok then error(err, 0) end
end)
