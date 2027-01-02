-- Self-tests for 0.35.941: where the game's roll window comes up, and moving it (Modules/Gear/RollWindow.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--   "I can't seem to move the roll window, where is it? how can I show it and move it?"
-- The game's own frames are never moved here: a frame of Flow's stands in for the one the game stacks
-- its rolls in (W.Anchor is Flow's own function).

local _, ns = ...

local with = ns.tests.With

local standIn
local function stand()
    if not standIn then
        standIn = CreateFrame("Frame", nil, UIParent)
        standIn:SetSize(200, 60)
        standIn:Hide()
    end
    -- (Nobody watches it: a test before this one that moved it left Flow's hook on its SetPoint.)
    standIn.SetPoint = nil
    ns.rollWindow.hooked[standIn] = nil
    standIn:ClearAllPoints()
    standIn:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 150)
    return standIn
end

-- Run fn(W, f, later) with Flow's saved spot put aside, a stand-in frame as the game's, no chat lines
-- and the timer collected in `later` (run by hand); all put back after.
local function sandbox(fight, fn)
    local W = ns.rollWindow
    local was, wasLast, wasWaiting, wasFail = ns.db.rollWindow, W.last, W.waiting, W.lastFail
    local stats = {}
    for k, v in pairs(W.stats) do stats[k] = v end
    local sampleWas = W.SampleShown()
    ns.db.rollWindow = {}
    local f = stand()
    W.orig[f] = nil
    local later = {}
    local ok, err = pcall(function()
        with(W, "Anchor", function() return f, "the stand-in" end, function()
        with(W, "InFight", function() return fight.on end, function()
        with(W, "Later", function(_, cb) later[#later + 1] = cb end, function()
        with(ns, "Print", function() end, function()
        with(ns.problems or {}, "Note", function() end, function()
            fn(W, f, later)
        end) end) end) end) end)
    end)
    ns.db.rollWindow, W.last, W.waiting, W.lastFail = was, wasLast, wasWaiting, wasFail
    for k, v in pairs(stats) do W.stats[k] = v end
    W.orig[f] = nil
    W.gaveUp = false
    if not sampleWas then W.ShowSample(false) elseif W.sample then W.PlaceSample() end
    if not ok then error(err, 0) end
end

ns:Register("test", "roll window: the saved spot, what to do with it, and where the sample stands", function(t)
    local W = ns.rollWindow
    t:eq(W.PlacedWords("BOTTOM", nil, "TOP", 0, 4), "BOTTOM to nil's TOP at 0, 4", "who placed it, in words (26.52.84)")
    t:ok(W.PlacedWords("BOTTOM", { GetName = function() return "TheRow" end }, "BOTTOM", 0, 4):find("TheRow", 1, true) ~= nil, "against a frame: its name")
    t:eq(W.Spot(nil), nil, "no saved data: no spot")
    t:eq(W.Spot({}), nil, "nothing saved: no spot")
    t:eq(W.Spot({ spot = { x = "a", y = 2 } }), nil, "a broken spot counts as none")
    local x, y = W.Spot({ spot = { x = 500, y = 300 } })
    t:ok(x == 500 and y == 300, "a saved spot is read back")
    t:eq(W.Plan(false, false, false), "none", "nothing saved: nothing is done")
    t:eq(W.Plan(false, true, true), "none", "nothing saved, in a fight: nothing either")
    t:eq(W.Plan(true, false, true), "move", "a spot, out of a fight: moved")
    t:eq(W.Plan(true, true, false), "move", "a spot, in a fight, a frame that isn't protected: moved")
    t:eq(W.Plan(true, true, true), "wait", "a spot, in a fight, a protected frame: waits for the fight to end")
    t:near(W.Off(100, 100, 103, 104), 5, 0.01, "how far off the spot")
    t:eq(W.Off(100, 100, nil, nil), nil, "a place the game won't say: not known")
    local sx, sy, why = W.SampleAt({ x = 10, y = 20 }, { x = 1, y = 2 }, { x = 3, y = 4 }, 1000, 800)
    t:ok(sx == 10 and sy == 20 and why == "yours", "the sample: at your spot first")
    sx, sy, why = W.SampleAt(nil, { x = 1, y = 2 }, { x = 3, y = 4 }, 1000, 800)
    t:ok(sx == 1 and sy == 2 and why == "seen", "else where the game last put a roll window")
    sx, sy, why = W.SampleAt(nil, nil, { x = 3, y = 4 }, 1000, 800)
    t:ok(sx == 3 and sy == 4 and why == "now", "else where the game's frame is now")
    sx, sy, why = W.SampleAt(nil, nil, nil, 1000, 800)
    t:ok(sx == 500 and sy == 160 and why == "guess", "else a guess, said to be one")
    for _, k in ipairs({ "yours", "seen", "now", "guess" }) do t:ok(W.WHY_WORDS[k] ~= nil, "words for " .. k) end
    local cx, cy = W.Clamp(-50, 900, 200, 80, 1000, 800)
    t:ok(cx == 100 and cy == 720, "the sample is kept on the screen")
    cx, cy = W.Clamp(400, 300, 200, 80, 1000, 800)
    t:ok(cx == 400 and cy == 300, "a spot on the screen is left alone")
end)

ns:Register("test", "roll window: an error while it's moved: it hangs where the game had it, so you can roll (26.53.171)", function(t)
    local FB = ns.fallBack
    sandbox({ on = false }, function(W)
        local f = CreateFrame("Frame", nil, UIParent)   -- (its own: what breaks it stays on it)
        f:SetSize(200, 60)
        f:Hide()
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 150)
        W.Anchor = function() return f, "the stand-in" end   -- (the sandbox puts it back)
        ns.db.rollWindow.spot = { x = 400, y = 300 }
        local place = f.SetPoint
        f.SetPoint = function(self, p, rel, rp, ...)
            if rp == "BOTTOMLEFT" then error("broken on purpose", 0) end
            return place(self, p, rel, rp, ...)
        end
        FB.OnPurpose(function() t:eq(W.Apply("test"), "failed", "it broke") end)
        local p, _, rp, _, y = f:GetPoint(1)
        t:ok(f:GetNumPoints() == 1 and p == "BOTTOM" and rp == "BOTTOM" and math.abs(y - 150) < 0.5, "on the game's own anchor again, never on none")
        t:eq(W.Apply("test"), "none", "and left there until a /reload")
        t:ok(W.Spot(ns.db.rollWindow) ~= nil, "your spot is kept")
        W.orig[f], W.hooked[f] = nil, nil
    end)
end)

ns:Register("test", "roll window: nothing saved = nothing touched; a spot moves it, a fight waits, Game's place undoes it", function(t)
    local fight = { on = false }
    sandbox(fight, function(W) ns.db.rollWindow.spot = { x = 410, y = 310 }; W.Apply("test") end)   -- (another that moved it, before this one)
    sandbox(fight, function(W, f, later)
        -- Nothing saved.
        t:eq(W.Apply("test"), "none", "no spot: nothing is done")
        local p, _, rp, _, y = f:GetPoint(1)
        t:ok(f:GetNumPoints() == 1 and p == "BOTTOM" and rp == "BOTTOM" and math.abs(y - 150) < 0.5, "the frame stands where the game put it")
        t:ok(W.hooked[f] == nil and W.orig[f] == nil, "and nothing of it is watched or remembered")
        local rec = W.Check(1000)
        t:ok(rec ~= nil and rec.askedX == nil and W.Spot(ns.db.rollWindow) == nil, "a roll with no spot only reads where it came up")
        -- A spot, in a fight, a protected frame: waits.
        ns.db.rollWindow.spot = { x = 400, y = 300 }
        fight.on = true
        with(W, "Protected", function() return true end, function()
            t:eq(W.Apply("test"), "wait", "in a fight, protected: left alone")
            t:ok(W.waiting == true and f:GetNumPoints() == 1 and select(3, f:GetPoint(1)) == "BOTTOM", "it waits and the frame isn't touched")
        end)
        fight.on = false
        -- Out of the fight: moved.
        local did = W.Apply("test")
        t:eq(did, "moved", "a spot: the frame is moved")
        local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
        local p2, rel2, rp2, x2, y2 = f:GetPoint(1)
        t:ok(f:GetNumPoints() == 1 and p2 == "BOTTOM" and rel2 == UIParent and rp2 == "BOTTOMLEFT", "its bottom, from the screen's bottom left")
        t:ok(math.abs(x2 - 400 * k) < 0.5 and math.abs(y2 - 300 * k) < 0.5, "at your spot")
        t:ok(W.waiting == false and W.hooked[f] ~= nil, "no longer waiting; the frame is watched from now on")
        -- The game places it again: Flow puts it back, a frame later.
        f:ClearAllPoints()
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 150)
        if W.hooked[f] == true then
            t:ok(#later >= 1, "the game placed it again: Flow noticed")
            for _, cb in ipairs(later) do pcall(cb) end
            t:ok(select(3, f:GetPoint(1)) == "BOTTOMLEFT", "and put it back at your spot")
        end
        -- Game's place: the spot is forgotten and the game's own anchor is back.
        t:ok(W.PutBack() == true, "Game's place: there was a spot")
        t:eq(W.Spot(ns.db.rollWindow), nil, "the spot is forgotten")
        local p3, _, rp3, _, y3 = f:GetPoint(1)
        t:ok(p3 == "BOTTOM" and rp3 == "BOTTOM" and math.abs(y3 - 150) < 0.5, "the frame is back on the game's own anchor")
        t:eq(W.Apply("test"), "none", "and Flow touches nothing again")
        -- Saving rounds and moves at once.
        t:ok(W.Save(410.4, 299.6), "a spot is saved")
        t:ok(ns.db.rollWindow.spot.x == 410 and ns.db.rollWindow.spot.y == 300, "in whole units")
        t:ok(not W.Save("x", nil), "a spot that isn't numbers is refused")
        local lines = table.concat(W.Lines(), "\n")
        t:ok(lines:find("your spot: 410, 300", 1, true) ~= nil and lines:find("this session", 1, true) ~= nil, "the diagnostics say the spot and what was done")
        ns.db.rollWindow.spot = nil
        t:ok(table.concat(W.Lines(), "\n"):find("Flow touches nothing", 1, true) ~= nil, "and, with none, that Flow touches nothing")
    end)
end)

ns:Register("test", "click: Flow Edit Mode's Roll window entry shows the sample; Done hides it; the sample's Game's place and a drag", function(t)
    local E = ns.editMode
    if E.active or ns.rollWindow.SampleShown() then t:ok(true, "(edit mode or the sample is open: not tested now)") return end
    local entry
    for _, e in ipairs(E.Build()) do
        if e.sample and e.frame == "FlowRollWindowSample" then entry = e end
    end
    t:ok(entry ~= nil and entry.place == "On your screen", "Flow Edit Mode lists the roll window")
    if not entry then return end
    t:ok(entry.tip:find("Not checked in game yet", 1, true) ~= nil, "and says it isn't checked in game yet")
    local fight = { on = false }
    local wasSaved = ns.db.editMode
    ns.db.editMode = {}
    local ok, err = pcall(function()
        sandbox(fight, function(W, f)
            with(E, "InFight", function() return false end, function()
            with(E, "Later", function() end, function()
            with(E, "Build", function() return { entry } end, function()
                t:ok(E.Begin(), "edit mode opens")
                local s = W.sample
                t:ok(s ~= nil and s:IsShown() and s == _G.FlowRollWindowSample, "the sample shows: a frame of Flow's own")
                if not s then return end
                t:ok(s ~= f and s ~= _G.GroupLootContainer and s ~= _G.GroupLootFrame1, "not the game's frame")
                t:ok(s.bar ~= nil and s.bar.text:GetText():find("sample", 1, true) ~= nil, "titled as a sample")
                t:ok(s.why == "now" or s.why == "guess", "it stands where the game's frame is (or a guess, said to be one): " .. tostring(s.why))
                t:ok(not s.back:IsEnabled(), "Game's place is greyed with no spot saved")
                -- A drag: let go of somewhere else.
                s:ClearAllPoints()
                s:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", 420, 310)
                local okDrag = pcall(s:GetScript("OnDragStop"), s)
                t:ok(okDrag, "letting go of the sample runs")
                local x, y = W.Spot(ns.db.rollWindow)
                if x then
                    t:ok(math.abs(x - 420) <= 1 and math.abs(y - 310) <= 1, "its place is the saved spot")
                    t:ok(s.why == "yours" and s.back:IsEnabled(), "the sample says it's your spot, and Game's place can be clicked")
                    t:ok(select(3, f:GetPoint(1)) == "BOTTOMLEFT", "the frame the rolls stack in went there")
                else
                    t:ok(true, "(the game didn't say where the sample is: no spot saved)")
                    ns.db.rollWindow.spot = { x = 420, y = 310 }
                    W.PlaceSample()
                end
                -- Game's place, clicked.
                local okBack = pcall(s.back:GetScript("OnClick"), s.back)
                t:ok(okBack and W.Spot(ns.db.rollWindow) == nil, "Game's place forgets the spot")
                t:ok(s:IsShown() and s.why ~= "yours" and not s.back:IsEnabled(), "the sample goes back to the game's place")
                -- Done on Flow Edit Mode: a sample is never kept.
                local p = E.overlay and E.overlay.panel
                t:ok(p ~= nil, "edit mode's panel")
                if p then
                    local okD = pcall(p.done:GetScript("OnClick"), p.done)
                    t:ok(okD and not E.active and not s:IsShown(), "Done: edit mode closes and the sample goes")
                end
                -- Put back hides it too. (26.51.47: a fight starting no longer closes edit mode.)
                E.Begin()
                t:ok(s:IsShown(), "shown again in edit mode")
                E.PutBack()
                t:ok(not s:IsShown(), "Put back: the sample goes")
                -- /flow roll window, and the sample's own Done.
                local okC = pcall(ns.commands.roll, "window")
                t:ok(okC and s:IsShown(), "/flow roll window shows the sample")
                local okDone = pcall(s.done:GetScript("OnClick"), s.done)
                t:ok(okDone and not s:IsShown(), "the sample's Done hides it")
                ns.db.rollWindow.spot = { x = 300, y = 200 }
                pcall(ns.commands.roll, "window back")
                t:eq(W.Spot(ns.db.rollWindow), nil, "/flow roll window back forgets the spot")
            end) end) end)
        end)
    end)
    ns.db.editMode = wasSaved
    if not ok then error(err, 0) end
end)

-- Blocked actions: Flow goes near the game's roll frames. Reading them, and (with a spot) setting an
-- anchor and a secure hook, must leave the game's globals the game's.
ns:Register("test", "taint: the roll window's globals stay the game's; with no spot nothing of them is watched", function(t)
    local W = ns.rollWindow
    local okLines, lines = pcall(W.Lines)
    t:ok(okLines and type(lines) == "table" and #lines >= 4, "the diagnostics read the game's frames without an error")
    for _, name in ipairs({ "GroupLootContainer", "GroupLootFrame1", "GroupLootFrame2", "GroupLootFrame3", "GroupLootFrame4",
                            "GroupLootContainer_AddFrame", "GroupLootContainer_RemoveFrame", "GroupLootContainer_Update",
                            "GroupLootFrame_OpenNewFrame", "AlertFrame", "UIParentBottomManagedFrameContainer", "NUM_GROUP_LOOT_FRAMES" }) do
        if _G[name] ~= nil then
            local secure, by = issecurevariable(name)
            t:ok(secure ~= false, name .. " is still the game's" .. (secure == false and (" (tainted by " .. tostring(by) .. ")") or ""))
        end
    end
    local f = W.Anchor()
    if f then
        for _, k in ipairs({ "FlowRollWindow", "flow", "flowSpot", "ignoreFramePositionManager", "ignoreInLayout" }) do
            local secure, by = issecurevariable(f, k)
            t:ok(secure ~= false, "Flow wrote no " .. k .. " on the game's frame" .. (secure == false and (" (" .. tostring(by) .. ")") or ""))
        end
        if not W.Spot(ns.db.rollWindow) and W.stats.applied == 0 then
            t:ok(W.hooked[f] == nil and W.orig[f] == nil, "no spot saved: the game's frame isn't watched or remembered")
        end
    end
    t:ok(_G.FlowRollWindowSample == nil or _G.FlowRollWindowSample:GetParent() == UIParent, "the sample is Flow's own frame on the screen, not a child of the game's roll window")
end)
