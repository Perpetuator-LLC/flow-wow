-------------------------------------------------------------------------------
-- Flow - Frames/Back.lua
-- (Flow Unit Frames, 26.53.177) When one of Flow's unit frames has an error, the game's own comes back, so that you can play on: "if we can
-- fall back to default game behavior the player can at least keep on when bugs happen".
--
-- Only what broke goes: one kind of frame (your target's, the party's), until the next /reload or until you tick it again. The game's own
-- comes first and by itself, then Flow's goes, then it's told; each step on its own, so that one that fails keeps none of the others.
-- (The shared way, FallBack.lua, switches a whole feature off. Here there are several that stand in for one of the game's each, so this keeps
-- its own list and uses the shared parts: ns.fade.Give for the frames, ns.fallBack.Note for the error.)
--
-- IN A FIGHT the game lets no add-on show, hide or move a button that can be clicked. So both are there until it's over:
--   the game's     in sight at once (Modules/Fade.lua, F.Give: only its alpha was touched, which isn't protected), its clicks after the fight;
--   Flow's own     the button stays, so a click still targets, with a plain bar on it (FB.Plain): name and health, read a few times a
--                  second by a few lines that use nothing of the drawing.
--
--   FB.Broke(kind, err, f)   f: the button it happened on (nil: none). kind nil: what broke is common to all of them
--   FB.off[kind]             why that kind is off (nil: it isn't)
-------------------------------------------------------------------------------

local _, ns = ...
local C = ns.frameChoices
local FB = {}
ns.frameBack = FB

FB.off = {}
FB.EVERY = 0.2           -- seconds between two looks of a plain bar
FB.count = 0             -- errors since the last /reload, and the last one
-- (A self-test that breaks one leaves no mark on the player's own.)
ns:Register("testAside", "unit frames broken", {
    of = function() return FB end, keep = { "off", "count", "last" }, start = function(t) t.off, t.count, t.last = {}, 0, nil end,
})

-- Pure: what's said, once for each. label: the frame's; back: one of the game's own comes back for it; fight.
function FB.Words(label, back, fight)
    local out = "Flow Unit Frames: " .. label .. " had an error, so " .. (back and "WoW's own is back" or "it's off") .. " until your next /reload."
    if not fight then return out end
    if not back then return out .. " You're in a fight: a plain bar stands in its place until it's over." end
    return out .. " You're in a fight: until it's over click Flow's plain bar, WoW's own can't be clicked yet."
end
function FB.Tell(words) if not ns.unitFrames.Testing() then ns:Print(words) end end

-- Each by itself: an error in one is noted too, and the next is done all the same.
local function step(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then pcall(ns.fallBack.Note, "unit frames", err) end
    return ok
end

-------------------------------------------------------------------------------
-- A plain bar on a button whose drawing broke, while the fight lasts
-------------------------------------------------------------------------------
-- (The numbers are handed on as they come: the game may hide them, and a bar takes them all the same.)
function FB.Look(b)
    local unit = b.of.unit
    if not unit then return end
    b:SetMinMaxValues(0, UnitHealthMax(unit))
    b:SetValue(UnitHealth(unit))
    b.name:SetText((UnitName(unit)))
end
function FB.Plain(f)
    local b = f.simple
    if not b then
        b = ns.ui.Bar(f)
        b.of = f
        b:SetAllPoints(f)
        b:SetStatusBarColor(0.25, 0.6, 0.25)
        b.back = b:CreateTexture(nil, "BACKGROUND")
        b.back:SetAllPoints(b)
        b.back:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.back:SetVertexColor(0.1, 0.1, 0.1, 0.9)
        b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.name:SetPoint("CENTER")
        ns.perf.SetOnUpdate(b, function() pcall(FB.Look, b) end, FB.EVERY)
        f.simple = b
    end
    f.plain = true
    b:Show()
    FB.Look(b)
end
-- What Flow drew on it, out of sight. (By its alpha: nothing of it may be refused in a fight.)
function FB.Blank(f)
    if f.draw then f.draw:SetAlpha(0) end
    for _, a in ipairs(f.areas or {}) do
        for _, s in ipairs(a.signs or {}) do s:SetAlpha(0) end
    end
end
-- And Flow's own again: somebody ticked it once more.
function FB.Whole(f)
    f.plain = nil
    if f.simple then f.simple:Hide() end
    if f.draw then f.draw:SetAlpha(1) end
    for _, a in ipairs(f.areas or {}) do
        for _, s in ipairs(a.signs or {}) do s:SetAlpha(1) end
    end
end

-------------------------------------------------------------------------------
-- It broke
-------------------------------------------------------------------------------
-- -> the kinds that went off now
local function off(kind, err)
    local out = {}
    for _, k in ipairs(C.KINDS) do
        if (kind == nil or k.key == kind) and FB.off[k.key] == nil then
            FB.off[k.key] = err
            out[#out + 1] = k.key
        end
    end
    return out
end
function FB.Broke(kind, err, f)
    local UF = ns.unitFrames
    err = tostring(err)
    local went, fight = off(kind, err), UF.Fight()
    FB.count, FB.last = FB.count + 1, (kind or "all") .. ": " .. err
    -- The game's own first.
    local back = false
    for _, key in ipairs(went) do step(function() back = UF.GiveBack(key) or back end) end
    -- Then Flow's: away, or in a fight the one it happened on plain. (The others of its kind go on until it's over, or break themselves.)
    if fight then
        UF.pending = true
        if f then step(FB.Blank, f); step(FB.Plain, f) end
    else
        for _, key in ipairs(went) do step(UF.PutAway, key) end
    end
    -- And then it's told.
    step(ns.fallBack.Note, "unit frames", err)
    step(ns.Log, ns, "unitframes", FB.last)
    if #went == 0 then return end
    step(function()
        local k = kind and C.Kind(kind)
        FB.Tell(FB.Words(k and "\"" .. k.label .. "\"" or "all of them", back, fight))
    end)
    -- (What else follows from it: in a raid the party's frames come when the raid's go.)
    if not fight then step(UF.Later) end
end

-------------------------------------------------------------------------------
-- THE EXTRAS (26.53.255). Only a frame's own drawing (its name, its health, its power, its place) is what the game's frame comes back for.
-- Each of these can be done without: one error, and that one is off on every unit frame until a /reload, noted by its name and said once,
-- and the frames stay. The same way as the nameplates' (PlateOwn.lua, O.EXTRAS); combo points and a druid's mana are in Extra.lua, as the
-- game has something of its own for those.
--   off(f)   takes away what there is of it, in a fight too: nothing in it may touch the button
-------------------------------------------------------------------------------
FB.EXTRAS = {
    line = { name = "The line round the unit frames' bars", off = function(f) f.draw.black:Hide() end },
    picture = { name = "The pictures on the unit frames", off = function(f) local p = f.draw.picture; if p then p.shows = nil; p:Hide() end end },
    names = { name = "The colour of the names on the unit frames", off = function(f) ns.plateSlim.Tint(f.draw, nil) end },
    signs = { name = "The level, marks and crests on the unit frames", off = function(f) f.draw.square:Hide(); f.draw.taken = 0 end },
    power = { name = "Mana, rage and energy in numbers", off = function(f)
        for _, t in pairs(f.draw.pows or {}) do t:Hide() end
        f.draw.powered, f.draw.lacks = "", nil
    end },
    cast = { name = "The cast bars of the unit frames", off = function(f)
        local p = f.draw
        f.casts = false
        ns.castLine.Stop(p.cast)
        p.casts, p.has.casting = false, false
        p.cast:Hide(); p.spell:Hide(); p.right:Hide()
        ns.frameSqueeze.Settle(p)
    end },
    glide = { name = "The cast bar gliding into its frame" },          -- (it's there at once then)
    auras = { name = "Buffs and debuffs on the unit frames", off = function(f)
        for _, a in ipairs(f.areas or {}) do
            a.on = false
            if a.box then a.box:SetAlpha(0) end
            for _, list in ipairs({ a.icons, a.signs or {} }) do for _, icon in ipairs(list) do icon:SetAlpha(0) end end
        end
    end },
}
for what, d in pairs(FB.EXTRAS) do
    d.key = "unit frames, " .. what
    ns:Register("fallBack", d.key, {
        name = d.name,
        words = d.name .. " had an error, so that's off until your next /reload. The frames stay.",
        back = { { "what there is of it", function()
            if d.off then ns.unitFrames.Every(function(f) ns.fallBack.Try(d.key, d.off, f) end) end
        end, fight = true } },
    })
end
function FB.Down(what) return ns.fallBack.IsDown(FB.EXTRAS[what].key) end
-- -> did it run without an error, and what fn says. (One that isn't on the list is the frame's own.)
function FB.Extra(what, fn, ...)
    local d = FB.EXTRAS[what]
    if not d then return true, fn(...) end
    return ns.fallBack.Must(d.key, fn, ...)
end
function FB.ExtraFailed(what, err) return ns.fallBack.Fail(FB.EXTRAS[what].key, err) end

-- Ticked again: another try. kind nil: all.
function FB.Again(kind)
    for key in pairs(FB.off) do
        if kind == nil or key == kind then
            FB.off[key] = nil
            step(ns.unitFrames.Anew, key)
        end
    end
end
function FB.Line()
    local out = {}
    for key, err in pairs(FB.off) do out[#out + 1] = key .. " (" .. err .. ")" end
    table.sort(out)
    return string.format("given back to the game after an error: %s; errors %d%s", #out > 0 and table.concat(out, ", ") or "none", FB.count, FB.last and ", the last: " .. FB.last or "")
end
