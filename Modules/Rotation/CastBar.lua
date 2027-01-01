-------------------------------------------------------------------------------
-- Flow - Rotation/CastBar.lua
-- (26.53.272) Flow Cast Bar: your casts and channels, in place of the game's own bar, with the stretch at its end in which the next press
-- already counts.
--
-- "Some cast bars show the lag and the latency, so that way you know you can actually hit the bar just a little bit early, and it'll actually
-- register starting the other cast ... So if we could show that on the cast bar, that'd be great."
--
--   blue stretch   the end of the cast, as long as the game's own window for a next press (SpellQueueWindow: 0.4 s unless it was changed), its
--                  start a fine line. Press from there on and the game keeps the press and casts it as soon as it can.
--   blue bar       you're in it: press now
--   small icon     at the bar's right end: what waits. In grey: pressed too early, that one didn't count (SpellQueue.lua, as on the buttons)
--
-- WHY NO SECOND, DARKER PART FOR THE LATENCY. Other cast bars show that since the game had no such window: then the lag was all you could be
-- early by. The record of 7,777 presses ("--- spell queue") says the window is what counts: up to 0.4 s before the end a press was kept, and
-- from 0.4 s on nearly none (37 of 515), whatever the latency. In the very last moments, where the latency lies, presses did as well as in the
-- rest of it (9, 11, 5 and 7 in a hundred too early, a tenth of a second each from the end back). So it would say nothing to act on.
--
-- HIDDEN TIMES (dungeons). CastLine.lua moves the bar. The stretch is a status bar too, as long as the cast and filled with the window from
-- its end, so the game itself works out how wide that is and nothing hidden is compared. Whether the moment has come can't be known then:
-- the bar stays amber and passes the line.
--
-- THE GAME'S BAR is out of sight while this one is on (Fade.lua), and back at once when it's off or has an error (registry "fallBack").
-- Nothing here runs while nobody casts.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local FC = {}
ns.castBar = FC

FC.NAME = "Flow Cast Bar"
FC.STOCK = { "PlayerCastingBarFrame", "CastingBarFrame" }     -- (its name on this client, and on older ones)
FC.WIDTHS, FC.HEIGHTS = { 160, 200, 240, 300, 360 }, { 12, 16, 20, 26, 32 }
FC.WIDTH, FC.HEIGHT = 240, 20
FC.HOLD = 0.25           -- it stays this long after a cast: a kept spell follows within that, so the bar doesn't blink between two
FC.SAY = 0.8             -- how long "Interrupted" stands
FC.STOCK_AFTER = 1.5     -- the game's bar fades away by itself for about this long after a cast
FC.DIM = 0.42            -- how much of its blue the stretch has until you're in it
FC.X, FC.Y = 0, -230     -- from the middle of the screen, where the game's own bar can't say where it stands
FC.stats = { casts = 0, hidden = 0, stock = 0 }

-------------------------------------------------------------------------------
-- Yours
-------------------------------------------------------------------------------
local function cfg()
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.castBar = ns.db.screen.castBar or {}
    return ns.db.screen.castBar
end
-- On until you say otherwise on a developer's install; on a release off, as Flow's other stand-ins not yet tried in the game.
function FC.First()
    if FC.first == nil then FC.first = ns.DevInstall() and true or false end
    return FC.first
end
-- What you chose.
function FC.Ticked()
    local s = ns.db and ns.db.screen and ns.db.screen.castBar
    if s and s.on ~= nil then return s.on end
    return ns.db ~= nil and FC.First()
end
-- Is it the one that shows your casts?
function FC.On() return FC.Ticked() and not ns.fallBack.IsDown("cast bar") end
-- A choice that's there until you take it off (next, icon, secs), or the other way round (instant).
function FC.Has(key)
    if key == "instant" then return cfg().instant == true end
    return cfg()[key] ~= false
end
function FC.Wants() return FC.On() and FC.Has("next") end
function FC.Size() return cfg().width or FC.WIDTH, cfg().high or FC.HEIGHT end

-------------------------------------------------------------------------------
-- The stretch (pure)
-------------------------------------------------------------------------------
-- How long it is, in seconds before the cast's end. kind, spell: as SpellQueue has them; finish: the cast's end (nil: hidden); ready: the global
-- cooldown's (nil: none, or not read yet); win: the game's window; total: the whole cast (nil: hidden).
-- A spell shorter than the global cooldown: the press waits for that, so its stretch begins later, or not before the cast is over.
function FC.Length(kind, spell, finish, ready, win, total)
    if win <= 0 or spell == ns.spellQueue.LINE then return 0 end
    local long = win
    if kind == "cast" and finish and ready and ready > finish then long = finish - (ready - win) end
    return math.max(0, total and math.min(long, total) or long)
end
-- What the seconds say after hits moved the end: "+0.5  1.9s".
function FC.Form(moved)
    if math.abs(moved or 0) < 0.05 then return "%.1fs" end
    return string.format("%+.1f  ", moved) .. "%.1fs"
end

-------------------------------------------------------------------------------
-- The bar
-------------------------------------------------------------------------------
local f                   -- the frame; f.bar its cast, f.stretch the blue end, f.mark what waits
local now1                -- what it shows: { kind, guid, unit, name, start, finish, channel, ... } (CastLine's own, and ours)
local endsAt              -- it goes at this moment
local driver = CreateFrame("Frame")
driver:Hide()

local function paint(c, blue)
    if c.blue == blue then return end
    c.blue = blue
    local k = blue and ns.theme.queued or ns.castLine.AMBER
    f.bar:SetStatusBarColor(k[1], k[2], k[3], 1)
end

-- Where the parts stand, by the size, the line round Flow's bars and the screen's pixels.
function FC.Layout()
    if not f then return end
    local BP = ns.barParts
    local w, h = FC.Size()
    local k = BP.PixelsOf(f)
    local edge, px = BP.Edge(ns.style.Line(), k), BP.Px(1, k)
    f:SetSize(w, h)
    BP.Behind(f.black, f, 0, h, "black", edge)
    local x = 0
    f.icon:SetShown(FC.Has("icon"))
    if FC.Has("icon") then x = h + math.max(edge, px) end
    f.icon:SetSize(h, h)
    for _, b in ipairs({ f.stretch, f.bar }) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, 0)
        b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    end
    f.line:SetWidth(px)
    local letters = math.floor(math.max(9, math.min(16, h * 0.58)) + 0.5)
    ns.style.Letters(f.name, letters)
    ns.style.Letters(f.secs, letters)
    f.secs:SetShown(FC.Has("secs"))
    f.name:ClearAllPoints()
    f.name:SetPoint("LEFT", f.bar, "LEFT", 4, 0)
    if FC.Has("secs") then f.name:SetPoint("RIGHT", f.secs, "LEFT", -4, 0) else f.name:SetPoint("RIGHT", f.bar, "RIGHT", -4, 0) end
    f.mark:SetSize(h, h)
    if now1 then now1.long = nil end          -- (the stretch is drawn again)
end
-- How far it reaches out of its frame at its fullest, for what's locked to it: the icon of what waits. -> left, right, up, down
function FC.Room() return 0, FC.Has("next") and select(2, FC.Size()) + 4 or 0, 0, 0 end

-- Until you move it, it's where the game's own bar stands. (Tests stand in for that one.)
function FC.StockFrame() return _G[FC.STOCK[1]] or _G[FC.STOCK[2]] end
function FC.Place()
    if not f then return end
    local s, stock = cfg(), FC.StockFrame()
    ns.RestorePlace(f, s, FC.X, FC.Y)
    if not s.point and stock then
        local x, y = stock:GetCenter()
        x, y = A.Safe(x), A.Safe(y)
        local k = (A.Safe(stock:GetEffectiveScale()) or 1) / f:GetEffectiveScale()
        if x and y and y > 0 then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, y * k)
        end
    end
    if f.handle then ns.ties.Add(f.handle) end        -- (made during a self-test, it isn't among your pieces yet)
    ns.ties.Later()
end

local function build()
    f = CreateFrame("Frame", "FlowCastBar", UIParent)
    FC.frame = f
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    f.black = ns.barParts.Black(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local level = f:GetFrameLevel()
    f.stretch = ns.ui.Bar(f, { area = "cast" })
    f.stretch:SetFrameLevel(level + 1)
    ns.barParts.Track(f.stretch)
    local c = ns.theme.queued
    f.stretch:SetStatusBarColor(c[1] * FC.DIM, c[2] * FC.DIM, c[3] * FC.DIM, 1)
    f.bar = ns.ui.Bar(f, { area = "cast" })
    f.bar:SetFrameLevel(level + 2)
    f.top = CreateFrame("Frame", nil, f)
    f.top:SetAllPoints()
    f.top:SetFrameLevel(level + 3)
    f.line = f.top:CreateTexture(nil, "ARTWORK")
    f.line:SetColorTexture(c[1], c[2], c[3], 1)
    f.secs = f.top:CreateFontString(nil, "OVERLAY")
    f.secs:SetPoint("RIGHT", f.bar, "RIGHT", -4, 0)
    f.secs:SetJustifyH("RIGHT")
    f.name = f.top:CreateFontString(nil, "OVERLAY")
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.mark = ns.spellQueue.NewMark(f.top, FC.HEIGHT)
    f.mark:SetPoint("LEFT", f, "RIGHT", 4, 0)
    FC.Layout()
    FC.Place()
    ns.Placed(f, function() FC.Place() end)
    f.handle = ns:MoveHandle(f, { name = "your cast bar", title = FC.NAME, save = cfg, edit = true, pane = "unitframes", paneAt = "player",
        tie = { key = "castbar", name = FC.NAME, room = FC.Room, stands = FC.On, placed = function() return cfg().point ~= nil end },
        menu = function() return FC.OpenMenu() end })
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then FC.OpenMenu() end end)
    ns.RightOnly(f)           -- (a left-click goes through it, into the world)
end

-- The blue end, for what runs now. Looked at in every frame of a cast: the global cooldown is read a moment after the start, and a hit
-- moves the end. Drawn again only when it changed.
function FC.Stretch(c)
    local SQ = ns.spellQueue
    local own, long = c.way == "own", 0
    if FC.Has("next") then
        local b = SQ.busy
        long = FC.Length(c.kind, c.spell, own and c.finish / 1000 or nil, b and b.guid == c.guid and b.ge or nil, SQ.Window(),
            own and (c.finish - c.start) / 1000 or nil)
    end
    if c.long and math.abs(c.long - long) < 0.001 then return long end
    c.long = long
    local shown = long > 0
    if shown then
        -- (The whole cast, hidden or not, and the window from its end: the game works out how wide that is.)
        local ok, err = pcall(function()
            f.stretch:SetMinMaxValues(0, own and (c.finish - c.start) / 1000 or ns.castLine.Duration(c.unit, c.channel):GetTotalDuration())
            f.stretch:SetValue(long)
        end)
        if not ok then shown, FC.stats.refused = false, tostring(err) end
    end
    if not shown then f.stretch:SetMinMaxValues(0, 1); f.stretch:SetValue(0) end
    -- (A channel empties towards its left end; one whose times are hidden and that the game won't time fills up, as a cast.)
    local right = not c.channel or c.way == "eased"
    f.stretch:SetReverseFill(right)
    local fill, side = f.stretch:GetStatusBarTexture(), right and "LEFT" or "RIGHT"
    f.line:ClearAllPoints()
    f.line:SetPoint("TOP" .. side, fill, "TOP" .. side)
    f.line:SetPoint("BOTTOM" .. side, fill, "BOTTOM" .. side)
    f.line:SetShown(shown)
    return shown and long or 0
end

-- What waits, at the bar's end. how: SpellQueue's word for it (nil: nothing).
function FC.Next(p, how)
    if not f then return end
    if how and now1 and FC.Wants() then ns.spellQueue.Dress(f.mark, p, how) else f.mark:Hide() end
end

-- A cast, a channel or a global cooldown is on the bar from now on.
local function run(c)
    endsAt = nil
    c.long, c.blue = nil, nil
    c.text, c.form = FC.Has("secs") and f.secs or nil, FC.Form(c.moved)
    c.slip = function(err) ns.fallBack.Fail("cast bar", err) end
    c.after = function() if now1 == c then FC.End("over") end end
    if not c.text then f.secs:SetText("") end
    now1 = c
    f.name:SetText(c.name)
    f.name:SetTextColor(1, 1, 1)
    f.icon:SetTexture(c.icon or 134400)
    paint(c, false)
    ns.castLine.Run(f.bar, c)
    FC.Stretch(c)
    f:Show()
    driver:Show()
end
-- The picture of what you cast. (Tests stand in for it.)
function FC.Icon(channel)
    local get = channel and UnitChannelInfo or UnitCastingInfo
    return (select(3, get("player")))
end
function FC.Start(guid, id)
    local c = { guid = A.Safe(guid) }
    if not ns.castLine.Read(c, "player") then return false end
    if not f then build() end
    c.kind, c.icon = c.channel and "channel" or "cast", FC.Icon(c.channel)
    c.spell = A.Safe(c.name) or (A.SpellInfo(A.Safe(id)))
    c.over = function() return not ns.castLine.Read({}, "player") end
    run(c)
    FC.stats.casts = FC.stats.casts + 1
    if c.way ~= "own" then FC.stats.hidden = FC.stats.hidden + 1 end
    FC.Next(ns.spellQueue.press, ns.spellQueue.Shows(ns.spellQueue.press))
    ns.craftBar.Hang()
    return true
end
-- A hit set it back, or cut a channel shorter.
function FC.Moved()
    local was = now1
    if not was or was.kind == "gcd" or endsAt then return FC.Start() end
    local c = { guid = was.guid }
    if not ns.castLine.Read(c, "player") then return false end
    c.kind, c.spell, c.icon, c.over, c.moved = was.kind, was.spell, was.icon, was.over, was.moved
    if was.way == "own" and not (ns.castLine.Hidden(c.finish) or c.finish == nil) then c.moved = (was.moved or 0) + (c.finish - was.finish) / 1000 end
    run(c)
    return true
end
-- After an instant spell, if you ticked that: the global cooldown, the whole of it, so that it's one calm bar and not a flash of blue.
function FC.Global(b)
    if not (FC.Wants() and FC.Has("instant")) or (now1 and now1.kind ~= "gcd" and not endsAt) then return false end
    return ns.fallBack.Must("cast bar", function()
        if not f then build() end
        local _, icon = A.SpellInfo(b.id or b.spell)
        run({ kind = "gcd", guid = b.guid, unit = "player", name = b.spell, spell = b.spell, icon = icon, start = b.gs * 1000, finish = b.ge * 1000, channel = false })
        return true
    end)
end

-- What ran is over. how: "over"; "Interrupted", "Failed" (said in the bar, in grey).
function FC.End(how)
    local c = now1
    if not (c and f) then return false end
    local now, word = GetTime(), how ~= "over" and how or nil
    if not endsAt then
        -- (Where it was, in the bar's own measure: CastLine hides it and forgets.)
        local own = c.way == "own"
        local total = own and (c.finish - c.start) / 1000 or 1
        local at = own and ns.castLine.At(c, now) or c.channel and 0 or 1
        if not word and own and c.finish / 1000 - now < FC.HOLD then at = c.channel and 0 or total end
        ns.castLine.Stop(f.bar)
        f.bar:SetMinMaxValues(0, math.max(0.001, total))
        f.bar:SetValue(at)
        f.bar:Show()
    end
    if word then
        local g = ns.castLine.GREY
        f.bar:SetStatusBarColor(g[1], g[2], g[3], 1)
        f.name:SetText(word)
        f.stretch:SetValue(0)
        f.line:Hide()
        c.word = word
    end
    if not c.word or word then endsAt = now + (word and FC.SAY or FC.HOLD) end
    driver:Show()
    return true
end
-- Gone at once, with all that's on it.
function FC.PutAway()
    now1, endsAt = nil, nil
    if not f then return end
    ns.castLine.Stop(f.bar)
    f.mark:Hide()
    f:Hide()
end

-- One frame of a cast, and of the moment after it.
function FC.Look(now)
    local c = now1
    if c and endsAt then
        if now >= endsAt then
            FC.PutAway()
            FC.quietAt = now + FC.STOCK_AFTER
            FC.Sample()
        end
    elseif c then
        local long = FC.Stretch(c)
        local own = c.way == "own"
        paint(c, long > 0 and own and now >= c.finish / 1000 - long)
        if c.kind == "gcd" and now >= c.finish / 1000 then FC.End("over") end
    end
    -- (The game's own bar shows by an animation as it fades away, whatever its alpha is set to.)
    for _, name in ipairs(FC.STOCK) do if ns.fade.Again(name) then FC.stats.stock = FC.stats.stock + 1 end end
    return now1 ~= nil or now < (FC.quietAt or 0)
end
ns.perf.SetOnUpdate(driver, function(self)
    local ok, more = ns.fallBack.Must("cast bar", FC.Look, GetTime())
    if not (ok and more) then self:Hide() end
end)
FC._driver = driver                                       -- (tests)
function FC.Shown() return now1, endsAt end               -- (tests, diagnostics)

-------------------------------------------------------------------------------
-- What the game tells
-------------------------------------------------------------------------------
-- fn(guid, id), for your own casts while it's on. One error, and the game's bar is back.
local function hear(event, fn)
    ns:On(event, function(unit, guid, id)
        if unit == "player" and not FC.testing and FC.On() then ns.fallBack.Must("cast bar", fn, guid, id) end
    end)
end
-- Is this word about the cast on the bar? (A press that came too early fails too, with a number of its own.) sure: it has to say so.
function FC.Mine(guid, sure)
    guid = A.Safe(guid)
    if not now1 or now1.kind == "gcd" then return false end
    if guid and now1.guid then return guid == now1.guid end
    return not sure
end
function FC.OnStop(guid) if FC.Mine(guid) and not endsAt then FC.End("over") end end
function FC.OnInterrupted(guid) if FC.Mine(guid) then FC.End("Interrupted") end end
function FC.OnFailed(guid) if FC.Mine(guid, true) and not now1.word then FC.End("Failed") end end
hear("UNIT_SPELLCAST_START", function(...) FC.Start(...) end)
hear("UNIT_SPELLCAST_CHANNEL_START", function(...) FC.Start(...) end)
hear("UNIT_SPELLCAST_DELAYED", function() FC.Moved() end)
hear("UNIT_SPELLCAST_CHANNEL_UPDATE", function() FC.Moved() end)
hear("UNIT_SPELLCAST_STOP", function(guid) FC.OnStop(guid) end)
hear("UNIT_SPELLCAST_CHANNEL_STOP", function(guid) FC.OnStop(guid) end)
hear("UNIT_SPELLCAST_INTERRUPTED", function(guid) FC.OnInterrupted(guid) end)
hear("UNIT_SPELLCAST_FAILED", function(guid) FC.OnFailed(guid) end)

-------------------------------------------------------------------------------
-- On and off
-------------------------------------------------------------------------------
-- A made-up cast while Flow Edit Mode is on, to move it by: it doesn't run.
function FC.Sample()
    if now1 then return end
    local on = FC.On() and ns.ButtonsEditing()
    if not on then
        if f then f:Hide() end
    else
        if not f then build() end
        f.name:SetText(FC.NAME)
        f.name:SetTextColor(1, 1, 1)
        f.secs:SetText(FC.Has("secs") and "0.9s" or "")
        f.icon:SetTexture("Interface\\Icons\\Spell_Nature_HealingTouch")
        local c = ns.castLine.AMBER
        f.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
        f.bar:SetMinMaxValues(0, 2.5); f.bar:SetValue(1.6); f.bar:Show()
        FC.Stretch({ kind = "cast", way = "own", start = 0, finish = 2500 })
        f.mark:Hide()
        f:Show()
    end
    if f then ns.ties.Add(f.handle); f.handle:Refresh() end
end
-- The game's bar goes while this one is on, and comes back.
function FC.Stock()
    local on = FC.On()
    if not on and not FC.away then return end
    if on then ns.fade.Set("cast bar", FC.STOCK, true) else ns.fade.Give("cast bar"); FC.Stale() end
    FC.away = on or nil
end
-- Its fading away was stopped while it was out of sight, so it may still be up from a cast long over. The game shows it at the next one.
function FC.Stale()
    local stock = FC.StockFrame()
    if FC.stats.stock == 0 or not (stock and stock:IsShown()) or stock.isInEditMode or (stock.IsProtected and stock:IsProtected()) then return false end
    if ns.castLine.Read({}, "player") then return false end
    stock:Hide()
    return true
end
-- After any choice: everything as it's chosen now.
function FC.Refresh()
    if not FC.On() then
        FC.PutAway()
    else
        ns.fallBack.Must("cast bar", function()
            FC.Layout()
            if not now1 then FC.Sample() elseif not endsAt then run(now1) end
        end)
    end
    FC.Stock()
    ns.craftBar.Hang()
end
function FC.Set(key, value)
    cfg()[key] = value
    FC.Refresh()
    ns.ties.Later()
    ns.editPanes.Again("unitframes")
end
function FC.SetOn(on)
    cfg().on = on and true or false
    FC.Refresh()
    ns.frameChoices.Changed("player")           -- (its own cast bar makes room, or is there again)
    ns.editPanes.Again("unitframes")
end
-- Back where the game's stands, at its first size.
function FC.Reset()
    local s = cfg()
    s.point, s.scale, s.width, s.high = nil, nil, nil, nil
    if ns.db.screen.ties then ns.db.screen.ties.castbar = nil end
    FC.Layout()
    FC.Place()
    FC.Refresh()
end
-- The frame others hang under it by (the batch's bar), while it's the one that shows.
function FC.Stands() return FC.On() and f or nil end

ns:Register("fallBack", "cast bar", { name = FC.NAME, stands = FC.Ticked, back = {
    { "the game's cast bar in sight", function() ns.fade.Give("cast bar"); FC.away = nil; FC.Stale() end, fight = true },
    { "Flow's out of the way", function() FC.PutAway(); driver:Hide() end, fight = true },
    { "the batch's bar under the game's", function() ns.craftBar.Hang() end, fight = true },
    { "your own frame's cast bar, if it had one", function() ns.frameChoices.Changed("player") end },
} })
ns:On("PLAYER_LOGIN", function() ns.perf.After(1, function() FC.Refresh() end, "see") end)
local function again() if f then ns.fallBack.Try("cast bar", FC.Layout) end end
ns:On("UI_SCALE_CHANGED", again)
ns:On("DISPLAY_SIZE_CHANGED", again)
ns.style.OnChange(again)

-- (A self-test starts with it off, and without your choices.)
ns:Register("testAside", "cast bar", {
    take = function()
        ns.db.screen = ns.db.screen or {}
        local that = { ns.db.screen, ns.db.screen.castBar, FC.first, now1, endsAt, FC.stats, FC.away }
        ns.db.screen.castBar, FC.first, FC.testing, now1, endsAt, FC.away = nil, false, true, nil, nil, nil
        FC.stats = { casts = 0, hidden = 0, stock = 0 }
        return that
    end,
    back = function(that)
        if f then ns.castLine.Stop(f.bar); f:Hide(); f.mark:Hide() end
        that[1].castBar, FC.first, FC.testing, FC.stats, FC.away = that[2], that[3], nil, that[6], that[7]
        now1, endsAt = nil, nil
        if f then FC.Layout(); FC.Place() end
    end,
})

-------------------------------------------------------------------------------
-- What can be chosen
-------------------------------------------------------------------------------
FC.NEXT = "Show when your next press counts"
FC.NEXT_TIP = "The blue end of the bar: from its line on the game keeps your next press and casts it as soon as it can. The bar turns blue there, and the spell that waits stands at its end."
local function tick(key, text, tip, off)
    return function()
        return { kind = "castbar", key = key, text = text, tip = tip, stay = true, checked = FC.Has(key), disabled = off and off() or nil,
            refresh = function(it) it.checked = FC.Has(key); it.disabled = off and off() or nil end,
            func = function() FC.Set(key, not FC.Has(key)) end }
    end
end
function FC.MenuRows()
    local parts = {
        function() return { title = true, text = FC.NAME } end,
        function()
            return { kind = "castbar", key = "shown", text = "Show Flow Cast Bar", tip = "Untick and the game's own is back.", stay = true, checked = FC.Ticked(),
                refresh = function(it) it.checked = FC.Ticked() end, func = function() FC.SetOn(not FC.Ticked()) end }
        end,
        tick("next", FC.NEXT, FC.NEXT_TIP),
        tick("icon", "Spell icon"),
        tick("secs", "Seconds left"),
        tick("instant", "After instant spells too", "The global cooldown as a bar, with the same blue end.", function() return not FC.Has("next") end),
        function()
            return { kind = "castbar", key = "edit", text = "Move in Flow Edit Mode", menuOnly = true, tip = "Drag it where you want it; Ctrl + wheel sizes it.",
                func = function() return ns.editPanes.Open("unitframes", "player") end }
        end,
        function()
            return { kind = "castbar", key = "settings", text = "Open in Flow HUD", menuOnly = true, tip = "The same choices, under Unit frames, You.",
                func = function() return ns.framePage.Open("player") end }
        end,
    }
    for _, l in ipairs({ { "width", "Width", FC.WIDTHS, 1 }, { "high", "Height", FC.HEIGHTS, 2 } }) do
        parts[#parts + 1] = function() return { title = true, text = l[2] } end
        for _, v in ipairs(l[3]) do
            parts[#parts + 1] = function()
                return ns.menu.Radio("castbar", l[2], tostring(v), function() return select(l[4], FC.Size()) == v end, function() FC.Set(l[1], v) end)
            end
        end
    end
    return ns.menu.SafeRows(parts, "castbar")
end
function FC.OpenMenu() return ns.menu:Open(FC.MenuRows(), { again = FC.MenuRows }) end
-- For the page of your own frame in Flow HUD, under its "Cast bar": the same, but for the switch, which is that line.
function FC.PageRows()
    local items = {}
    for _, it in ipairs(FC.MenuRows()) do if it.key ~= "shown" then items[#items + 1] = it end end
    return ns.editPanes.PaneRows(items, FC.NAME)
end

ns:Register("editFrame", "castbar", { name = FC.NAME, frame = "FlowCastBar", own = true })
ns:Register("menuWindow", "castbar", { label = FC.NAME, kind = "bar", order = 31,
    tip = "Your casts, in place of the game's bar, and from when on your next press counts. Unticked, the game's own.",
    get = function() return FC.Ticked() end, set = function(on) FC.SetOn(on) end })
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat", window = "castbar", label = FC.NAME, note = "(not checked in game yet)",
        tip = "Your casts and channels on a bar of Flow's, in place of the game's. Its blue end is when your next press already counts: from the line on "
            .. "the game keeps a press and casts it as soon as it can. Right-click the bar for its choices, move it in Flow Edit Mode. Unticked, or after an error, the game's own is there.",
        synonyms = { "cast bar", "casting", "channel", "latency", "lag", "spell queue", "early", "next press" },
        get = function() return FC.Ticked() end,
        set = function(on) FC.SetOn(on) end,
    })
end

ns.commands.castbar = function(arg)
    arg = (arg or ""):lower():match("^%s*(%S*)") or ""
    if arg == "on" or arg == "off" then FC.SetOn(arg == "on") elseif arg == "reset" then FC.Reset() end
    ns:Print(string.format("Flow Cast Bar: %s. /flow castbar on, off, reset (move it in Flow Edit Mode; right-click it for its choices)",
        FC.Ticked() and (FC.On() and "on" or "off until a /reload, after an error") or "off"))
end
ns:Register("commandWords", "castbar", { { "on" }, { "off" }, { "reset" } })

-- The diagnostics.
function FC.Lines()
    local w, h = FC.Size()
    local st = FC.stats
    local p = cfg().point
    return { string.format("  Flow Cast Bar: %s%s, %d x %d, %s; next press %s, icon %s, seconds %s, instants %s", FC.On() and "on" or "off", cfg().on == nil and " (not chosen)" or "", w, h,
        p and "moved by you" or "where the game's stands", tostring(FC.Has("next")), tostring(FC.Has("icon")), tostring(FC.Has("secs")), tostring(FC.Has("instant"))),
        string.format("  casts on it %d, with hidden times %d%s; the game's own kept out of sight as it faded %d time(s)", st.casts, st.hidden,
            st.refused and ("; no blue end for one: " .. st.refused) or "", st.stock) }
end
