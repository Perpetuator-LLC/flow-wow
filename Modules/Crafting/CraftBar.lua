-------------------------------------------------------------------------------
-- Flow - Crafting/CraftBar.lua
-- Making several at once (Create All, or a count): how far the whole batch is, "Charred Wolf Meat 3/10", and the time for all of them, "21s left".
--
-- (26.53.290) "The total professions bar from Flow should probably be integrated into the Flow Cast Bar if the user has it enabled, else we can
-- show both." Two places, never both:
--   * in Flow Cast Bar, while that's on and "Whole batch" ticked (Rotation/CastBar.lua, FC.Holds): one bar says it all;
--   * else on a bar of its own, Flow Crafting Bar: under the cast bar that shows, the middle of the one under the middle of the other, until
--     you move it in Flow Edit Mode. It looks as Flow Cast Bar does (UI/CastFace.lua) and has its size. It was off centre before: the bar was
--     centred, and its icon stood outside of it at the left. And it was as wide as its words; now it's one width and a long name is cut.
--
-- It fills evenly from the start of the first to the end of the last (26.53.158: "instead of showing it in step
-- functions, we could actually show the entire thing as a smooth progress
-- meter"), says "Stopped at 3/10" if you move or cancel, and goes a moment after.
--
-- It can never stay up (0.35.235: "I got attacked in the middle of making my
-- bandages and the total progress bar got stuck on, had to reload to make it
-- go away: that should never happen"). The batch ended without the game
-- naming the interrupted cast, so nothing closed the bar. Now a batch also
-- ends when a fight starts, when an interruption comes with no readable
-- name, and when nothing has been cast for CB.IDLE seconds: whatever the
-- game does or doesn't say, the bar goes.
-------------------------------------------------------------------------------

local _, ns = ...
local CB = {}
ns.craftBar = CB

CB.NAME = "Flow Crafting Bar"
-- castSecs, castStart: how long one takes, and when the one being made began. pace: how long that one takes, nil when it isn't known.
-- read: the game said so (else it's what its spell says it takes, or how long one took by Flow's own clock). shown, movedAt: how far the bar is, in things
-- made, and since when. For the diagnostics: how (whose word castSecs is), began, madeAt (the first's start, the last one made), firstLeft, lastLeft, on
-- (the time left as it stood on the screen, first and last, and on which bar).
local batch          -- { name, total, done, icon, stopped, lastAt, castSecs, castStart, pace, shown, movedAt, ... }
CB.NEAR = 0.5        -- by Flow's own clock one took longer or shorter than thought: only by this many seconds and more is it believed
CB.IDLE = 2.5        -- seconds with nothing being made before the batch is taken as over
CB.UNDER = 14        -- how far under the game's cast bar it hangs
local bar

local function cfg()
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.craftBar = ns.db.screen.craftBar or {}
    return ns.db.screen.craftBar
end
-- Yours to switch off. And is it the one that shows a batch?
function CB.Ticked() return ns.db ~= nil and cfg().on ~= false end
function CB.Stands() return CB.Ticked() and not ns.castBar.Holds() end

function CB.Scale() return cfg().scale or 1 end

-- Under the bar of the single casts until you move it: Flow Cast Bar while that's the one (26.53.272), else the game's.
ns.ties.FIRST.craftbar = { to = "castbar", side = "bottom", at = "c" }
function CB.Place()
    if not bar then return end
    local s, FC = cfg(), ns.castBar
    ns.RestorePlace(bar, s, FC.X, FC.Y - 30)
    if not s.point then
        local own = FC.On() and FC.Frame() or nil
        local cast = own or FC.StockFrame()
        if cast then
            bar:ClearAllPoints()
            bar:SetPoint("TOP", cast, "BOTTOM", 0, own and -ns.guides.TOUCH or -CB.UNDER)
        end
    end
    if bar.handle then ns.ties.Add(bar.handle) end        -- (made during a self-test, it isn't among your pieces yet)
    ns.ties.Later()
end
function CB.Layout()
    if not bar then return end
    local w, h = ns.castBar.Size()
    ns.castFace.Lay(bar, w, h, ns.castBar.Has("icon"), ns.castBar.Has("secs"))
end
local function build()
    local f = CreateFrame("Frame", "FlowCraftBar", UIParent)
    bar = f
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    ns.castFace.New(f)
    CB.Layout()
    CB.Place()
    ns.Placed(f, CB.Place)
    f.handle = ns:MoveHandle(f, { name = "the crafting bar", title = CB.NAME, save = cfg, edit = true, pane = "castbar",
        off = function() return not CB.Stands() end,
        tie = { key = "craftbar", name = CB.NAME, stands = CB.Stands, placed = function() return cfg().point ~= nil end, first = function() return ns.castBar.On() end },
        menu = function() return CB.OpenMenu() end })
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then CB.OpenMenu() end end)
    ns.RightOnly(f)
    return f
end

-- Pure: seconds until the batch is done, or nil when one cast's length
-- isn't known yet. castSecs: how long one takes; into: seconds into the
-- one being made now.
function CB.Left(total, done, castSecs, into)
    if not (castSecs and castSecs > 0) then return nil end
    local left = (total - done) * castSecs - math.max(0, math.min(castSecs, into or 0))
    return math.max(0, left)
end
-- Pure: "21s", "1m 4s", "1h 5m".
function CB.Span(seconds)
    seconds = math.ceil((seconds or 0) - 0.001)
    if seconds >= 3600 then
        local m = math.ceil(seconds / 60)
        return string.format(m % 60 > 0 and "%dh %dm" or "%dh", math.floor(m / 60), m % 60)
    end
    if seconds >= 60 then
        local s = seconds % 60
        return string.format(s > 0 and "%dm %ds" or "%dm", math.floor(seconds / 60), s)
    end
    return math.max(0, seconds) .. "s"
end
function CB.StopWords(b) return string.format("Stopped at %d/%d", b.done, b.total) end
-- What the bar says: its name and the count ("Charred Wolf Meat", "3/10"), or "Stopped at 3/10" alone.
function CB.Words(b)
    if b.stopped then return CB.StopWords(b) end
    if b.said ~= b.done then b.said, b.count = b.done, string.format("%d/%d", b.done, b.total) end
    return b.name, b.count
end
-- And the time left for all that's still to be made, "1m 4s left"; "" when that isn't known or there's none. now: the time. (The word, always: a cast's own
-- seconds stand in the same place.)
function CB.Secs(b, now)
    local left = not b.stopped and b.done < b.total and CB.Left(b.total, b.done, b.castSecs, b.castStart and (now - b.castStart) or 0) or nil
    if not left then return "" end
    left = math.max(1, left)          -- (the last one is late: more is to come, so never "0s left")
    local whole = math.ceil(left - 0.001)
    if b.left ~= whole then b.left, b.leftWords = whole, CB.Span(left) .. " left" end
    return b.leftWords
end

-- It stands on the screen now, on this frame (on: that bar's name). Kept, the first and the last of them, for the diagnostics.
function CB.Seen(b, f, on)
    local words = f.secsSaid
    if not words or words == "" or words == b.lastLeft or not f.secs:IsVisible() then return end
    b.firstLeft, b.lastLeft, b.on = b.firstLeft or words, words, on
end
-- Pure: how long a spell takes, in seconds, from what it says itself; nil: it doesn't, or it's made at once.
function CB.Usual(ms) return type(ms) == "number" and ms > 0 and ms / 1000 or nil end

-- Pure: the batch, while more of it is to come. And the same when this spell is one of it (nil: the game hides which. Nothing else is cast
-- while you make things). The spell can be named differently from the recipe: the first one tells (batch.cast).
local function going(b) return b and not b.stopped and b.done < b.total and b or nil end
function CB.Owns(b, spell)
    if not going(b) then return false end
    return spell == nil or spell == b.name or spell == b.cast or (not b.cast and b.done == 0)
end
function CB.Running() return going(batch) end
function CB.Owned(spell) return CB.Owns(batch, spell) and batch or nil end
-- (26.53.295) The picture of what you make: the batch's while this spell is one of it, else of the item the recipe makes. nil: it makes none, or
-- Flow doesn't know it. (The game's for the cast is often the profession's: one blue rune for every bandage.)
function CB.Picture(spell)
    local b = CB.Owned(spell)
    if b and b.icon then return b.icon end
    local item = ns.recipes.Makes(b and b.name or spell)
    return item and ns.api.ItemIcon and ns.api.ItemIcon(item) or nil
end

-- Pure: how far the batch is at `now`, in things made: what's done, and how much of the one being made. Late, it waits at the
-- whole number. One whose times can't be read counts when it's done.
function CB.At(b, now)
    local into = b.castStart and b.pace and math.max(0, math.min(1, (now - b.castStart) / b.pace)) or 0
    return math.min(b.total, b.done + into)
end
-- How far the bar is then (kept in b): never back, and where it has to catch up (one was done early) at most CB.CATCH times as
-- fast as things are made, so it never jumps. Stopped, it stays. Without times it goes a step at a time.
CB.CATCH = 3
function CB.Move(b, now)
    local was, to = b.shown or 0, CB.At(b, now)
    if not b.stopped and to > was then
        b.shown = b.pace and math.min(to, was + math.max(0, now - (b.movedAt or now)) * CB.CATCH / b.pace) or to
    end
    b.movedAt = now
    return b.shown or 0
end

-- Pure: is the batch over without a word from the game? Nothing is being
-- cast, and nothing has been for `idle` seconds.
function CB.Stalled(b, now, casting, idle)
    if not b or b.stopped or b.done >= b.total then return false end
    if casting then return false end
    return (now - (b.lastAt or now)) > (idle or CB.IDLE)
end

-- For the frame that moves it (UI/CastLine.lua): how far, and whether that's the last of it.
local function follow(now)
    if not batch then return 0, true end
    local at = CB.Move(batch, now)
    return at, batch.stopped or at >= batch.total
end
-- Off the screen (in Flow Edit Mode: the made-up one is there again).
local function away()
    if not bar then return end
    ns.castLine.Unfollow(bar.bar)
    bar:Hide()
    CB.Sample()
end
local function write()
    local c = batch.stopped and ns.castLine.GREY or ns.castLine.AMBER
    bar.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    ns.castFace.Secs(bar, ns.castBar.Has("secs") and CB.Secs(batch, GetTime()) or "")
    ns.castFace.Say(bar, CB.Words(batch))
    CB.Seen(batch, bar, CB.NAME)
end
local function show()
    if not batch then return end
    if ns.castBar.Holds() then
        away()
        ns.castBar.Batch()
        if ns.castBar.Holds() then return end      -- (an error there: the game's bar is back, and this one under it)
    end
    if not CB.Ticked() then return away() end
    bar = bar or build()
    bar.bar:SetMinMaxValues(0, batch.total)
    bar.bar:SetValue(CB.Move(batch, GetTime()))
    if batch.stopped then ns.castLine.Unfollow(bar.bar) else ns.castLine.Follow(bar.bar, follow) end
    bar.icon:SetTexture(batch.icon or CB.Picture(batch.name) or 134400)
    write()
    bar:Show()
end

-- After any choice, here or of the cast bar's: the batch where it's shown now, in the middle of one too.
function CB.Refresh()
    CB.Layout()
    CB.Place()
    if batch then show() else away() end
end
local function finish()
    local b = batch
    ns.perf.Later(2.5, function()
        if batch == b then batch = nil; away() end
    end)
end

-- The batch is over, whatever the game said (or didn't): "Stopped at 3/10",
-- then gone.
function CB.Stop(why)
    if not batch or batch.stopped or batch.done >= batch.total then return false end
    batch.stopped = true
    ns:Log("craft", string.format("batch of %s stopped at %d/%d (%s)", tostring(batch.name), batch.done, batch.total, tostring(why)))
    show()
    finish()
    return true
end

-- A batch starts: only worth a bar for 2 or more. usual: how long its spell says one takes, in seconds (nil: not known).
function CB.Start(name, total, icon, usual)
    total = tonumber(total) or 1
    if not name or total < 2 then batch = nil; away() return end
    batch = { name = name, total = total, done = 0, icon = icon, lastAt = GetTime(), shown = 0, movedAt = GetTime(), castSecs = usual, how = usual and CB.SPELL or nil }
    CB.last = batch
    show()
end

-- One begins. start, finish: in seconds, nil when the game doesn't say (then usual, as in CB.Start, has the time for all of them from the first on).
-- (Another spell than the batch's isn't part of it.)
function CB.Begin(name, start, finish, usual)
    if not batch then return end
    if batch.done == 0 and not batch.cast then batch.cast = name end
    batch.lastAt = GetTime()
    if name and name ~= batch.name and name ~= batch.cast then return end
    batch.read = start and finish and finish > start or false
    if batch.read then batch.castSecs, batch.how = finish - start, CB.GAME
    elseif not batch.castSecs and usual then batch.castSecs, batch.how = usual, CB.SPELL end
    batch.castStart, batch.pace = batch.read and start or GetTime(), batch.castSecs
    batch.began = batch.began or batch.castStart
    show()
end

-- One cast finished (or was interrupted) with this spell name. (The spell
-- can be named differently from the recipe: the first cast after the batch
-- starts tells, batch.cast.)
function CB.Step(name, ok)
    if not (batch and name and (name == batch.name or name == batch.cast) and not batch.stopped) then return end
    -- (The game hid how long it takes: now it's known. A hair off what was thought is the clock's: believed, the time left would go up.)
    if ok and not batch.read and batch.castStart then
        local took = math.max(0.1, GetTime() - batch.castStart)
        if not batch.castSecs or math.abs(took - batch.castSecs) >= CB.NEAR then batch.castSecs, batch.how = took, CB.CLOCK end
    end
    if ok then batch.done, batch.madeAt = batch.done + 1, GetTime() else batch.stopped = true end
    batch.lastAt, batch.castStart = GetTime(), nil
    show()
    if batch.stopped or batch.done >= batch.total then finish() end
end
function CB.Current() return batch end

-- The diagnostics: the last batch, and the time left as it stood on the screen ("I don't see that right now": was it there?).
CB.GAME, CB.SPELL, CB.CLOCK = "the game's time for the cast", "what its spell says", "by Flow's clock"
function CB.Lines()
    local b = CB.last
    if not b then return { "  last batch: none since the last /reload" } end
    return { string.format("  last batch: %s, %d of %d made%s; one takes %s", tostring(b.name), b.done, b.total, b.stopped and ", then stopped" or "",
            b.castSecs and string.format("%.1f s (%s)", b.castSecs, b.how or "?") or "a time not known"),
        b.firstLeft and string.format("    time left on %s: first \"%s\", last \"%s\"%s", b.on, b.firstLeft, b.lastLeft,
            b.began and b.madeAt and string.format("; %.1f s from the first's start to the last one made", b.madeAt - b.began) or "")
            or "    time left: never on the screen" .. (ns.castBar.Has("secs") and "" or " (\"Seconds left\" is unticked)") }
end
function CB.Bar() bar = bar or build(); return bar end   -- (tests)

-- Where batches start: the old trade skill window (DoTradeSkill(index, n))
-- and the newer one (C_TradeSkillUI.CraftRecipe(recipeID, n)).
-- What the game says of a spell. -> its name, and how long it takes in seconds (nil: it doesn't say)
local function said(id)
    id = ns.api.Safe(id)
    if not id then return nil end
    local name, _, ms = ns.api.SpellInfo(id)
    return name, CB.Usual(ns.api.Safe(ms))
end
if DoTradeSkill and hooksecurefunc then
    hooksecurefunc("DoTradeSkill", function(index, n)
        local name = GetTradeSkillInfo and GetTradeSkillInfo(index)
        local icon = GetTradeSkillIcon and GetTradeSkillIcon(index)
        ns.craftCap.Started()
        CB.Start(name, n, icon)
    end)
end
if C_TradeSkillUI and C_TradeSkillUI.CraftRecipe and hooksecurefunc then
    hooksecurefunc(C_TradeSkillUI, "CraftRecipe", function(recipeID, n)
        local info = C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(recipeID)
        ns.craftCap.Started()   -- (26.53.185: one of your own ends the run Flow started)
        -- (A recipe's number is its spell's, as far as is known: taken only if that has its name.)
        local name, usual = said(recipeID)
        CB.Start(info and info.name, n, info and info.icon, info and name == info.name and usual or nil)
    end)
end

ns:On("UNIT_SPELLCAST_START", function(unit, _, id)
    if unit ~= "player" or not batch then return end
    -- How long it takes, from the game's own cast times.
    local from, till
    if UnitCastingInfo then
        local _, _, _, s, e = UnitCastingInfo("player")
        s, e = ns.api.Safe(s), ns.api.Safe(e)
        if type(s) == "number" and type(e) == "number" then from, till = s / 1000, e / 1000 end
    end
    local name, usual = said(id)
    CB.Begin(name, from, till, usual)
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
    if unit == "player" and batch then CB.Step((said(id)), true) end
end)
-- (Only interrupted: "failed" also fires for a key pressed mid-cast.)
ns:On("UNIT_SPELLCAST_INTERRUPTED", function(unit, _, id)
    if unit ~= "player" or not batch then return end
    local name = said(id)
    -- (A name the game hides, as in a fight: it's the batch's, there's nothing
    -- else you'd be casting while making things.)
    if name then CB.Step(name, false) else CB.Stop("an interruption the game didn't name") end
end)
-- A fight starts: making things is over.
ns:On("PLAYER_REGEN_DISABLED", function() CB.Stop("a fight started") end)
-- And whatever else ends it without a word: nothing cast for a while. Also
-- keeps the time left counting down.
ns.perf.SetOnUpdate(CreateFrame("Frame"), function()
    if not batch then return end
    local casting = ns.api.Casting and ns.api.Casting() or nil
    if casting then batch.lastAt = GetTime() end
    if CB.Stalled(batch, GetTime(), casting ~= nil) then CB.Stop("nothing made for " .. CB.IDLE .. " s") return end
    if bar and bar:IsShown() and CB.Running() then write() end
end, 0.25)
ns.style.OnChange(CB.Layout)

-------------------------------------------------------------------------------
-- Yours
-------------------------------------------------------------------------------
-- A made-up batch while Flow Edit Mode is on, to move it by.
function CB.Sample()
    if batch and not batch.stopped then return end
    local on = CB.Stands() and ns.ButtonsEditing()
    if on then
        bar = bar or build()
        bar.bar:SetMinMaxValues(0, 10)
        bar.bar:SetValue(3)
        local c = ns.castLine.AMBER
        bar.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
        ns.castFace.Secs(bar, ns.castBar.Has("secs") and "21s left" or "")
        ns.castFace.Say(bar, CB.NAME, "3/10")
        bar.icon:SetTexture("Interface\\Icons\\INV_Misc_Food_15")
        bar:Show()
    elseif bar and not batch then bar:Hide() end
    if bar and bar.handle then bar.handle:Refresh() end
end
function CB.SetOn(on)
    if on then cfg().on = nil else cfg().on = false end
    CB.Refresh()
    ns.editPanes.Again("castbar")
end
-- Back under the cast bar, at its first size.
function CB.Reset()
    local s = cfg()
    s.point, s.scale = nil, nil
    ns.ties.Home("craftbar")
    CB.Refresh()
end
-- Its tick, here and among Flow Cast Bar's choices.
function CB.TickRow()
    return { kind = "castbar", key = "craft", text = CB.NAME, stay = true, checked = CB.Ticked(), disabled = ns.castBar.Holds() or nil,
        tip = "The whole of a batch on a bar of its own, under your cast bar until you move it in Flow Edit Mode. Only while it isn't in Flow Cast Bar.",
        refresh = function(it) it.checked = CB.Ticked(); it.disabled = ns.castBar.Holds() or nil end,
        func = function() CB.SetOn(not CB.Ticked()) end }
end
function CB.MenuRows()
    return ns.menu.SafeRows({
        function() return { title = true, text = CB.NAME } end,
        CB.TickRow,
        function()
            if not ns.castBar.On() then return nil end
            return { kind = "castbar", text = "In Flow Cast Bar instead", tip = ns.castBar.BATCH_TIP, func = function() ns.castBar.Set("batch", nil) end }
        end,
        function()
            return { kind = "castbar", text = "Move in Flow Edit Mode", tip = "Drag it where you want it; Ctrl + wheel sizes it.", func = function() return ns.editPanes.Open("castbar") end }
        end,
        function() return { kind = "castbar", text = "Back under the cast bar", tip = "At its first size.", func = CB.Reset } end,
    }, "craft")
end
function CB.OpenMenu() return ns.menu:Open(CB.MenuRows(), { again = CB.MenuRows }) end
ns:Register("editFrame", "craftbar", { name = CB.NAME, frame = "FlowCraftBar", own = true, sample = function() CB.Sample() end })

-- (A self-test starts with no batch and without your choices for its bar; yours goes on after it.)
ns:Register("testAside", "craft bar", {
    take = function()
        ns.db.screen = ns.db.screen or {}
        local that = { ns.db.screen, ns.db.screen.craftBar, batch, CB.last }
        if bar then ns.castLine.Unfollow(bar.bar); bar:Hide() end
        ns.db.screen.craftBar, batch, CB.last = nil, nil, nil
        return that
    end,
    back = function(that)
        that[1].craftBar, batch, CB.last = that[2], that[3], that[4]
        if bar then ns.castLine.Unfollow(bar.bar); bar:Hide(); CB.Layout(); CB.Place() end
        if going(batch) then show() end
    end,
})
