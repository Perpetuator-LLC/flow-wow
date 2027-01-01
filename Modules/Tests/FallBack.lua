-- Self-tests for falling back to the game (Modules/FallBack.lua, 26.53.171): each part of Flow that takes the place of something
-- of the game's is broken on purpose, and the game's has to be back. Same harness as Modules/Tests.lua.
-- While a test runs nothing is said in chat and what has fallen back for the player is put aside (the testAside "fall back").

local _, ns = ...
local with = ns.tests.With
local FB = ns.fallBack

-- Breaks a part, by an error with no file in it (one with a file would be kept on the player's problems list).
local function broken() error("broken on purpose", 0) end
-- So that the next slip is the one too many. (A test can't wait for the clock.)
local function nearly(key)
    local now, d, at = GetTime(), ns:Get("fallBack", key) or {}, {}
    for i = (d.many or FB.MANY) - 1, 1, -1 do at[#at + 1] = now - 2 * i end
    FB.slips[key] = at
end

ns:Register("test", "fall back: too many slips and the game's part is back, each step by itself, said once", function(t)
    t:ok(not FB.TooMany({}, 100, 3, 60), "one slip: it goes on")
    t:ok(not FB.TooMany({ 10, 99.5 }, 100, 3, 60), "ten a second are one, or nothing would get a second try")
    t:ok(not FB.TooMany({ 10, 30 }, 100, 3, 60), "long ago: not counted")
    t:ok(FB.TooMany({ 50, 70 }, 100, 3, 60), "three within the minute: too many")
    local did, said = {}, {}
    local d = { name = "A made-up part", back = {
        { "one that errors", function() did[#did + 1] = "first"; broken() end },
        { "the game's part", function() did[#did + 1] = "second"; t:ok(FB.IsDown("made up"), "it knows it's down by then") end },
        { "allowed in a fight", function() did[#did + 1] = "third" end, fight = true },
    } }
    with(ns, "Get", function(_, kind, key) return kind == "fallBack" and key == "made up" and d or nil end, function()
        FB.say = function(words) said[#said + 1] = words end
        FB.OnPurpose(function()
            local ok, a, b = FB.Run("made up", function(x, y) return y, x end, 1, 2)
            t:ok(ok and a == 2 and b == 1, "nothing wrong: what it gives comes through")
            t:ok(not FB.Run("made up", broken) and not FB.IsDown("made up") and #did == 0, "one slip: it goes on")
            t:ok(not FB.Try("made up", broken) and not FB.IsDown("made up"), "a part it can do without: never more than noted")
            nearly("made up")
            FB.fight = true
            FB.Run("made up", broken)
            t:eq(table.concat(did, " "), "third", "in a fight: what may change in one at once")
            for i = 1, 2 do ns.afterCombat.RunOne("fallBack:made up:" .. i) end
            t:eq(table.concat(did, " "), "third first second", "the rest after it, and a step that errors keeps none from being done")
            local ran = false
            t:ok(FB.Run("made up", function() ran = true end) == false and not ran, "it isn't run any more")
            FB.Must("made up", broken)
            FB.Fail("made up", "again")
            t:eq(#said, 1, "said once")
            t:eq(said[1], "A made-up part had an error, so you're seeing the game's own. /reload tries Flow's again.", "in plain words")
        end)
    end)
    local lines = table.concat(FB.Lines(), "\n")
    t:ok(lines:find("made up: THE GAME'S OWN IS BACK", 1, true) and lines:find("broken on purpose", 1, true), "the diagnostics say so, with the error")
end)

ns:Register("test", "fall back: a part that isn't in the game's place now only notes its error; every one has words and steps", function(t)
    local d, ran = { back = { { "x", function() t:ok(false, "nothing to give back") end } }, stands = function() return false end, goesOn = true }, 0
    with(ns, "Get", function() return d end, function() FB.OnPurpose(function()
        FB.Must("made up", broken)
        t:ok(not FB.IsDown("made up") and FB.noted["made up"], "noted, and nothing more")
        d.stands, d.back = nil, {}
        FB.Must("made up", broken)
        FB.Run("made up", function() ran = ran + 1 end)
        t:ok(FB.IsDown("made up") and ran == 1, "goesOn: still run, beside the game's")
    end) end)
    for key, def in ns:Each("fallBack") do
        local words = FB.Words(def, key)
        t:ok((def.name or def.words) and words:find("had an error", 1, true) and not words:find("restart", 1, true), key .. ": says what happened")
        for i, step in ipairs(def.back or {}) do t:ok(type(step[1]) == "string" and type(step[2]) == "function", key .. ": step " .. i) end
    end
end)

ns:Register("test", "fall back: looting breaks: the game's Auto Loot is on again, and this corpse is looted", function(t)
    local L, auto, all = ns.lootFilter, {}, 0
    with(ns.db, "loot", { skipJunk = true, auto = true }, function() with(L, "GameAuto", function(on) auto[#auto + 1] = tostring(on) end, function()
        with(L, "TakeAll", function() all = all + 1 end, function() with(L, "ShouldClose", broken, function()
            FB.OnPurpose(L.Opened)
            t:eq(table.concat(auto, " "), "true", "the game loots again")
            t:eq(all, 1, "and what lies there is taken")
            L.Opened()
            t:eq(all, 1, "Flow's loots no more until a /reload")
            L:SetEnabled(false)
            t:eq(table.concat(auto, " "), "true true", "switched off: the game's as you had it")
            with(ns, "Print", function() end, function() L:SetEnabled(true) end)
            t:eq(table.concat(auto, " "), "true true", "on again before the /reload: the game's isn't switched off with nobody to loot")
        end) end)
    end) end)
    FB.down.loot = nil
    with(ns.db, "loot", { skipJunk = true, auto = false }, function() with(L, "GameAuto", function(on) auto[#auto + 1] = tostring(on) end, function()
        with(L, "TakeAll", function() all = all + 1 end, function()
            FB.OnPurpose(FB.Fail, "loot", "broken on purpose")
            t:ok(auto[#auto] == "false" and all == 1, "you loot by hand: so it stays")
        end)
    end) end)
end)

-- Every feature with keys of Flow's over yours.
ns:Register("test", "fall back: a button breaks: its keys are yours again, and nothing of Flow's takes them back", function(t)
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local B, n = ns.binds, 0
    for i, o in ipairs(B.owners) do
        if o.feature then
            n = n + 1
            local key = "ALT-CTRL-SHIFT-F" .. i
            FB.down[o.feature] = nil
            B.Click(o, true, key, "FlowEmptyPress", "LeftButton")
            t:ok(o.list[key] ~= nil, o.name .. ": bound")
            t:ok(ns:Get("fallBack", o.feature) ~= nil, o.feature .. ": says how it falls back")
            FB.OnPurpose(FB.Fail, o.feature, "broken on purpose")
            t:eq(next(o.list), nil, o.name .. ": none of its keys is Flow's")
            B.Click(o, true, key, "FlowEmptyPress", "LeftButton")
            t:eq(next(o.list), nil, o.name .. ": nor is one bound again")
        end
    end
    t:ok(n >= 5, "button 1, button 2 and its presses, buttons 3 and 4, Flow Look: " .. n)
end)

ns:Register("test", "fall back: button 1 at the pull: a broken part costs its press, a broken key gives the key back", function(t)
    local C = ns.cast
    if InCombatLockdown() or not C.built then t:ok(true, "in a fight, or no button yet: not looked at") return end
    with(ns.db.cast, "key", "ALT-CTRL-SHIFT-F9", function()
        C:ApplyKey()
        t:eq(#C:Keys() > 0, true, "the key is Flow's")
        FB.OnPurpose(function()
            local locked = false
            with(C, "SetFightQueue", broken, function() with(C, "_lockKey", function() locked = true end, function() C.Pull() end) end)
            t:ok(locked and not FB.IsDown("button 1") and FB.noted["button 1"], "the presses broke: the key is set all the same")
            with(C, "_lockKey", broken, function() C.Pull() end)
        end)
        t:ok(FB.IsDown("button 1"), "the key itself broke: no second try, the fight is on")
        t:eq(#C:Keys(), 0, "it's yours")
        C:ApplyKey()
        for _, o in ipairs(ns.binds.owners) do if o.feature == "button 1" then t:eq(next(o.list), nil, "and stays yours") end end
    end)
end)

ns:Register("test", "fall back: no spell can be chosen for an error, again and again: button 1's key is yours", function(t)
    local E = ns.rotation
    if InCombatLockdown() or not ns.db.rotation.enabled then t:ok(true, "in a fight, or off: not looked at") return end
    local err, at, shown, stays = E.lastError, E.lastErrorAt, E.shown, E.stays
    nearly("button 1")
    with(ns, "actions", nil, function() with(ns.buffButton, "RestKey", nil, function() with(ns.keyStays, "Now", function() end, function()
        with(ns.buttonPins, "KeyStep", nil, function() with(ns.fightOrder, "KeyStep", nil, function() with(E, "Evaluate", broken, function()
            FB.OnPurpose(E._Tick)
        end) end) end)
    end) end) end)
    t:eq(E.shown, nil, "nothing on the key")
    t:ok(FB.IsDown("button 1"), "so it's yours again")
    E.lastError, E.lastErrorAt, E.shown, E.stays = err, at, shown, stays
    E.Poke()
end)

ns:Register("test", "fall back: a window that waits for a key breaks: your keyboard is yours again", function(t)
    local U = ns.ui
    for _, whileShown in ipairs({ true, false }) do
        FB.told.keys = nil
        local f, closed = CreateFrame("Frame", nil, UIParent), 0
        f:Hide()
        U.CatchKeys(f, { onKey = broken, whileShown = whileShown or nil, letGo = not whileShown and function() closed = closed + 1 end or nil })
        f:Show()
        U.Catch(f, true)
        t:ok(f:IsKeyboardEnabled(), "it has the keyboard")
        FB.OnPurpose(f:GetScript("OnKeyDown"), f, "ESCAPE")
        t:ok(not f:IsKeyboardEnabled() and U.Catching(f) == false, "the key broke it: let go of")
        U.LookKeys()
        t:ok(not f:IsKeyboardEnabled(), "and not taken again at the next look")
        if whileShown then t:ok(not f:IsShown(), "it closes") else t:eq(closed, 1, "what it belongs to closes") end
        t:eq(FB.told.keys, U.BROKE, "said in chat")
        f:Hide()
    end
end)

-- A frame that is a plain table, as Fade.lua asks of one.
local function plain(alpha, parent, ignore)
    local f = { alpha = alpha or 1, mouse = true, shown = true, ignore = ignore or false, kids = {} }
    function f:GetParent() return parent end
    function f:GetChildren() return unpack(self.kids) end
    function f:IsIgnoringParentAlpha() return self.ignore end
    function f:SetIgnoreParentAlpha(on) self.ignore = on end
    if parent then parent.kids[#parent.kids + 1] = f end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha = a end
    function f:IsMouseEnabled() return self.mouse end
    function f:EnableMouse(on) self.mouse = on end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    return f
end

ns:Register("test", "fall back: the game's frames come back in sight at once, in a fight too, and their mouse after it", function(t)
    local fight, slips = false, {}
    local frames = { A = plain(0.8), B = plain(), C = plain() }
    local K = ns.fade.New({ get = function(n) return frames[n] end, fight = function() return fight end, slip = function(e) slips[#slips + 1] = e end })
    K.Set("one", { "A", "B" }, true)
    K.Set("two", { "B", "C" }, true)
    t:ok(frames.A.alpha == 0 and frames.C.alpha == 0 and not frames.A.mouse, "out of sight")
    fight = true
    K.Give("one")
    t:ok(frames.A.alpha == 0.8 and not frames.A.mouse, "given back in a fight: in sight, its mouse can't change yet")
    t:ok(frames.B.alpha == 0, "one that another part still stands in for stays away")
    K.Look()
    t:eq(frames.A.alpha, 0.8, "the next look leaves it in sight")
    fight = false
    K.Apply(true)
    t:ok(frames.A.alpha == 0.8 and frames.A.mouse, "after the fight: whole")
    -- One that errors as it's put back doesn't keep the others away.
    for _, n in ipairs({ "B", "C" }) do
        setmetatable(frames[n], { __index = function(_, k) if k == "GetAlpha" then return nil end end })
    end
    frames.B.EnableMouse = nil
    setmetatable(frames.B, { __index = function(_, k) if k == "EnableMouse" then broken() end end })
    K.Give()
    t:ok(frames.B.alpha == 1 and frames.C.alpha == 1 and frames.C.mouse, "both in sight, and the other whole")
    t:ok(#slips > 0, "the error is told of")
    K.Set("one", { "A" }, true)
    t:eq(frames.A.alpha, 0, "asked again: away again")
end)

ns:Register("test", "fall back: one of several frames given back alone; an error in the look for help tips stops none", function(t)
    local fight, slips, tips = false, 0, nil
    local frames = { A = plain(), B = plain() }
    local K = ns.fade.New({ get = function(n) return frames[n] end, fight = function() return fight end,
        slip = function() slips = slips + 1 end, held = function() if tips then tips() end end })
    local names = { "A", "B" }
    K.Set("frames", names, true, { deep = true })
    fight = true
    K.Give("frames", { "A" })
    t:ok(frames.A.alpha == 1 and frames.B.alpha == 0, "the one that broke is in sight, the other stays away")
    t:eq(#names, 2, "the list it was asked with isn't changed")
    fight, tips = false, broken
    K.Apply(true)
    t:ok(frames.A.mouse and frames.B.alpha == 0 and not frames.B.mouse, "after the fight its mouse too, though the look for tips errors")
    t:ok(slips > 0, "which is told of")
    K.Give()
    t:ok(frames.B.alpha == 1 and frames.B.mouse, "and the other one whole")
end)

-- (What the unit frames' session found: your pet's frame sits in yours, your target's target in your target's.)
ns:Register("test", "fall back: a frame given back inside one that stays away is seen, in a fight and out of one, and tied again after", function(t)
    for _, inFight in ipairs({ true, false }) do
        local fight, when = false, inFight and "in a fight: " or "out of one: "
        local you = plain()
        local pet, loose = plain(1, you), plain(1, you, true)
        local frames = { You = you, Pet = pet }
        local K = ns.fade.New({ get = function(n) return frames[n] end, fight = function() return fight end })
        K.Set("frames", { "You", "Pet" }, true, { deep = true })
        t:ok(you.alpha == 0 and pet.alpha == 0 and not loose.ignore, when .. "all away, the part that goes its own way too")
        fight = inFight
        K.Give("frames", { "Pet" })
        t:ok(pet.alpha == 1 and pet.ignore and you.alpha == 0, when .. "the pet's shows, yours doesn't")
        for _ = 1, 6 do K.Look() end
        fight = false
        K.Apply(true)
        t:ok(pet.alpha == 1 and pet.ignore and pet.mouse and you.alpha == 0 and not you.mouse, when .. "and goes on so, with its clicks")
        fight = inFight
        K.Give("frames")
        t:ok(you.alpha == 1 and loose.ignore, when .. "yours too: in sight at once with its own part")
        fight = false
        K.Apply(true)
        t:ok(you.mouse and not pet.ignore and loose.ignore and #K.Changed() == 0, when .. "all as they were")
    end
end)

ns:Register("test", "fall back: Flow Top Bar breaks: the minimap, the bags, the bars and what it moved are the game's again", function(t)
    local IB, did = ns.infoBar, {}
    local function note(word) return function(a) did[word .. (type(a) == "string" and a or "")] = true end end
    with(ns.db, "screen", { infoBar = true }, function() with(ns.fade, "Give", note("fade:"), function() with(IB, "PopMove", note("place"), function()
        with(IB, "ApplyPush", note("push"), function() with(IB, "PutAway", note("bar"), function()
            t:ok(IB.Shown(), "the bar is on")
            FB.OnPurpose(function()
                with(IB, "Tick", broken, function() FB.Run("top bar", IB.Tick) end)
                t:ok(IB.Shown() and next(did) == nil, "one slip: it goes on")
                nearly("top bar")
                with(IB, "Tick", broken, function() FB.Run("top bar", IB.Tick) end)
            end)
        end) end)
    end) end)
        for _, k in ipairs({ "fade:infoBarMiniPop", "fade:infoBarBags", "fade:infoBarXP", "fade:infoBarAddonButtons", "place", "push", "bar" }) do
            t:ok(did[k], k .. ": given back")
        end
        t:ok(not IB.Shown() and not IB.PopFade("popup", IB.Shown(), false), "and nothing is put out of sight again")
    end)
end)

ns:Register("test", "fall back: the Flow Tracker breaks: the quest tracker you had hidden for it shows again", function(t)
    local RT, f = ns.routeTracker, plain(0)
    f.shown = false
    with(RT, "_gameTracker", function() return f end, function() with(RT, "_draw", broken, function()
        with(ns.db.tracker, "gameTracker", nil, function()
            nearly("tracker")
            FB.OnPurpose(RT.Refresh, RT)
            t:ok(not FB.IsDown("tracker") and not f.shown, "left to the game all along: nothing to give back")
        end)
        with(ns.db.tracker, "gameTracker", false, function()
            FB.noted.tracker = nil
            nearly("tracker")
            FB.OnPurpose(RT.Refresh, RT)
            t:ok(f.shown and f.alpha == 1, "in sight")
            RT.ApplyGameTracker(f)
            t:ok(f.shown, "and not hidden again at the next quest")
            t:eq(RT.GameTrackerWanted(), false, "what you chose is kept for after a /reload")
        end)
    end) end)
end)

ns:Register("test", "fall back: Flow's minimap border breaks: the game's is back", function(t)
    local M, piece = ns.minimapFrame, plain()
    with(M, "Stock", function() return { piece } end, function()
        local was = ns.db.nav.minimapFrame
        ns.db.nav.minimapFrame = nil
        M:Refresh()        -- (yours put away first, so the game's pieces are its own again)
        ns.db.nav.minimapFrame = true
        M:Refresh()
        t:ok(not piece.shown, "Flow's is up: the game's is hidden")
        with(M, "Draw", broken, function() FB.OnPurpose(M.Refresh, M) end)
        t:ok(piece.shown, "Flow's broke: the game's shows")
        M:Refresh()
        t:ok(piece.shown, "and isn't hidden again")
        FB.down["minimap frame"], ns.db.nav.minimapFrame = nil, was
    end)
    M:Refresh()
end)
