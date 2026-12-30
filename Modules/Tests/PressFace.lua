-------------------------------------------------------------------------------
-- Flow - Tests/PressFace.lua
-- (0.35.992) One face for every press, and one mark: the sparks, on the press to use now.
-------------------------------------------------------------------------------
local _, ns = ...

ns:Register("test", "buttons: every press face has each part", function(t)
    local PF, CE = ns.pressFace, ns.castEdge
    t:eq(#PF.PARTS, 8, "picture, timer, sweep, power, cast, sparks, swing (0.35.1044), queue (26.53.62)")
    t:eq(#PF.Missing({ picture = 1, timer = 1, sweep = 1, power = 1, cast = 1, sparks = 1, swing = 1, queue = 1 }), 0, "a whole face lacks nothing")
    t:eq(table.concat(PF.Missing({ picture = 1, timer = 1, sweep = 1 }), ","), "power,cast,sparks,swing,queue", "a bare one: named, in order")
    t:eq(#PF.Missing(nil), 8, "no face: everything")
    if InCombatLockdown() then return end   -- (the parts are made out of a fight)
    local ok, n, lacking = pcall(PF.EnsureAll)
    t:ok(ok, "every face is made whole without error: " .. tostring(n))
    if not ok then return end
    local faces = PF.Faces()
    for id, frame in pairs(faces) do
        local miss = PF.Missing(PF.PartsOf(frame, CE._bars))
        t:eq(table.concat(miss, ","), "", "face " .. id .. " has every part")
    end
    t:ok(next(lacking) == nil, "none left lacking")
    -- The keys themselves, whenever their button is built: the ones that had no countdown or bar.
    for b, name in ipairs(ns.fightMark.HOSTS) do
        if _G[name] then t:ok(faces[b .. ":key"] == _G[name], "button " .. b .. "'s own picture is a face") end
    end
    t:ok(pcall(PF.Lines), "its diagnostics line")
end)

ns:Register("test", "buttons: the cast bar is on the faces that hold the spell being cast", function(t)
    local CE = ns.castEdge
    local a, b, c, one = { faceSpell = "Wrath" }, { faceSpell = "Moonfire" }, { faceSpell = "Wrath" }, {}
    local all = { ["1:key"] = one, ["2:key"] = a, ["2:shift"] = b, ["3:ctrl"] = c }
    local function yes() return true end
    local got = CE.FacesFor(all, "Wrath", yes, one)
    t:eq(#got, 2, "Wrath sits on two presses: both show the cast")
    t:ok((got[1] == a or got[1] == c) and (got[2] == a or got[2] == c), "and only those")
    got = CE.FacesFor(all, "Hearthstone", yes, one)
    t:ok(#got == 1 and got[1] == one, "a cast no press holds: button 1's picture, as before")
    got = CE.FacesFor(all, nil, yes, one)
    t:ok(#got == 1 and got[1] == one, "the game hides the spell's name: button 1's picture")
    got = CE.FacesFor(all, "Wrath", function(f) return f ~= a end, one)
    t:ok(#got == 1 and got[1] == c, "a hidden face shows nothing")
    t:eq(#CE.FacesFor(all, "Hearthstone", function() return false end, one), 0, "nothing on screen: no bar")
end)

ns:Register("test", "buttons: one mark, the sparks, on the press to use now and only when it will cast", function(t)
    local FM, F, S = ns.fightMark, ns.fuse, ns.sheen
    -- Where: the face of the press, a big picture or a small icon.
    local key, small = {}, {}
    local all = { ["2:key"] = key, ["1:shift"] = small }
    local function yes() return true end
    t:eq(FM.FaceFor({ b = 2, slot = "key", spell = "Ferocious Bite" }, all, yes), key, "button 2's key: its own picture")
    t:eq(FM.FaceFor({ b = 1, slot = "shift", spell = "Rake" }, all, yes), small, "Shift + button 1: its small icon")
    t:eq(FM.FaceFor(nil, all, yes), nil, "nothing to press: no sparks")
    t:eq(FM.FaceFor({ b = 4, slot = "alt" }, all, yes), nil, "a press with no face: none")
    t:eq(FM.FaceFor({ b = 2, slot = "key" }, all, function() return false end), nil, "a hidden face: none")
    -- When: only if the press will cast.
    t:ok(FM.WillCast("Rake", function() return true end), "ready: yes")
    t:ok(not FM.WillCast("Rake", function() return false end), "on cooldown, not paid for or its dot still on: no")
    t:ok(not FM.WillCast("Rake", function() error("x") end), "can't tell: no")
    t:ok(not FM.WillCast(nil, yes), "no spell: no")
    -- One switch; the glint that meant nothing is off unless ticked.
    ns.db.settings = ns.db.settings or {}
    ns.db.rotation = ns.db.rotation or {}
    local keep = { m = ns.db.buttonsFightMark, f = ns.db.settings.fuse, s = ns.db.rotation.sheen }
    ns.db.buttonsFightMark, ns.db.settings.fuse, ns.db.rotation.sheen = nil, nil, nil
    t:ok(FM.On(), "the sparks: on unless you turn them off")
    t:ok(not S.On(), "the glint: off unless you tick it")
    ns.db.settings.fuse = false
    t:ok(not FM.On(), "sparks unticked before this version: still off")
    ns.db.buttonsFightMark, ns.db.settings.fuse, ns.db.rotation.sheen = keep.m, keep.f, keep.s
    -- Sized to the picture.
    t:near(F.Scale(58), 1, 0.001, "a button's picture: full size")
    t:ok(F.Scale(20) < 0.6 and F.Scale(20) >= 0.45, "a small icon: smaller sparks")
    -- Painting it puts the sparks on one face only (frames of Flow's own, out of a fight).
    if InCombatLockdown() then return end
    local was = FM.shown
    local faces = FM.Faces()
    local id, frame
    for k, f in pairs(faces) do if f.IsVisible and f:IsVisible() then id, frame = k, f break end end
    if id then
        local b, slot = id:match("^(%d+):(.+)$")
        local ok, err = pcall(FM.Paint, { b = tonumber(b), slot = slot, spell = "x" })
        t:ok(ok, "painting it: " .. tostring(err))
        local n = 0
        for _, f in pairs(faces) do if f.fuse and f.fuse:IsShown() then n = n + 1 end end
        t:eq(n, 1, "one face has the sparks")
        t:ok(frame.fuse and frame.fuse:IsShown(), "the press's own")
    end
    t:ok(pcall(FM.Paint, nil), "and none")
    local n = 0
    for _, f in pairs(faces) do if f.fuse and f.fuse:IsShown() then n = n + 1 end end
    t:eq(n, 0, "no sparks left anywhere")
    pcall(FM.Paint, was)
end)

-- 0.35.1009: "face 2:key: this press's face has no picture, timer, sweep": button 2 named its parts only at its
-- first paint. They're named where they're made now, so the face is whole before anything is painted on it.
ns:Register("test", "press face: button 2's key has its picture, timer and sweep from the moment it's built", function(t)
    local btn = _G.FlowBuffButton
    if not btn then t:ok(true, "(button 2 not built: nothing to check)") return end
    local PF = ns.pressFace
    local parts = PF.PartsOf(btn, {})
    t:ok(parts.picture ~= nil and parts.timer ~= nil and parts.sweep ~= nil, "picture, timer and sweep are there")
end)
