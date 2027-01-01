-- Where the game's Need / Greed roll window comes up, and moving it.
--
-- "I can't seem to move the roll window, where is it? how can I show it and move it?" (0.35.941)
--
-- The roll window is the game's own (GroupLootFrame1..4, stacked inside GroupLootContainer). Flow can't
-- show it without a roll, so Flow Edit Mode (and /flow roll window) shows a SAMPLE of Flow's own, the
-- size of one roll window, where the roll windows come up now. Drag the sample: the spot is saved (for
-- every character), and from then on the game's roll windows come up there. "Game's place" forgets
-- the spot and the game places them itself again.
--
-- How the move is done, and what it never does:
--   * With no saved spot Flow touches nothing: no anchor is set, no hook is added. It only reads where
--     the game put the window, so the sample can stand there.
--   * With a spot, after the game shows a roll (START_LOOT_ROLL), Flow sets the anchor of the frame the
--     game stacks the rolls in (the container; on a client without one, the first roll window), from
--     Flow's own code. The game still stacks several rolls itself, upward from that spot.
--   * The game may place the container again (its alert and layout code does): a secure hook on that
--     frame's SetPoint (hooksecurefunc: it doesn't replace the game's function) puts it back at your
--     spot, at most W.MAX_AGAIN times a roll, and the diagnostics count it.
--   * No global of the game's is assigned, no field is written on its frames, none of its panel
--     functions is called. In a fight a protected frame is left alone until the fight ends.
--   * Not checked in game yet: the game's interface code isn't on disk, so what manages the container
--     on this client is read at run time and written in the diagnostics ("roll window"), with where
--     the last roll window really came up against where Flow asked. A difference is noted as a problem.

local _, ns = ...
local W = {}
ns.rollWindow = W

W.W, W.H = 243, 84     -- the sample's size when the game's roll window can't be measured
W.TOL = 3              -- screen units off the spot before it's called "somewhere else"
W.MAX_AGAIN = 40       -- times a roll Flow puts it back after the game moved it
W.CHECK_SECS = 0.5     -- after a roll comes up: where is it really?

W.stats = { applied = 0, again = 0, waited = 0, failed = 0, gaveUp = 0 }
W.hooked = {}          -- [frame] = true: its SetPoint is watched (only once a spot was saved)
W.orig = {}            -- [frame] = the game's own anchors, as they were before Flow's first move
W.moving = false       -- Flow's own SetPoint is running (the hook stays quiet)

ns:OnLoad(function(db) db.rollWindow = db.rollWindow or {} end)   -- shared: one screen, every character
local function data()
    ns.db.rollWindow = ns.db.rollWindow or {}
    return ns.db.rollWindow
end

-- In a fight? Run later? (Their own functions, so the self-tests can stand in for the game's.)
function W.InFight() return InCombatLockdown() end
function W.Later(sec, fn) C_Timer.After(sec, fn) end

-------------------------------------------------------------------------------
-- Pure parts.
-------------------------------------------------------------------------------

-- The saved spot: the middle of the first roll window's bottom edge, in the screen's own units from
-- its bottom left. -> x, y, or nil (nothing saved: Flow touches nothing).
function W.Spot(d)
    local s = d and d.spot
    if type(s) ~= "table" or type(s.x) ~= "number" or type(s.y) ~= "number" then return nil end
    return s.x, s.y
end

-- What to do when a roll window is up: "none" (no spot saved), "wait" (a protected frame in a fight),
-- "move".
function W.Plan(hasSpot, fight, protected)
    if not hasSpot then return "none" end
    if fight and protected then return "wait" end
    return "move"
end

-- How far (screen units) the window is from where Flow asked; nil when either isn't known.
function W.Off(ax, ay, gx, gy)
    if not (ax and ay and gx and gy) then return nil end
    return math.sqrt((ax - gx) ^ 2 + (ay - gy) ^ 2)
end

-- Where the sample stands and why: your spot, else where the game last put a roll window, else where
-- its container is now, else a guess (low in the middle, where the game's default is).
function W.SampleAt(spot, seen, live, screenW, screenH)
    if spot and spot.x and spot.y then return spot.x, spot.y, "yours" end
    if seen and seen.x and seen.y then return seen.x, seen.y, "seen" end
    if live and live.x and live.y then return live.x, live.y, "now" end
    return (screenW or 1024) / 2, (screenH or 768) * 0.2, "guess"
end
W.WHY_WORDS = {
    yours = "Your spot. Drag to change it.",
    seen = "The game's own place. Drag to move it.",
    now = "The game's own place. Drag to move it.",
    guess = "A guess: no roll has come up yet. Drag me where you want it.",
}

-- Kept on the screen (the sample w wide, h high, standing on x, y).
function W.Clamp(x, y, w, h, screenW, screenH)
    local half = (w or 0) / 2
    x = math.max(half, math.min(x, (screenW or x + half) - half))
    y = math.max(0, math.min(y, (screenH or y + (h or 0)) - (h or 0)))
    return x, y
end

-------------------------------------------------------------------------------
-- The game's frames: read only.
-------------------------------------------------------------------------------

local function safe(v)
    if ns.api and ns.api.Safe then return ns.api.Safe(v) end
    return v
end

-- The middle of a frame's bottom edge, in the screen's units; nil when the game won't say.
function W.Where(f)
    if not (f and f.GetLeft) then return nil end
    local ok, l, r, b, s, us = pcall(function()
        return f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    end)
    if not ok then return nil end
    l, r, b, s, us = safe(l), safe(r), safe(b), safe(s), safe(us)
    if type(l) ~= "number" or type(r) ~= "number" or type(b) ~= "number" then return nil end
    local k = (type(s) == "number" and type(us) == "number" and us > 0) and (s / us) or 1
    return (l + r) / 2 * k, b * k
end

-- The game's roll windows that exist.
function W.RollFrames()
    local out = {}
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local f = _G["GroupLootFrame" .. i]
        if f then out[#out + 1] = { frame = f, name = "GroupLootFrame" .. i } end
    end
    return out
end

-- The frame whose anchor decides where the rolls stack: the container, else the first roll window.
function W.Anchor()
    local c = _G.GroupLootContainer
    if c and c.SetPoint then return c, "GroupLootContainer" end
    local f = _G.GroupLootFrame1
    if f and f.SetPoint then return f, "GroupLootFrame1" end
    return nil, nil
end

function W.Protected(f)
    if not (f and f.IsProtected) then return false end
    local ok, p = pcall(f.IsProtected, f)
    return ok and safe(p) and true or false
end

local function points(f)
    local out = {}
    local ok, n = pcall(f.GetNumPoints, f)
    if not ok or type(n) ~= "number" then return out end
    for i = 1, n do
        local ok2, p, rel, rp, x, y = pcall(f.GetPoint, f, i)
        if ok2 and p then out[#out + 1] = { p, rel, rp, x, y } end
    end
    return out
end

-------------------------------------------------------------------------------
-- Moving it (only with a saved spot).
-------------------------------------------------------------------------------

local function fail(where, text)
    W.stats.failed = W.stats.failed + 1
    W.lastFail = tostring(text)
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "roll window", where or "roll window", text) end
end

-- (26.52.84) Who places it: said in the diagnostics when Flow gives up on a roll. "The game keeps placing the roll window
-- again" was all there was, and the bottom row's own layout, Edit Mode and another add-on all look like that.
-- Pure: one placing in words. rel: the frame it was put against (nil: none given).
function W.PlacedWords(p, rel, rp, x, y)
    local ok, name = pcall(function() return type(rel) == "table" and rel.GetName and rel:GetName() or rel end)
    return string.format("%s to %s's %s at %s, %s", tostring(p), ok and tostring(name) or "?", tostring(rp), tostring(x), tostring(y))
end
local pending = false
local function hook(f)
    if W.hooked[f] then return end
    W.hooked[f] = true
    -- A secure hook: the game's SetPoint stays the game's. It only tells Flow the frame was placed.
    local ok = pcall(hooksecurefunc, f, "SetPoint", function(_, p, rel, rp, x, y)
        if W.moving or pending or not W.Spot(data()) or ns.fallBack.IsDown("roll window") then return end
        if W.stats.again >= W.MAX_AGAIN then
            if not W.gaveUp then
                W.gaveUp = true
                W.stats.gaveUp = W.stats.gaveUp + 1
                W.gaveUpTo = W.PlacedWords(p, rel, rp, x, y) .. "; by: "
                    .. (debugstack and tostring(debugstack(3, 4, 0)):gsub("%s*\n%s*", " < ") or "?")
                fail("roll window", "the game keeps placing the roll window again: Flow stopped putting it back for this roll")
            end
            return
        end
        pending = true
        W.Later(0, function()
            pending = false
            W.stats.again = W.stats.again + 1
            W.Apply("the game placed it again")
        end)
    end)
    if not ok then W.hooked[f] = "failed" end
end

-- Puts the anchor frame at your spot. -> "none" (no spot: nothing touched), "no frame", "wait"
-- (in a fight, protected: done when the fight ends), "there" (already there), "moved", "failed".
function W.Apply(why)
    local x, y = W.Spot(data())
    if not x or ns.fallBack.IsDown("roll window") then return "none" end
    local f, name = W.Anchor()
    if not f then return "no frame" end
    if W.Plan(true, W.InFight(), W.Protected(f)) == "wait" then
        if not W.waiting then W.stats.waited = W.stats.waited + 1 end
        W.waiting = true
        return "wait"
    end
    W.waiting = false
    hook(f)
    local gx, gy = W.Where(f)
    local off = W.Off(x, y, gx, gy)
    if off and off < 0.5 then return "there" end
    if not W.orig[f] then W.orig[f] = points(f) end
    W.moving = true
    local ok, err = pcall(function()
        local s, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local k = (s and s > 0) and (us / s) or 1
        f:ClearAllPoints()
        f:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x * k, y * k)
    end)
    W.moving = false
    if not ok then
        fail(name, "moving the roll window failed: " .. tostring(err))
        ns.fallBack.Fail("roll window", err)
        return "failed"
    end
    W.stats.applied = W.stats.applied + 1
    W.lastWhy = why
    return "moved"
end

-- The anchors the game had, set again. -> true when there were any
local function anchors(f)
    local orig = f and W.orig[f]
    if not (orig and #orig > 0) or (W.InFight() and W.Protected(f)) then return false end
    W.moving = true
    local ok, err = pcall(function()
        f:ClearAllPoints()
        for _, p in ipairs(orig) do f:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
    end)
    W.moving = false
    if not ok then ns.fallBack.Note("roll window", err) end
    return true
end
-- (26.53.171) Moving it takes its anchors off first: an error right after left a window nowhere on the screen, and a roll you
-- couldn't make. It hangs where the game had it again; your spot is kept for after a /reload.
ns:Register("fallBack", "roll window", {
    words = "Moving the roll window had an error, so it shows where the game puts it. /reload tries your spot again.",
    back = { { "where the game had it", function() local f = W.Anchor(); anchors(f) end, fight = true } },
})
-- Back to the game's own place: the spot is forgotten and the anchors the game had are set again
-- (the game places it itself at the next roll either way).
function W.PutBack()
    local d = data()
    local had = W.Spot(d) ~= nil
    d.spot = nil
    W.waiting = false
    local f = W.Anchor()
    anchors(f)
    if f then W.orig[f] = nil end
    if W.sample and W.sample:IsShown() then W.PlaceSample() end
    return had
end

-- Saves a spot (the sample was dropped there, or /flow roll window <x> <y>).
function W.Save(x, y)
    if type(x) ~= "number" or type(y) ~= "number" then return false end
    data().spot = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    W.stats.again, W.gaveUp = 0, false
    W.Apply("you moved it")
    return true
end

-- After a roll came up: where is it really? With a spot, against where Flow asked; with none, that's
-- the game's own place (kept for the sample).
function W.Check(now)
    local d = data()
    local f, name = W.Anchor()
    if not f then return nil end
    local gx, gy = W.Where(f)
    local x, y = W.Spot(d)
    local first
    for _, r in ipairs(W.RollFrames()) do
        local ok, shown = pcall(r.frame.IsShown, r.frame)
        if ok and shown then
            local fx, fy = W.Where(r.frame)
            if fy and (not first or fy < first.y) then first = { x = fx, y = fy, name = r.name } end
        end
    end
    local rec = { at = now or time(), frame = name, askedX = x, askedY = y, gotX = gx, gotY = gy, first = first,
        off = W.Off(x, y, gx, gy), waiting = W.waiting or nil }
    W.last = rec
    if not x then
        if gx then d.seen = { x = math.floor(gx + 0.5), y = math.floor(gy + 0.5) } end
    elseif rec.off and rec.off > W.TOL and not W.waiting then
        fail(name, string.format("the game put the roll window %d from where Flow asked (asked %d, %d; it is at %d, %d)",
            rec.off, x, y, gx, gy))
    elseif not gx then
        fail(name, "the roll window's place can't be read after a roll came up")
    end
    return rec
end

ns:On("START_LOOT_ROLL", function()
    W.stats.again, W.gaveUp = 0, false
    if W.Spot(data()) then
        -- (The game fills and places the window in the same frame as the event, or the next.)
        pcall(W.Apply, "a roll came up")
        W.Later(0.1, function() pcall(W.Apply, "a roll came up") end)
    end
    W.Later(W.CHECK_SECS, function() pcall(W.Check) end)
end)
ns:On("PLAYER_REGEN_ENABLED", function()
    if W.waiting then pcall(W.Apply, "the fight ended") end
end)

-------------------------------------------------------------------------------
-- The sample: a frame of Flow's own, never the game's.
-------------------------------------------------------------------------------

local function sampleSize()
    local w, h = W.W, W.H
    local f = _G.GroupLootFrame1
    if f and f.GetWidth then
        local ok, fw, fh = pcall(function() return f:GetWidth(), f:GetHeight() end)
        fw, fh = safe(fw), safe(fh)
        if ok and type(fw) == "number" and type(fh) == "number" and fw > 50 and fh > 30 then w, h = fw, fh end
    end
    return math.max(w, 236), math.max(h, 84)
end

function W.PlaceSample()
    local s = W.sample
    if not s then return end
    local d = data()
    local live
    local f = W.Anchor()
    if f then
        local lx, ly = W.Where(f)
        local ok, n = pcall(f.GetNumPoints, f)
        if lx and ok and type(n) == "number" and n > 0 then live = { x = lx, y = ly } end
    end
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local x, y, why = W.SampleAt(d.spot, d.seen, live, sw, sh)
    x, y = W.Clamp(x, y, s:GetWidth(), s:GetHeight(), sw, sh)
    s:ClearAllPoints()
    s:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
    s.why = why
    s.note:SetText(W.WHY_WORDS[why] or "")
    s.back:SetEnabled(why == "yours")
end

-- The sample was let go of: that's the spot.
function W.Dropped()
    local s = W.sample
    if not s then return false end
    local x, y = W.Where(s)
    if not x then return false end
    local ok = W.Save(x, y)
    W.PlaceSample()
    return ok
end

local function build()
    local s = CreateFrame("Frame", "FlowRollWindowSample", UIParent)
    s:SetSize(sampleSize())
    s:Hide()
    s:EnableMouse(true)
    s:SetMovable(true)
    s:SetClampedToScreen(true)
    s:RegisterForDrag("LeftButton")
    s:SetScript("OnDragStart", function(self) self:StartMoving() end)
    s:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        W.Dropped()
    end)
    local T = ns.theme
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    s.bg:SetColorTexture(T.BAR[1], T.BAR[2], T.BAR[3], 0.92)
    s.bar = T:TitleBar(s, "Roll window (a sample)")
    s.note = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.note:SetPoint("TOPLEFT", s.bar, "BOTTOMLEFT", 8, -5)
    s.note:SetPoint("RIGHT", -8, 0)
    s.note:SetJustifyH("LEFT")
    s.back = CreateFrame("Button", nil, s, "UIPanelButtonTemplate")
    s.back:SetSize(108, 20)
    s.back:SetPoint("BOTTOMLEFT", 8, 6)
    s.back:SetText("Game's place")
    s.back:SetScript("OnClick", function()
        W.PutBack()
        ns:Print("the roll window: back where the game puts it. Flow no longer touches it.")
    end)
    s.back:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Game's place", 1, 0.82, 0)
        GameTooltip:AddLine("Forgets your spot: the game places its roll window itself again, and Flow touches nothing of it.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    s.back:SetScript("OnLeave", function() GameTooltip:Hide() end)
    s.done = CreateFrame("Button", nil, s, "UIPanelButtonTemplate")
    s.done:SetSize(70, 20)
    s.done:SetPoint("BOTTOMRIGHT", -8, 6)
    s.done:SetText("Done")
    s.done:SetScript("OnClick", function() W.ShowSample(false) end)
    return s
end

function W.SampleShown() return W.sample ~= nil and W.sample:IsShown() end
function W.ShowSample(on)
    if not on then
        if W.sample then W.sample:Hide() end
        return
    end
    W.sample = W.sample or build()
    W.sample:SetSize(sampleSize())
    W.PlaceSample()
    W.sample:Show()
end

-- Flow Edit Mode lists it (registry "editEntry"): shown with everything else, gone when edit mode ends.
ns:Register("editEntry", "rollwindow", {
    label = "Roll window: where Need / Greed comes up (drag the sample)", place = "On your screen",
    frame = "FlowRollWindowSample", sample = true,
    tip = "A sample of Flow's own where the game's roll window comes up. Drag it: the game's roll windows come up there "
        .. "from then on, for every character. Game's place on the sample puts it back. Not checked in game yet: "
        .. "if a roll comes up somewhere else, the diagnostics say so. Also /flow roll window.",
    get = function() return W.SampleShown() end,
    set = function(on) W.ShowSample(on) end,
})

-------------------------------------------------------------------------------
-- /flow roll window, the diagnostics, /flow help.
-------------------------------------------------------------------------------

function W.Command(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    if arg == "back" or arg == "reset" then
        W.PutBack()
        ns:Print("the roll window: back where the game puts it. Flow no longer touches it.")
    elseif arg == "hide" or arg == "done" then
        W.ShowSample(false)
    elseif arg == "why" then
        for _, l in ipairs(W.Lines()) do ns:Print(l) end
    else
        W.ShowSample(true)
        ns:Print("the roll window: drag the sample where the game's Need / Greed window should come up. "
            .. "\"Game's place\" on it (or /flow roll window back) undoes it.")
    end
end

local function yn(v) return v and "yes" or "no" end
local function nameOf(f)
    if type(f) ~= "table" or not f.GetName then return tostring(f) end
    local ok, n = pcall(f.GetName, f)
    return ok and n and tostring(n) or "(no name)"
end
local function describe(f, name)
    local parts = { name }
    local ok, parent = pcall(f.GetParent, f)
    parts[#parts + 1] = "parent " .. (ok and parent and nameOf(parent) or "none")
    parts[#parts + 1] = "protected " .. yn(W.Protected(f))
    local ok2, shown = pcall(f.IsShown, f)
    parts[#parts + 1] = "shown " .. yn(ok2 and shown)
    local ok3, w, h = pcall(function() return f:GetWidth(), f:GetHeight() end)
    if ok3 and type(safe(w)) == "number" and type(safe(h)) == "number" then parts[#parts + 1] = string.format("%dx%d", w, h) end
    local x, y = W.Where(f)
    parts[#parts + 1] = x and string.format("at %d, %d", x, y) or "place not readable"
    for _, p in ipairs(points(f)) do
        parts[#parts + 1] = string.format("anchor %s to %s %s %s, %s", tostring(p[1]), nameOf(p[2]), tostring(p[3]),
            tostring(type(p[4]) == "number" and math.floor(p[4] + 0.5) or p[4]), tostring(type(p[5]) == "number" and math.floor(p[5] + 0.5) or p[5]))
    end
    return table.concat(parts, "; ")
end
-- What says a frame is placed by the game's layout code or listed in the game's Edit Mode (read only).
W.MANAGED_FIELDS = { "layoutIndex", "ignoreInLayout", "ignoreFramePositionManager", "system", "systemIndex", "isManagedFrame", "layoutParent" }
local function managed(f)
    local out = {}
    for _, k in ipairs(W.MANAGED_FIELDS) do
        local ok, v = pcall(function() return f[k] end)
        if ok and v ~= nil then out[#out + 1] = k .. "=" .. (type(v) == "table" and nameOf(v) or tostring(v)) end
    end
    local ok, placed = pcall(function() return f.IsUserPlaced and f:IsUserPlaced() end)
    if ok and placed then out[#out + 1] = "user placed" end
    return #out > 0 and table.concat(out, ", ") or "no layout or Edit Mode fields"
end

function W.Lines()
    local out = {}
    local d = data()
    local f, name = W.Anchor()
    if f then
        out[#out + 1] = "moved by its: " .. describe(f, name)
        out[#out + 1] = "  managed? " .. managed(f) .. "; the game's Edit Mode exists: " .. yn(_G.EditModeManagerFrame ~= nil)
            .. "; SetPoint watched: " .. tostring(W.hooked[f] or "no (no spot saved yet)")
    else
        out[#out + 1] = "no GroupLootContainer and no GroupLootFrame1 on this client: nothing to move"
    end
    local frames = W.RollFrames()
    for _, r in ipairs(frames) do out[#out + 1] = "roll window: " .. describe(r.frame, r.name) end
    if #frames == 0 then out[#out + 1] = "roll windows: none exist yet (the game may make them at the first roll)" end
    local x, y = W.Spot(d)
    out[#out + 1] = x and string.format("your spot: %d, %d (the middle of the first roll window's bottom edge)", x, y)
        or "your spot: none saved; Flow touches nothing of the roll window"
    out[#out + 1] = d.seen and string.format("the game's own place, last seen: %d, %d", d.seen.x, d.seen.y)
        or "the game's own place: not seen yet (no roll has come up without a spot saved)"
    local l = W.last
    if l then
        out[#out + 1] = string.format("last roll (%s): %s asked %s, is at %s, off by %s%s%s", date("%H:%M:%S", l.at), tostring(l.frame),
            l.askedX and string.format("%d, %d", l.askedX, l.askedY) or "nothing",
            l.gotX and string.format("%d, %d", l.gotX, l.gotY) or "unreadable",
            l.off and string.format("%.1f", l.off) or "-",
            l.first and string.format("; lowest roll window %s at %d, %d", l.first.name, l.first.x, l.first.y) or "; no roll window was showing",
            l.waiting and "; waiting for the fight to end" or "")
    else
        out[#out + 1] = "last roll: none this session"
    end
    local s = W.stats
    out[#out + 1] = string.format("this session: moved %d, put back after the game placed it %d, waited for a fight %d, gave up %d, failures %d%s",
        s.applied, s.again, s.waited, s.gaveUp, s.failed, W.lastFail and (" (last: " .. W.lastFail .. ")") or "")
    if W.gaveUpTo then out[#out + 1] = "gave up when it was placed: " .. W.gaveUpTo end
    out[#out + 1] = "not checked in game yet (0.35.941): the first roll with a spot saved tells whether the move holds"
    return out
end

ns:Register("help", "rollwindow", { order = 12.6, title = "The roll window: where Need / Greed comes up", lines = {
    "/flow roll window: a sample shows where the game's roll window comes up. Drag it to move the real one. Also in Flow Edit Mode (/flow edit).",
    "/flow roll window back: the game places it itself again. /flow roll window why: what Flow found and did.",
} })
