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
-- A CRAFTING BATCH (26.53.290, Crafting/CraftBar.lua): "the total professions bar from Flow should probably be integrated into the Flow Cast Bar".
-- While you make several of something the bar is the cast in hand as always; its name is the thing with the count ("Charred Wolf Meat 3/10"), at
-- the right stands the time for all of them ("1m 4s left"; a cast's own seconds have no word), and a thin line along its lower edge is the whole batch. Between two casts it stays up as it
-- is. No blue end while you make things: no next press of yours is part of that.
-- (26.53.295) Its icon is the thing you make, of a single one too where Flow knows it (CB.Picture), from the first to the last.
--
-- THE GAME'S BAR is out of sight while this one is on (Fade.lua, its own fading away too: 26.53.301), and back at once when it's off or has an
-- error (registry "fallBack").
-- Nothing here runs while nobody casts.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local FC = {}
ns.castBar = FC

FC.NAME = "Flow Cast Bar"
FC.STOCK = { "PlayerCastingBarFrame", "CastingBarFrame" }     -- (its name on this client, and on older ones)
FC.WIDTHS, FC.HEIGHTS = { 160, 200, 240, 300 }, { 12, 16, 20, 26 }
FC.BOUNDS = { width = { 100, 600 }, high = { 10, 50 } }      -- (26.53.317: a size of your own, typed on its page)
FC.WIDTH, FC.HEIGHT = 240, 20
FC.HOLD = 0.25           -- it stays this long after a cast: a kept spell follows within that, so the bar doesn't blink between two
FC.SAY = 0.8             -- how long "Interrupted" stands
FC.SAY_BATCH = 1.5       -- and "Stopped at 3/10"
FC.REST = 3.5            -- between two of a batch: gone after this long, whatever anybody says (the batch itself is over sooner: CB.IDLE)
FC.DIM = 0.42            -- how much of its blue the stretch has until you're in it
FC.X, FC.Y = 0, -230     -- from the middle of the screen, where the game's own bar can't say where it stands
FC.stats = { casts = 0, hidden = 0 }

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
-- A choice that's there until you take it off (next, icon, secs, batch), or the other way round (instant).
function FC.Has(key)
    if key == "instant" then return cfg().instant == true end
    return cfg()[key] ~= false
end
function FC.Wants() return FC.On() and FC.Has("next") end
-- Is the whole of a batch shown on it?
function FC.Holds() return FC.On() and FC.Has("batch") end
function FC.Size() return cfg().width or FC.WIDTH, cfg().high or FC.HEIGHT end
function FC.Scale() return cfg().scale or 1 end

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

function FC.Layout()
    if not f then return end
    local w, h = FC.Size()
    ns.castFace.Lay(f, w, h, FC.Has("icon"), FC.Has("secs"))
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

-- What this bar has more than another of its look (CastFace.lua): the blue end's colour, and the icon of what waits. (The sample's too: CastPage.lua.)
function FC.Dress(face)
    local c = ns.theme.queued
    face.stretch:SetStatusBarColor(c[1] * FC.DIM, c[2] * FC.DIM, c[3] * FC.DIM, 1)
    face.mark = ns.spellQueue.NewMark(face.top, FC.HEIGHT)
    face.mark:SetPoint("LEFT", face, "RIGHT", 4, 0)
end
local function build()
    f = CreateFrame("Frame", "FlowCastBar", UIParent)
    FC.frame = f
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    ns.castFace.New(f)
    FC.Dress(f)
    FC.Layout()
    FC.Place()
    ns.Placed(f, function() FC.Place() end)
    f.handle = ns:MoveHandle(f, { name = "your cast bar", title = FC.NAME, save = cfg, edit = true, pane = "castbar",
        tie = { key = "castbar", name = FC.NAME, room = FC.Room, stands = FC.On, placed = function() return cfg().point ~= nil end },
        menu = function() return FC.OpenMenu() end })
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then FC.OpenMenu() end end)
    ns.RightOnly(f)           -- (a left-click goes through it, into the world)
end
function FC.Frame() if not f then build() end return f end

-- The blue end, for what runs now. Looked at in every frame of a cast: the global cooldown is read a moment after the start, and a hit
-- moves the end. Drawn again only when it changed.
function FC.Stretch(c)
    local SQ = ns.spellQueue
    local own, long = c.way == "own", 0
    if FC.Has("next") and not (c.craft or c.batch) then
        local b = SQ.busy
        long = FC.Length(c.kind, c.spell, own and c.finish / 1000 or nil, b and b.guid == c.guid and b.ge or nil, SQ.Window(),
            own and (c.finish - c.start) / 1000 or nil)
    end
    if c.long and math.abs(c.long - long) < 0.001 then return long end
    c.long = long
    -- (A channel empties towards its left end; one whose times are hidden and that the game won't time fills up, as a cast.)
    local right, shown = not c.channel or c.way == "eased", long > 0
    if shown then
        -- (The whole cast, hidden or not, and the window from its end: the game works out how wide that is.)
        local ok, err = pcall(function()
            ns.castFace.Ends(f, long, own and (c.finish - c.start) / 1000 or ns.castLine.Duration(c.unit, c.channel):GetTotalDuration(), right)
        end)
        if not ok then shown, FC.stats.refused = false, tostring(err) end
    end
    if not shown then ns.castFace.Ends(f, 0, 1, right) end
    return shown and long or 0
end

-- What waits, at the bar's end. how: SpellQueue's word for it (nil: nothing).
function FC.Next(p, how)
    if not f then return end
    if how and now1 and not (now1.craft or now1.batch) and FC.Wants() then ns.spellQueue.Dress(f.mark, p, how) else f.mark:Hide() end
end

-- The batch's part of it: the name with the count, the time left for all of them, and how far the whole is.
local function whole(c, now)
    local b = c.batch
    if not c.stopped then ns.castFace.Secs(f, FC.Has("secs") and ns.craftBar.Secs(b, now) or "") end
    ns.castFace.Say(f, ns.craftBar.Words(b))
    ns.castFace.Whole(f, ns.craftBar.Move(b, now), b.total)
    ns.craftBar.Seen(b, f, FC.NAME)
end
-- A cast, a channel or a global cooldown is on the bar from now on.
local function run(c)
    endsAt = nil
    c.long, c.blue, c.rest, c.stopped = nil, nil, nil, nil
    c.batch = c.kind == "cast" and FC.Has("batch") and ns.craftBar.Owned(c.spell) or nil
    c.text, c.form = FC.Has("secs") and not c.batch and f.secs or nil, FC.Form(c.moved)
    c.slip = function(err) ns.fallBack.Fail("cast bar", err) end
    c.after = function() if now1 == c then FC.End("over") end end
    f.secsSaid = nil
    if not c.text then ns.castFace.Secs(f, "") end
    now1 = c
    if c.batch then whole(c, GetTime()) else ns.castFace.Say(f, c.name); ns.castFace.Whole(f, nil) end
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
    c.kind = c.channel and "channel" or "cast"
    c.spell = A.Safe(c.name) or (A.SpellInfo(A.Safe(id)))
    c.craft = A.Safe(c.craft) == true
    c.icon = not c.channel and (c.craft or ns.craftBar.Owned(c.spell)) and ns.craftBar.Picture(c.spell) or FC.Icon(c.channel)
    c.over = function() return not ns.castLine.Read({}, "player") end
    run(c)
    FC.stats.casts = FC.stats.casts + 1
    if c.way ~= "own" then FC.stats.hidden = FC.stats.hidden + 1 end
    FC.Next(ns.spellQueue.press, ns.spellQueue.Shows(ns.spellQueue.press))
    return true
end
-- A hit set it back, or cut a channel shorter.
function FC.Moved()
    local was = now1
    if not was or was.kind == "gcd" or endsAt then return FC.Start() end
    local c = { guid = was.guid }
    if not ns.castLine.Read(c, "player") then return false end
    c.kind, c.spell, c.icon, c.over, c.moved, c.craft = was.kind, was.spell, was.icon, was.over, was.moved, was.craft
    if was.way == "own" and not (ns.castLine.Hidden(c.finish) or c.finish == nil) then c.moved = (was.moved or 0) + (c.finish - was.finish) / 1000 end
    run(c)
    return true
end
-- After an instant spell, if you ticked that: the global cooldown, the whole of it, so that it's one calm bar and not a flash of blue.
function FC.Global(b)
    if not (FC.Wants() and FC.Has("instant")) or (now1 and now1.kind ~= "gcd" and (not endsAt or now1.rest)) then return false end
    return ns.fallBack.Must("cast bar", function()
        if not f then build() end
        local _, icon = A.SpellInfo(b.id or b.spell)
        run({ kind = "gcd", guid = b.guid, unit = "player", name = b.spell, spell = b.spell, icon = icon, start = b.gs * 1000, finish = b.ge * 1000, channel = false })
        return true
    end)
end

-- What ran is over. how: "over"; "Interrupted", "Failed" (said in the bar, in grey; of a batch: "Stopped at 3/10").
-- One of a batch with more to come: the bar stays as it is until the next one begins.
function FC.End(how)
    local c = now1
    if not (c and f) then return false end
    local now, word = GetTime(), how ~= "over" and how or nil
    if word and c.batch then word = ns.craftBar.StopWords(c.batch) end
    c.rest = not word and c.batch ~= nil and not c.stopped and ns.craftBar.Running() == c.batch or nil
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
        ns.castFace.Say(f, word)
        if c.batch then f.secsSaid = nil; ns.castFace.Secs(f, "") end
        f.stretch:SetValue(0)
        f.line:Hide()
        c.word = word
    end
    if not c.word or word then
        local long = word and FC.SAY or FC.HOLD
        if c.rest then long = FC.REST elseif c.batch then long = (word or c.stopped) and FC.SAY_BATCH or FC.SAY end
        endsAt = now + long
    end
    driver:Show()
    return true
end
-- Something of the batch has changed (CraftBar.lua): one is done, or it's over.
local function batch()
    local c = now1
    if not (c and c.batch) then return end
    if c.batch.stopped and not c.stopped then
        c.stopped = true
        if ns.castLine.On(f.bar) then
            -- (The one in hand may still go on, as at the start of a fight: its own seconds, and the bar says that no more will come.)
            f.secsSaid = nil
            c.text, c.form, c.tenth = FC.Has("secs") and f.secs or nil, FC.Form(c.moved), nil
        else return FC.End("Stopped") end
    elseif c.rest and ns.craftBar.Running() ~= c.batch then
        c.rest, endsAt = nil, GetTime() + FC.SAY
    end
    if not c.word then whole(c, GetTime()) end
end
function FC.Batch() if now1 and now1.batch then ns.fallBack.Must("cast bar", batch) end end
-- Gone at once, with all that's on it.
function FC.PutAway()
    now1, endsAt = nil, nil
    if not f then return end
    ns.castLine.Stop(f.bar)
    f.mark:Hide()
    f:Hide()
end

-- One frame of a cast, and of the moment its word stands. -> is there more to come?
function FC.Look(now)
    local c = now1
    if c and c.batch and not c.stopped and not c.word then whole(c, now) end
    if c and endsAt then
        if c.rest and ns.craftBar.Running() ~= c.batch then c.rest, endsAt = nil, math.min(endsAt, now + FC.HOLD) end
        if now >= endsAt then
            FC.PutAway()
            FC.Sample()
        end
    elseif c then
        local long = FC.Stretch(c)
        local own = c.way == "own"
        paint(c, long > 0 and own and now >= c.finish / 1000 - long)
        if c.kind == "gcd" and now >= c.finish / 1000 then FC.End("over") end
    end
    return now1 ~= nil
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
        ns.castFace.Say(f, FC.NAME)
        ns.castFace.Whole(f, nil)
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
-- (26.53.301) At the end of a cast that went well the game lets its bar fade away only if its alpha isn't 0, so behind Flow's it stays up, full, from a cast
-- long over. See-through then, as it is after a fade of its own; the game gives it its alpha at the next cast. Not Hide(): that has the
-- game lay out what stands along the screen's foot in Flow's name, which it may refuse in a fight.
function FC.Stale()
    local stock = FC.StockFrame()
    if not FC.away or not (stock and stock:IsShown()) or stock.isInEditMode or ns.castLine.Read({}, "player") then return false end
    stock:SetAlpha(0)
    return true
end
-- After any choice: everything as it's chosen now.
function FC.Refresh()
    if not FC.On() then
        FC.PutAway()
    else
        ns.fallBack.Must("cast bar", function()
            FC.Layout()
            if now1 and now1.rest and not FC.Holds() then FC.PutAway() end
            if now1 then if not endsAt then run(now1) end
            elseif not FC.Start() then FC.Sample() end        -- (switched on in the middle of a cast)
        end)
    end
    FC.Stock()
    ns.craftBar.Refresh()
end
function FC.Set(key, value)
    cfg()[key] = value
    FC.Refresh()
    ns.ties.Later()
    ns.editPanes.Again("castbar")
end
function FC.SetOn(on)
    cfg().on = on and true or false
    FC.Refresh()
    ns.frameChoices.Changed("player")           -- (its own cast bar makes room, or is there again)
    for _, tab in ipairs({ "castbar", "unitframes" }) do ns.editPanes.Again(tab) end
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
ns:Register("fallBack", "cast bar", { name = FC.NAME, stands = FC.Ticked, back = {
    { "the game's cast bar in sight", function() ns.fade.Give("cast bar"); FC.Stale(); FC.away = nil end, fight = true },
    { "Flow's out of the way", function() FC.PutAway(); driver:Hide() end, fight = true },
    { "a batch's own bar, under the game's", function() ns.craftBar.Refresh() end, fight = true },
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
        FC.stats = { casts = 0, hidden = 0 }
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
FC.MAKING = "Making several of something"
FC.BATCH_TIP = "While you make several of something: the count in its name, the time left for all of them, and a thin line along the lower edge for the whole batch. Unticked, that's on a bar of its own."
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
        tick("instant", "After instant spells too", "The global cooldown as a bar, with the same blue end.", function() return not FC.Has("next") end),
        tick("icon", "Spell icon"),
        tick("secs", "Seconds left"),
        function() return ns.editPanes.MoveRow("castbar") end,
        function()
            return { kind = "castbar", key = "home", text = "Back to its first place", menuOnly = true, tip = "Where the game's cast bar stands, at its first size.", func = FC.Reset }
        end,
        function()
            return { kind = "castbar", key = "settings", text = "Open in Flow HUD", menuOnly = true, tip = "The same choices, with a sample.",
                func = function() return ns.editPanes.Show("castbar") end }
        end,
        function() return { title = true, text = FC.MAKING } end,
        tick("batch", "Whole batch", FC.BATCH_TIP),
        ns.craftBar.TickRow,
    }
    for _, l in ipairs({ { "width", "Width", FC.WIDTHS, 1 }, { "high", "Height", FC.HEIGHTS, 2 } }) do
        local function get() return (select(l[4], FC.Size())) end
        local own = { id = "castbar." .. l[1], least = FC.BOUNDS[l[1]][1], most = FC.BOUNDS[l[1]][2], get = get, set = function(v) FC.Set(l[1], v) end }
        parts[#parts + 1] = function() return { title = true, text = l[2] } end
        for _, v in ipairs(l[3]) do
            parts[#parts + 1] = function()
                local row = ns.menu.Radio("castbar", l[2], tostring(v), function() return get() == v end, function() FC.Set(l[1], v) end)
                row.value, row.own = v, own
                return row
            end
        end
        -- (Typed on the page, which has a box for it; a menu says the number, and is the way there.)
        parts[#parts + 1] = function()
            local function mine() for _, v in ipairs(l[3]) do if get() == v then return false end end return true end
            local row = ns.menu.Radio("castbar", l[2], mine() and string.format("Own: %d", get()) or "Own...", mine, function() ns.editPanes.Show("castbar") end)
            local tick = row.refresh
            row.refresh = function(it) tick(it); it.text = mine() and string.format("Own: %d", get()) or "Own..." end
            row.menuOnly, row.stay = true, nil
            return row
        end
    end
    return ns.menu.SafeRows(parts, "castbar")
end
function FC.OpenMenu() return ns.menu:Open(FC.MenuRows(), { again = FC.MenuRows }) end
ns:Register("editFrame", "castbar", { name = FC.NAME, frame = "FlowCastBar", own = true, sample = function() FC.Sample() end })
ns:Register("menuWindow", "castbar", { label = "Cast bar", title = FC.NAME, kind = "bar", part = "bars", order = 30, same = FC.NAME,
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
    local out = { string.format("  Flow Cast Bar: %s%s, %d x %d, %s; next press %s, icon %s, seconds %s, instants %s", FC.On() and "on" or "off", cfg().on == nil and " (not chosen)" or "", w, h,
        p and "moved by you" or "where the game's stands", tostring(FC.Has("next")), tostring(FC.Has("icon")), tostring(FC.Has("secs")), tostring(FC.Has("instant"))),
        string.format("  casts on it %d, with hidden times %d%s", st.casts, st.hidden, st.refused and ("; no blue end for one: " .. st.refused) or ""),
        "  the game's: " .. ns.fade.Say(_G[FC.STOCK[1]] and FC.STOCK[1] or FC.STOCK[2]) }
    for _, l in ipairs(ns.craftBar.Lines()) do out[#out + 1] = l end
    return out
end
