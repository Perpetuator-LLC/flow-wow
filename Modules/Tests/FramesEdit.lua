-- Self-tests for setting Flow Unit Frames up (26.53.205): one page for them and the nameplates wherever it's opened, every frame drawn as it
-- will look in edit mode, and nothing that runs out of a window.
-- Same harness as Modules/Tests.lua. The frames are plain ones in a world of their own (Tests/FramesBack.lua).

local _, ns = ...
local with, world = ns.tests.With, ns.tests.FrameWorld
local UF, C, S, AR, SM, PG = ns.unitFrames, ns.frameChoices, ns.plateSlim, ns.auraArea, ns.frameSample, ns.framePage
local X = ns.plateThreat.sample

-- fn() with what the samples show, and the page, as they come; put back after.
local function asItComes(fn)
    local was = { SM.casting, SM.full, X.Shown(), X.tab, PG.picked, PG.more }
    SM.casting, SM.full = false, true
    local ok, err = pcall(fn)
    SM.casting, SM.full, PG.picked, PG.more = was[1], was[2], was[5], was[6]
    X.Show(was[3], was[4])
    X.tab = was[4]
    if not ok then error(err, 0) end
end
local function icons(a)
    local n = 0
    for _, ic in ipairs(a.icons) do if ic:IsShown() then n = n + 1 end end
    return n
end

ns:Register("test", "frames in edit mode: where nobody is there, somebody made up, whole, with the frame's own name (26.53.205)", function(t)
    asItComes(function() world(function(w)
        w.edit = true
        C.Set("boss", "debuffs", "top"); C.Set("boss", "debuffCount", 12)
        UF.Apply()
        for unit, name in pairs({ boss3 = "Boss 3", party2 = "Party 2", focus = "Your focus" }) do
            local f = w.frames[unit]
            if f and not UnitExists(unit) then
                local p = f.draw
                t:eq(w.how[unit], "stands", unit .. ": stands")
                t:ok(p.name:IsShown() and p.name:GetText() == name, unit .. ": its name line says whose it is: " .. tostring(p.name:GetText()))
                t:near((p.name:GetTextColor()), UF.NAMED[1], 0.01, "in gold")
                t:ok(p.square.text ~= "" and p.health:GetValue() > 1, unit .. ": its level and its health are there")
            end
        end
        local boss, focus = w.frames.boss3, w.frames.focus
        if not UnitExists("boss3") then t:eq(icons(boss.areas[1]), 12, "as many debuffs as it may have") end
        if not UnitExists("focus") then t:ok(focus.draw.picture and focus.draw.picture.shows, "its picture too") end
        SM.SetFull(false)
        if not UnitExists("boss3") then t:eq(icons(boss.areas[1]), SM.USUAL, "a few, when that's what you want to see") end
        w.edit = false
        UF.Apply()
        t:ok(icons(boss.areas[1]) == 0 and not boss.posed, "edit mode over: nothing made up is left")
    end) end)
end)

ns:Register("test", "frames in edit mode: somebody who is there is drawn as they are, made-up debuffs after their own (26.53.205)", function(t)
    asItComes(function() world(function(w)
        local own = { { icon = 11, count = 0, duration = 0, expires = 0, kind = "Magic" } }
        with(AR, "Read", function(_, harm) return harm and own or {} end, function()
            C.Set("player", "debuffs", "top")
            UF.Apply()
            local f = w.frames.player
            local named, hp = f.draw.name:GetText(), select(2, f.draw.health:GetMinMaxValues())
            w.edit = true
            UF.Apply()
            t:eq(f.draw.name:GetText(), "You", "which one it is")
            t:eq(select(2, f.draw.health:GetMinMaxValues()), hp, "your own health")
            t:ok(f.areas[1].icons[1].aura == own[1] and icons(f.areas[1]) == C.Get("player", "debuffCount"), "your own debuff first, then to the most there may be")
            f.listen:GetScript("OnEvent")(f.listen, "UNIT_NAME_UPDATE", "player")
            t:eq(f.draw.name:GetText(), "You", "an event of yours: still")
            w.edit = false
            UF.Apply()
            t:ok(f.draw.name:GetText() == named and icons(f.areas[1]) == 1, "edit mode over: you, and what's really on you")
        end)
    end) end)
end)

ns:Register("test", "frames in edit mode: Casting casts on every frame that has a cast bar, and ends with edit mode (26.53.205)", function(t)
    asItComes(function() world(function(w)
        w.edit = true
        UF.Apply()
        SM.SetCasting(true)
        local you, pet, boss = w.frames.player.draw, w.frames.pet.draw, w.frames.boss1.draw
        t:ok(S.Casting(you) and S.Casting(boss) and not S.Casting(pet), "you and a boss, not your pet")
        t:ok(you.name:IsShown() and you.name:GetText() == "You", "and the name stays")
        SM.SetCasting(false)
        t:ok(not S.Casting(boss), "off again")
        SM.SetCasting(true)
        w.edit = false
        UF.Apply()
        t:ok(not S.Casting(boss) and not SM.casting, "over with edit mode")
    end) end)
end)

ns:Register("test", "frames in edit mode: an error in the made-up ones takes no frame away", function(t)
    asItComes(function() world(function(w)
        w.edit = true
        with(SM, "Fill", function() error("broken on purpose") end, UF.Apply)
        t:ok(next(ns.frameBack.off) == nil and w.how.player == "stands" and #w.said == 0, "every frame stands, nothing is given back")
        t:ok(#w.noted > 0, "and it's on the problems list")
        w.edit = false
        UF.Apply()
        t:ok(w.how.player == "unit" and w.frames.player.draw.name:GetText() ~= "You", "and edit mode ends as ever")
    end) end)
end)

ns:Register("test", "frames in edit mode: a handle lets the frame be seen, and the one under the mouse stands out", function(t)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER"); f:SetSize(100, 30)
    local tag
    local h = ns:MoveHandle(f, { name = "test", title = "Party 2", light = true, tag = function() return tag end, edit = true, save = {} })
    local ok, err = pcall(function()
        h:Paint(false)
        local thin = h.edge[1]:GetHeight()
        h:Paint(true)
        t:ok(h.edge[1]:GetHeight() > thin, "a bolder outline with the mouse on it")
        h:Tag()
        t:eq(h.tag, nil, "nothing over it: its own name line says it")
        tag = "Your raid"
        h:Tag()
        t:ok(h.tag:IsShown() and h.tag:GetText() == "Your raid", "a name over it where there's none in it")
        tag = nil
        h:Tag()
        t:ok(not h.tag:IsShown(), "and away again")
    end)
    ns.DropMoveHandle(h); f:Hide()
    if not ok then error(err, 0) end
    t:ok(UF.Tag("raid", { draw = nil }) == "Your raid" and UF.Tag("party1", {}) == nil, "a raid's has one")
end)

ns:Register("test", "click: one page for nameplates and unit frames: in its own window, and in Flow Edit Mode's (26.53.205)", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P, V = ns.buttonEdit, ns.editPanes, ns.buttonsView
    local was = BE.active
    if was then BE.Leave() end
    asItComes(function() with(UF, "Apply", function() end, function()
        X.Show(true, "plates")
        local body = X.body
        t:ok(X.frame:IsShown() and X.Shown() and body:GetParent() == X.frame and body.move:IsShown(), "its own window, with a button to where they're moved")
        t:runs("Move them", body.move:GetScript("OnClick"), body.move)
        local f = V._Frame()
        t:ok(BE.active and P.selected == "unitframes" and X.body == body and body:GetParent() == f.pane and X.Shown() and not X.frame:IsShown(), "Flow Edit Mode: the same page in its window, the other one gone")
        t:ok(X.tab == "plates" and not body.move:IsShown() and f.pane.done:IsShown(), "where it was, and Done in that corner")
        -- A click on a frame's handle: that frame's choices.
        local h = CreateFrame("Frame", nil, UIParent)
        h:SetPoint("CENTER"); h:SetSize(20, 20)
        local handle = ns:MoveHandle(h, { name = "test", save = {}, edit = true, pane = "unitframes", paneAt = "party2" })
        handle:GetScript("OnMouseDown")(handle, "LeftButton")
        handle:GetScript("OnMouseUp")(handle, "LeftButton")
        ns.DropMoveHandle(handle); h:Hide()
        t:ok(X.tab == "units" and PG.picked == "party" and PG.Shown() and f.head.text:GetText() == "Flow Unit Frames", "a party member clicked: the party's choices")
        local wide = f:GetWidth()
        f.switch.cooldowns:GetScript("OnClick")(f.switch.cooldowns)
        t:ok(not X.Shown() and f:GetWidth() < wide and f.pane.grows[1]:IsShown(), "Cooldowns: the page away, the window in its own size")
        X.Show(true, "units")
        t:ok(P.selected == "unitframes" and X.Shown() and not X.frame:IsShown(), "/flow frames in Flow Edit Mode: there, no second window")
        X.Show(false)
        t:ok(P.selected == "buttons" and not f.pane:IsShown(), "and closed: the buttons")
        t:near(f:GetWidth(), V.WIDTH, 0.5, "as wide as they are")
        BE.Leave()
        X.Show(true, "units")
        t:ok(X.frame:IsShown() and body:GetParent() == X.frame and X.Shown(), "after Flow Edit Mode: its own window again")
    end) end)
    if BE.active and not was then BE.Leave() elseif was and not BE.active then BE.Enter() end
end)

ns:Register("test", "click: nothing runs out of Flow Edit Mode's window, whatever is picked, and every pane fits the lowest screen (26.53.205)", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P, V = ns.buttonEdit, ns.editPanes, ns.buttonsView
    local was = BE.active
    asItComes(function() with(UF, "Apply", function() end, function()
        if not was then BE.Enter() end
        local f = V._Frame()
        -- (The page with the most on it: every kind, with More.)
        PG.more = true
        local longest, most = PG.ALL, 0
        for _, k in ipairs(C.KINDS) do
            for _, key in ipairs({ "debuffs", "buffs" }) do C.Set(k.key, key, "top") end
            C.Set(k.key, "buffWhich", "all")
            PG.picked = k.key
            local n = PG.Lines(PG.Rows())
            if n > most then longest, most = k.key, n end
        end
        t:ok(PG.BOX_Y + PG.BOX_LEAST + 10 + most * PG.ROW + PG.FOOT <= PG.H, most .. " lines and the sample fit the page: " .. longest)
        for _, d in ipairs(P.List()) do
            for _, at in ipairs(d.key == "unitframes" and { "plates", longest } or { false }) do
                P.Select(d.key, at or nil)
                local out = P.Outside(f)
                t:ok(#out == 0, d.key .. ": " .. (out[1] and string.format("\"%s\" %d outside", out[1][1], out[1][2]) or "all inside"))
                t:ok(f:GetHeight() <= V.MAX_H and f:GetWidth() <= 1024, string.format("%s: %d x %d fits a screen of 1024 x 768", d.key, f:GetWidth(), f:GetHeight()))
            end
        end
        -- (And what runs out is seen.)
        local far = f.pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        far:SetPoint("TOPLEFT", f.pane, "BOTTOMLEFT", 10, -20)
        far:SetText("too low")
        t:ok((P.Outside(f)[1] or {})[1] == "too low", "one that runs out is named")
        far:Hide()
        P.Select("buttons")
    end) end)
    if not was and BE.active then BE.Leave() end
end)

ns:Register("test", "edit window: its right end and its top stay as it changes size, and a list longer than the screen gets another column", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local P, BE, V = ns.editPanes, ns.buttonEdit, ns.buttonsView
    local x, y = P.Spot(1000, 700, 600, 400, 1600, 900)
    t:ok(x == 400 and y == 700, "room: both stay")
    x, y = P.Spot(500, 300, 600, 400, 1600, 900)
    t:ok(x == 0 and y == 400, "none: only as far as it takes to be on the screen")
    local at, lines = PG.Flow({ 100, 100, 100 }, 10, 220)
    t:ok(lines == 2 and at[2][1] == 110 and at[3][1] == 10 and at[3][2] == 2, "ticks go on in the next line")
    local def, was = ns:Get("editPane", "cooldowns"), BE.active
    local rows = {}
    for i = 1, 60 do rows[i] = { text = "Row " .. i, func = function() end } end
    asItComes(function() with(def, "rows", function() return rows end, function()
        if not was then BE.Enter() end
        P.Select("cooldowns")
        local f = V._Frame()
        t:ok(#P.Outside(f) == 0 and f:GetHeight() <= V.MAX_H and f:GetWidth() > V.WIDTH, "sixty rows: all of them in it")
        P.Select("buttons")
    end) end)
    if not was and BE.active then BE.Leave() end
end)
