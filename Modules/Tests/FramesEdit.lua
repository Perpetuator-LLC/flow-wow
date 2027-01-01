-- Self-tests for setting Flow Unit Frames up (26.53.205): one page for them and the nameplates wherever it's opened, every frame drawn as it
-- will look in edit mode, and nothing that runs out of a window.
-- Same harness as Modules/Tests.lua. The frames are plain ones in a world of their own (Tests/FramesBack.lua).

local _, ns = ...
local with, world = ns.tests.With, ns.tests.FrameWorld
local UF, C, S, AR, SM, PG = ns.unitFrames, ns.frameChoices, ns.plateSlim, ns.auraArea, ns.frameSample, ns.framePage


-- fn() with what the samples show, and the page, as they come; put back after.
local function asItComes(fn)
    local was, back = { SM.casting, SM.full, PG.picked, PG.more }, ns.tests.HudWas()
    SM.casting, SM.full = false, true
    local ok, err = pcall(fn)
    SM.casting, SM.full, PG.picked, PG.more = was[1], was[2], was[3], was[4]
    back()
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
        -- (26.53.224: with a health of the test's. Your own may be hidden, and then nothing read back from the bar can be compared.)
        with(AR, "Read", function(_, harm) return harm and own or {} end, function() with(UF, "Health", function() return 611, 777 end, function()
            C.Set("player", "debuffs", "top")
            UF.Apply()
            local f = w.frames.player
            local named, hp = f.draw.name:GetText(), 777
            t:eq(select(2, f.draw.health:GetMinMaxValues()), hp, "your health")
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
        end) end)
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

ns:Register("test", "frames in edit mode: it comes and goes a few frames at a time, and a fight in the middle does the rest at once (26.53.224)", function(t)
    asItComes(function() world(function(w)
        UF.Apply()
        t:eq(w.how.player, "unit", "as the game shows it")
        w.edit = true
        UF.LookAtEditing()
        local job = UF.turning
        t:ok(job ~= nil and w.how.player == "unit", "asked for, and nothing done in this frame yet")
        UF.LookAtEditing()
        t:ok(UF.turning == job, "looked at again meanwhile: still the one job")
        job.Rush()
        t:ok(UF.turning == nil and UF.editing and w.how.player == "stands" and w.how.boss5 == "stands", "done: every one stands")
        w.edit = false
        UF.LookAtEditing()
        job = UF.turning
        t:ok(job ~= nil, "and it ends the same way")
        UF.Apply(true)
        t:ok(UF.turning == nil and job.over and w.how.player == "unit" and w.how.boss5 == "unit", "a fight starts: all of it now, and the job is over")
    end) end)
end)

-- "A fight's start must be quick": in Flow Edit Mode as it began, all frames were dressed anew in it, 62 ms, and again as it ended.
ns:Register("test", "frames in edit mode: a fight's start only lets the game show them again, and its end does the rest a few at a time (26.53.259)", function(t)
    asItComes(function() world(function(w)
        w.edit, w.more = true, 3
        UF.LookAtEditing()
        UF.turning.Rush()
        t:ok(w.how.player == "stands" and w.how.party2 == "stands" and w.more < 0, "every one stands, the raid's made-up ones made one at a time")
        SM.casting = true
        local fits, draws = 0, 0
        local fit, all = UF.Fit, UF.Health
        with(UF, "Fit", function(...) fits = fits + 1; return fit(...) end, function()
            with(UF, "Health", function(...) draws = draws + 1; return all(...) end, UF.ToFight)
        end)
        t:ok(w.how.player == "unit" and w.how.target == "unit" and w.how.party2 == UF.PARTY:format("party2") or w.how.party2 == "unit", "the game shows them by itself again")
        t:ok(fits == 0 and draws == 0, "none placed, dressed or drawn in that moment: " .. fits .. ", " .. draws)
        t:ok(not UF.editing and not SM.casting and w.raidOut and UF.pending and w.away.TargetFrame, "edit mode's look is over, the rest waits, the game's stay away")
        w.fight = true
        UF.LookAtEditing()
        t:ok(UF.turning == nil, "nothing more of it in the fight")
        w.fight = false
        UF.Turn(true)
        local job = UF.turning
        t:ok(job ~= nil and w.how.player == "unit", "after it: in turns")
        job.Rush()
        t:ok(w.how.player == "stands" and not UF.pending and UF.turning == nil, "edit mode still open: they stand again")
        -- A choice made in the fight, half done as the next one starts: all of it at once, as ever.
        w.edit = false
        ns.db.screen.unitFrameShow = { target = false }
        UF.Turn(true)
        UF.ToFight()
        t:ok(UF.turning == nil and w.how.target == "gone" and not w.away.TargetFrame and w.how.player == "unit", "your target's switched off meanwhile: the game's is back before the fight")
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

ns:Register("test", "click: a frame clicked in Flow Edit Mode shows its choices in Flow HUD (26.53.205)", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P = ns.buttonEdit, ns.editPanes
    local was = BE.active
    asItComes(function() with(UF, "Apply", function() end, function()
        if not was then BE.Enter() end
        local h = CreateFrame("Frame", nil, UIParent)
        h:SetPoint("CENTER"); h:SetSize(20, 20)
        local handle = ns:MoveHandle(h, { name = "test", save = {}, edit = true, pane = "unitframes", paneAt = "party2" })
        handle:GetScript("OnMouseDown")(handle, "LeftButton")
        handle:GetScript("OnMouseUp")(handle, "LeftButton")
        ns.DropMoveHandle(handle); h:Hide()
        t:ok(P.Shown("unitframes") and PG.picked == "party" and PG.Shown(), "a party member clicked: the party's choices")
        local wide, high = P.frame:GetSize()
        P.Select("cooldowns")
        t:ok(not PG.Shown(), "another tab: that page is away")
        t:near(P.frame:GetWidth(), wide, 0.5, "the window as wide")
        t:near(P.frame:GetHeight(), high, 0.5, "and as high: nothing jumps")
        P.Select("unitframes")
        t:eq(PG.picked, "party", "and back: where it was")
    end) end)
    if not was and BE.active then BE.Leave() end
end)
