-------------------------------------------------------------------------------
-- Flow - Nav/BetterRoute.lua
-- "A quicker way was found: take it?" while your route is held (0.35.636).
--
-- Since 0.35.631 a step you spent your hearthstone (or a flight) on stays
-- first until it's done. "If that's not the optimal path, then I don't want
-- to be on the non-optimal path for 30 minutes while Flow figures it out ...
-- on Google Maps it pops up and says there's a more optimal route. Do you
-- want to accept that? ... the user should be able to view both."
--
-- So while a trip is held, Flow also works out (every BR.EVERY seconds) the
-- order it would choose without the hold. When that starts with another step
-- and is at least BR.SAVE yards shorter, a bar under the Flow Tracker says so:
--   Show       the quicker order on the world map beside yours (the same
--              preview as pointing at a step in the Flow Router); its first
--              steps are in the bar's tooltip, next to yours;
--   Take it    the hold ends and the route is Flow's own again;
--   Keep mine  this offer goes; the held step is asked again only for a clearly
--              better one (0.35.939: BR.Better; it was "the same two steps", kept
--              in memory, so a reload or another candidate step asked again).
-- It's logged ("[nav] better route").
--
-- (0.35.945) "What if the auto accept the faster route had like a burn down timer
-- that would auto accept after 5 seconds, so the user can cancel, or it'll just
-- auto accept?" An offer now counts down BR.COUNT seconds on the bar ("Taking the
-- quicker way in 5...", a line that shrinks under it) and is then taken as Take it
-- would (BR.Take("countdown")). Keep mine cancels it, Take it takes at once. It
-- can't run out unseen or unanswerable: it doesn't run in a fight, while the mouse
-- is over the bar, while Show's preview is open or while the bar isn't on screen,
-- and starts again from BR.COUNT after each of those (BR.Tick, BR.CountWords).
-- A tick turns it off (BR.Auto, "Take a quicker way by itself after 5 seconds"):
-- then your route stays as it is until you choose, and an offer left BR.IGNORE
-- seconds goes as Keep mine. RouteWatch.lua is told who took it (RW.Took), so a
-- take by the countdown is told from your click.
-------------------------------------------------------------------------------

local _, ns = ...
local BR = {}
ns.betterRoute = BR

BR.EVERY = 15     -- seconds between looks while a trip is held
BR.SAVE = 300     -- yards shorter, at least, to be worth a word
BR.STAY = 150     -- an offer that's up stays while it still saves this much (so it doesn't blink at 300)
-- (0.35.939) "I keep getting this pop-up that a quicker way was found ... it keeps popping up." One held
-- step gets one offer. After you answered it (Keep mine, or left it BR.IGNORE seconds), another is made
-- only when it saves at least BR.BETTER_X times what that one did and BR.BETTER_YD yards more.
BR.BETTER_X, BR.BETTER_YD = 2, 1000
BR.IGNORE = 120   -- seconds an offer waits for a click before it counts as "Keep mine"
BR.COUNT = 5      -- (0.35.945) seconds an offer counts down before it's taken by itself (BR.Auto)
BR.STEP = 0.2     -- seconds between looks at the countdown while an offer is up
BR.offer = nil    -- { key, text, held, heldText, saves, alt (the plan), why, left, state (the countdown: BR.Tick) }
BR.LEFT, BR.PAD, BR.BUTTON_H = 8, 4, 18   -- the bar's words in from the left, the room around them, its buttons' height

-- Offers on at all? (Flow Settings, Finding your way: "Offer a quicker way while your route is held".)
function BR.On() return not (ns.db and ns.db.nav and ns.db.nav.quickerWay == false) end
function BR.SetOn(on)
    if on then ns.db.nav.quickerWay = nil return end
    ns.db.nav.quickerWay = false
    BR.Set(nil)
end

-- (0.35.945) Taken by itself after BR.COUNT seconds? (Flow Settings, Finding your way.) On unless turned off.
function BR.Auto() return not (ns.db and ns.db.nav and ns.db.nav.quickerAuto == false) end
function BR.SetAuto(on)
    if on then ns.db.nav.quickerAuto = nil else ns.db.nav.quickerAuto = false end
    if BR.offer then BR.offer.left, BR.offer.state = on and BR.COUNT or nil, nil end
    pcall(BR.Paint)
end

-- Pure: the countdown after `dt` more seconds. -> seconds left (nil: no countdown), the state
--   left: seconds left before (nil: a new offer); s: { auto, fight, showing, hover, unseen }
--   "off"      taking by itself is turned off: the offer waits for a click (BR.Age)
--   "fight"    you're in a fight: it starts again when the fight ends
--   "showing"  Show's preview is open     } it waits, and starts again from BR.COUNT:
--   "hover"    the mouse is over the bar  } you never come back to a second left
--   "unseen"   the bar isn't on screen (the interface hidden, a cinematic)
--   "run"      counting down
--   "take"     it ran out: taken, as Take it would
function BR.Tick(left, dt, s)
    s = s or {}
    if not s.auto then return nil, "off" end
    if s.fight then return BR.COUNT, "fight" end
    if s.showing then return BR.COUNT, "showing" end
    if s.hover then return BR.COUNT, "hover" end
    if s.unseen then return BR.COUNT, "unseen" end
    left = (tonumber(left) or BR.COUNT) - (tonumber(dt) or 0)
    if left <= 0 then return 0, "take" end
    return left, "run"
end

-- Pure: what the bar says about the countdown (its second line), or nil when there is none.
function BR.CountWords(state, left)
    if state == "fight" then return string.format("Taking the quicker way %d s after the fight.", BR.COUNT) end
    if state == "showing" then return "Waiting while it's shown on your map: Take it, or Keep mine." end
    if state == "hover" then return "Waiting while you point here: Take it, or Keep mine." end
    if state == "run" or state == "unseen" or state == "take" then
        return string.format("Taking the quicker way in %d...", math.max(0, math.ceil(tonumber(left) or BR.COUNT)))
    end
    return nil
end

-- Pure: all the bar's words: the offer, and the countdown under it.
function BR.Text(o, state, left)
    local c = BR.CountWords(state, left)
    return BR.Words(o) .. (c and ("\n" .. c) or "")
end

-- Pure: how much of the shrinking line is left (0 to 1), or nil for no line.
function BR.Burn(state, left)
    if state == "run" or state == "take" then return math.max(0, math.min(1, (tonumber(left) or 0) / BR.COUNT)) end
    if state == "fight" or state == "showing" or state == "hover" or state == "unseen" then return 1 end
    return nil
end

-- Pure: the yards a plan covers, up to its crossing: what comes after that is in both alike (WholeWay.lua).
function BR.Length(plan) return ns.wholeWay.HeadYards(plan) end

-- Pure: the saving a new offer needs after one that saved `best` was answered.
function BR.Better(best)
    best = tonumber(best) or 0
    return math.max(best * BR.BETTER_X, best + BR.BETTER_YD)
end

-- Pure: may this saving be offered, going by what this hold was offered before? -> why ("first",
-- "open": the one not answered yet, "better") or nil, why not
--   rec: the hold's own record (trip.offers): { n, best, answer = "kept"|"ignored"|nil, secs }
function BR.May(rec, saves)
    if type(rec) ~= "table" or not rec.n or rec.n < 1 then return "first" end
    if not rec.answer then return "open" end
    local need = BR.Better(rec.best)
    if saves >= need then return "better" end
    return nil, string.format("%d yd shorter, but you answered one of %d yd (%s): a new one needs %d yd", saves, rec.best or 0, tostring(rec.answer), need)
end

-- Pure: is the order without the hold worth offering? -> the offer or nil, why not
--   held: the plan Flow follows (the held step first); alt: the plan without the hold;
--   rec: what this hold was offered before (BR.May); up: an offer is on screen now (it stays down to BR.STAY).
function BR.Judge(held, alt, rec, save, up)
    if not (held and alt and held[1] and alt[1]) then return nil end
    local hk, ak = held[1].goal and held[1].goal.key, alt[1].goal and alt[1].goal.key
    if not hk or not ak or hk == ak then return nil end
    local hl, al = BR.Length(held), BR.Length(alt)
    if not (hl and al) then return nil end
    local saves = math.floor(hl - al + 0.5)
    if saves < (save or (up and BR.STAY) or BR.SAVE) then return nil end
    local why, no = "open"
    if not up then
        why, no = BR.May(rec, saves)
        if not why then return nil, no end
    end
    return { key = ak, text = alt[1].goal.text or ak, held = hk, heldText = held[1].goal.text or hk, saves = saves, alt = alt, why = why }
end

-- What this hold has been offered: kept on the hold itself (nav.trip is saved), so "Keep mine" lasts
-- exactly as long as the hold does, over a reload and a logout, and goes with it.
function BR.Rec(make)
    local trip = ns.nav and ns.nav.trip
    if type(trip) ~= "table" then return nil end
    if make and type(trip.offers) ~= "table" then trip.offers = { n = 0 } end
    return type(trip.offers) == "table" and trip.offers or nil
end

-- Pure: the bar's words.
function BR.Words(o)
    return string.format("A quicker way: %s first, about %d yd shorter in all.", tostring(o.text), o.saves)
end

-- (26.53.200: not while a quest that has begun leads: nothing is quicker than what's running out.)
local function held() return ns.nav and ns.nav.trip and ns.nav.trip.key and not ns.nav.selection and not ns.startedQuest.Leads() end

-- Works out the order without the hold, and offers it when it's worth it.
function BR.Look()
    local N = ns.nav
    if not (BR.On() and held() and N.plan and ns.planner) then BR.Set(nil) return nil end
    if not N:PlayerPos() then return nil end
    local function run(rests) return N.PlanWith(N:PlayerPos(), N:Goals(), N:Options({ noHold = true }, rests), rests) end
    local PJ = ns.planJob
    if PJ and PJ.On() then
        -- (26.53.55) Over a few frames, and not while your own route is being made: that one decides what this is set against.
        if PJ.Is("route") or PJ.Is("quicker way") then return BR.offer end
        local plan = N.plan
        PJ.Start({ key = "quicker way", run = run, done = function(ok, alt)
            if ok and N.plan == plan and BR.On() and held() then BR.Weigh(alt) end
        end })
        return BR.offer
    end
    local ok, alt = pcall(run)
    if not ok then return nil end
    return BR.Weigh(alt)
end
-- alt: the order without the hold, set against the one you follow. -> the offer, or nil
function BR.Weigh(alt)
    local N = ns.nav
    local o, no = BR.Judge(N.plan, alt, BR.Rec(), nil, BR.offer ~= nil)
    BR.last = (not o) and no or nil   -- (why nothing is offered, for the diagnostics)
    BR.Set(o)
    return o
end

-- Puts an offer up (or takes it down: nil). A new one is counted on the hold and said once in chat;
-- one already up, or back unanswered (after a reload, or a dip under BR.STAY), only repaints.
function BR.Set(o)
    local was = BR.offer
    BR.offer = o
    -- (The countdown goes on over a new look at the same offer; a new offer starts it.)
    if o and was then o.left, o.state = was.left, was.state
    elseif o then o.left, o.state = BR.Auto() and BR.COUNT or nil, nil end
    local rec = o and BR.Rec(true)
    if o and not was then
        local fresh = not rec or o.why ~= "open" or (rec.n or 0) < 1
        if rec and fresh then rec.n, rec.best, rec.answer, rec.secs = (rec.n or 0) + 1, o.saves, nil, 0 end
        ns:Log("nav", string.format("better route: %s first would be %d yd shorter than %s first (held: %s; offer %d of this hold: %s)",
            tostring(o.text), o.saves, tostring(o.heldText), tostring(ns.nav.trip and ns.nav.trip.why), rec and rec.n or 1,
            (not fresh) and "the one not answered yet, back" or o.why == "better" and "clearly better than the one you answered" or "the first"))
        if fresh then
            ns:Print(BR.Words(o) .. (BR.Auto() and string.format(" Flow takes it in %d seconds unless you click Keep mine, under the Flow Tracker.", BR.COUNT)
                or " Under the Flow Tracker: Show it, or Take it."))
        end
    end
    if rec then rec.best = math.max(rec.best or 0, o.saves) end
    if not o and BR.showing and ns.mapOverlay then BR.showing = nil; pcall(ns.mapOverlay.Preview, ns.mapOverlay, nil) end
    pcall(BR.Paint)
end

-- how: "click" (Take it) or "countdown" (it ran out: BR.Run). RouteWatch is told, so the change of
-- first step that follows is recorded as yours or as the countdown's (RW.Took).
function BR.Take(how)
    local o, N = BR.offer, ns.nav
    if not o then return false end
    how = how == "countdown" and "countdown" or "click"
    ns:Log("nav", string.format("better route: taken by %s (%s first over %s first, %d yd shorter)",
        how == "countdown" and "the countdown" or "your click", tostring(o.text), tostring(o.heldText), o.saves))
    BR.lastTake = { how = how, text = o.text, heldText = o.heldText, saves = o.saves, t = time() }
    if ns.db and ns.db.nav then
        -- (A new table each time: a test that puts the old one back undoes its own takes.)
        local was = ns.db.nav.quickerTakes or {}
        local n = { click = was.click, countdown = was.countdown }
        n[how] = (n[how] or 0) + 1
        ns.db.nav.quickerTakes = n
    end
    if ns.routeWatch and ns.routeWatch.Took then pcall(ns.routeWatch.Took, o.held, how, time()) end
    if how == "countdown" then
        ns:Print(string.format("took the quicker way: %s first, about %d yd shorter. (To be asked instead: right-click the arrow, How it's planned.)", tostring(o.text), o.saves))
    end
    N.trip, ns.db.nav.trip = nil, nil
    N.ByHand()
    BR.Set(nil)
    return true
end

-- "Keep mine" (or how = "ignored": left BR.IGNORE seconds): the offer goes, and this hold is asked
-- again only for a clearly better one (BR.Better).
function BR.Keep(how)
    local o = BR.offer
    if not o then return false end
    local rec = BR.Rec(true)
    if rec then
        rec.n = math.max(rec.n or 0, 1)
        rec.answer, rec.best = how or "kept", math.max(rec.best or 0, o.saves)
    end
    ns:Log("nav", string.format("better route: %s (%s first) over %s first, %d yd; asked again only for %d yd or more",
        how == "ignored" and "left unanswered, yours kept" or "kept yours", tostring(o.heldText), tostring(o.text), o.saves,
        BR.Better(rec and rec.best or o.saves)))
    BR.Set(nil)
    return true
end

-- An offer nobody answers goes by itself: `secs` more seconds it has been up. -> true when it went.
function BR.Age(secs)
    if not BR.offer then return false end
    local rec = BR.Rec(true)
    if not rec then return false end
    rec.secs = (rec.secs or 0) + (tonumber(secs) or 0)
    if rec.secs < BR.IGNORE then return false end
    return BR.Keep("ignored")
end

-- (0.35.945) What the countdown goes by now.
function BR.State()
    local f = BR.bar
    local seen = f and f:IsVisible()
    return { auto = BR.Auto(), fight = InCombatLockdown() and true or false, showing = BR.showing and true or false,
             hover = (seen and f.IsMouseOver and f:IsMouseOver()) and true or false, unseen = not seen }
end
-- `dt` more seconds of an offer on screen: counts down, and takes it at zero. -> the state
--   s: what it goes by (BR.State; a test passes its own)
function BR.Run(dt, s)
    local o = BR.offer
    if not o then return nil end
    local left, state = BR.Tick(o.left, dt, s or BR.State())
    o.left, o.state = left, state
    if state == "take" then BR.Take("countdown") return state end
    if BR.bar and BR.bar:IsShown() then BR.PaintCount(BR.bar) end
    return state
end

-- The quicker order on the world map, beside yours (or put away).
function BR.Show(on)
    local o = BR.offer
    if on == nil then on = not BR.showing end
    BR.showing = (on and o) and true or nil
    local rec = o and BR.Rec()
    if rec then rec.secs = 0 end   -- (you're looking at it: the wait for an answer starts again)
    if ns.mapOverlay then pcall(ns.mapOverlay.Preview, ns.mapOverlay, BR.showing and o.key or nil) end
    if BR.showing and not (WorldMapFrame and WorldMapFrame:IsShown()) then
        ns:Print("open your map (M): the quicker way is drawn beside your route.")
    end
    pcall(BR.Paint)
    return BR.showing
end

-------------------------------------------------------------------------------
-- The bar under the Flow Tracker
-------------------------------------------------------------------------------
local bar
local function button(parent, text, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(62, BR.BUTTON_H)
    b:SetText(text)
    b:SetScript("OnClick", fn)
    return b
end
function BR.Bar()
    if bar then return bar end
    local f = CreateFrame("Frame", "FlowBetterRoute", UIParent)
    f:SetSize(300, 44)
    f:SetFrameStrata("MEDIUM")
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.9)
    f.edge = f:CreateTexture(nil, "BORDER")
    f.edge:SetPoint("TOPLEFT"); f.edge:SetPoint("BOTTOMLEFT"); f.edge:SetWidth(3)
    local o = ns.theme and ns.theme.arrow or { 1, 0.6, 0.2 }
    f.edge:SetColorTexture(o[1], o[2], o[3], 1)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    -- (0.35.901: its width is set by BR.Fit, and the bar is as tall as the words wrap, so
    -- a second line never runs under the buttons.)
    f.text:SetPoint("TOPLEFT", BR.LEFT, -BR.PAD)
    f.text:SetJustifyH("LEFT"); f.text:SetWordWrap(true)
    f.show = button(f, "Show", function() BR.Show() end)
    f.show:SetPoint("BOTTOMLEFT", BR.LEFT, BR.PAD)
    f.take = button(f, "Take it", function() BR.Take() end)
    f.take:SetPoint("LEFT", f.show, "RIGHT", 4, 0)
    f.keep = button(f, "Keep mine", function() BR.Keep() end)
    f.keep:SetPoint("LEFT", f.take, "RIGHT", 4, 0)
    f.keep:SetWidth(72)
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
        local off = BR.offer
        if not off then return end
        ns.Tip(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("A quicker way")
        GameTooltip:AddLine(string.format("Your route keeps %s first (you used your %s for it). Without that, Flow would go:",
            tostring(off.heldText), tostring(ns.nav.trip and ns.nav.trip.why or "trip")), 1, 1, 1, true)
        for i = 1, math.min(5, #off.alt) do
            local s = off.alt[i]
            GameTooltip:AddLine(string.format("%d. %s", i, tostring(s.goal and (s.goal.text or s.goal.key))), 0.75, 0.9, 1)
        end
        GameTooltip:AddLine(string.format("About %d yd shorter in all. Show draws it on the world map beside yours.", off.saves), 0.8, 0.8, 0.8, true)
        if BR.Auto() then
            GameTooltip:AddLine(string.format("Flow takes it by itself %d seconds after you stop pointing here. Keep mine keeps your route.", BR.COUNT), 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Under the tracker its width follows the tracker's: the words wrap again, and the height with them.
    f:SetScript("OnSizeChanged", function(self, w)
        if w and math.abs(w - (self.fitW or 0)) > 0.5 then BR.Fit(self, w) end
    end)
    -- (0.35.945) The countdown, as a line along the bottom that shrinks.
    f.burn = f:CreateTexture(nil, "ARTWORK")
    f.burn:SetPoint("BOTTOMLEFT", 3, 0)
    f.burn:SetHeight(2)
    f.burn:SetColorTexture(o[1], o[2], o[3], 1)
    f.burn:Hide()
    f:Hide()
    bar = f
    BR.bar = f
    return f
end

-- Pure: the bar's height for words this tall: room above them, the buttons' row under them.
function BR.BarHeight(textH)
    return BR.PAD + math.max(tonumber(textH) or 0, 12) + BR.PAD + BR.BUTTON_H + BR.PAD
end
-- The words wrapped to the bar's width, and the bar made as tall as they are.
function BR.Fit(f, w)
    w = tonumber(w)
    if not w or w < 60 then w = tonumber(f:GetWidth()) or 300 end
    if w < 60 then w = 300 end
    f.fitW = w
    f.text:SetWidth(w - BR.LEFT - BR.PAD)
    f:SetHeight(BR.BarHeight(f.text:GetStringHeight()))
end
-- Where the bar goes while the Flow Tracker is hidden: under the arrow.
function BR.Away(f)
    f:ClearAllPoints()
    local a = ns.nav and ns.nav.arrowFrame
    if a then f:SetPoint("TOP", a, "BOTTOM", 0, -40) else f:SetPoint("CENTER", 0, -200) end
    f:SetWidth(300)
    BR.Fit(f, 300)
end
-- The words with the countdown, and its shrinking line. Cheap: it runs every BR.STEP while an offer is up.
function BR.PaintCount(f)
    local o = BR.offer
    if not o then return end
    local state = o.state
    if state == nil then state = BR.Auto() and "run" or "off" end
    local text = BR.Text(o, state, o.left)
    if f.said ~= text then
        local had = f.said and select(2, f.said:gsub("\n", "\n")) or -1
        f.said = text
        f.text:SetText(text)
        if had ~= select(2, text:gsub("\n", "\n")) then BR.Fit(f, f:GetWidth()) end
    end
    local part = BR.Burn(state, o.left)
    if part then
        f.burn:SetWidth(math.max(1, ((tonumber(f:GetWidth()) or 300) - 3) * part))
        f.burn:Show()
    else
        f.burn:Hide()
    end
end
function BR.Paint()
    if not BR.offer then if bar then bar:Hide() end return end
    local f = BR.Bar()
    f.said = nil
    BR.PaintCount(f)
    f.show:SetText(BR.showing and "Hide" or "Show")
    f:Show()
    -- Under the Flow Tracker, after the custom route bar (RouteTracker.lua stacks them), or by the arrow.
    if ns.routeTracker and ns.routeTracker.Hang then ns.routeTracker.Hang(f, 20, BR.Away) else BR.Away(f) end
    BR.Fit(f, f:GetWidth())
end

ns:OnLoad(function()
    local acc, cacc = 0, 0
    local d = CreateFrame("Frame")
    ns.perf.SetOnUpdate(d, function(_, dt)
        -- (0.35.945) The countdown of an offer that's up, every BR.STEP.
        if BR.offer then
            cacc = cacc + dt
            if cacc >= BR.STEP then
                local step = cacc
                cacc = 0
                if held() then pcall(BR.Run, step) end
            end
        end
        acc = acc + dt
        if acc < BR.EVERY then return end
        acc = 0
        if ns.Paused() then if BR.offer then BR.Set(nil) end return end   -- (in a dungeon: your route waits, and so do offers)
        if InCombatLockdown() then return end
        -- (With the countdown on, that answers it; "left alone" only counts with it off.)
        if BR.offer and held() and not BR.Auto() and BR.Age(BR.EVERY) then return end
        if held() and BR.On() then pcall(BR.Look) elseif BR.offer then BR.Set(nil) end
    end, function() return BR.offer and BR.STEP or 1 end)
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.route", label = "Offer a quicker way while your route is held",
        note = "(a bar under the Flow Tracker)",
        tip = "After you use your hearthstone or a flight for a step, that step stays first. If another order would be clearly shorter, a bar under the Flow Tracker says so once: Show, Take it or Keep mine. "
            .. "After Keep mine you're asked again for the same step only when the saving is at least twice as large and 1000 yd more. Off: never offered.",
        synonyms = { "quicker way", "better route", "pop-up", "popup", "Keep mine" },
        get = function() return BR.On() end,
        set = function(on) BR.SetOn(on) end }
    ns.settings:AddCheck{ group = "route", topic = "travel.route", label = "Take a quicker way by itself after 5 seconds",
        note = "(Keep mine on the bar cancels it)",
        tip = "The quicker-way bar counts down 5 seconds and then takes the quicker way, as Take it would. Keep mine keeps your route; Take it takes it at once. "
            .. "It doesn't count down in a fight, while your mouse is over the bar or while Show has it on your map, and starts again from 5 after each. "
            .. "Off: your route stays until you choose, and an offer left alone for two minutes goes away and counts as Keep mine. Not checked in game yet.",
        synonyms = { "quicker way", "better route", "countdown", "timer", "auto accept", "Take it" },
        get = function() return BR.Auto() end,
        set = function(on) BR.SetAuto(on) end }
end

function BR.Lines()
    local o = BR.offer
    local N = ns.nav
    local out = { string.format("Flow: a quicker way: %s; held: %s",
        (not BR.On()) and "offers are off (the Flow menu, How it's planned)"
            or o and string.format("%s first, %d yd shorter (than %s first)", tostring(o.text), o.saves, tostring(o.heldText)) or "none offered",
        (N and N.trip) and string.format("%s (%s)", tostring(N.trip.key), tostring(N.trip.why)) or "nothing") }
    -- (0.35.939: how often this hold asked, and why it isn't asking now.)
    local rec = BR.Rec()
    if rec then
        out[#out + 1] = string.format("  this hold: %d offer(s), the best %d yd, %s%s", rec.n or 0, rec.best or 0,
            rec.answer and string.format("answered: %s (a new one needs %d yd)", tostring(rec.answer), BR.Better(rec.best))
                or (BR.Auto() and "not answered yet") or string.format("not answered yet (up %d of %d s)", rec.secs or 0, BR.IGNORE),
            BR.last and ("; last look: " .. tostring(BR.last)) or "")
    end
    -- (0.35.945: the countdown, and who took the quicker ways so far.)
    out[#out + 1] = string.format("  taken by itself after %d s: %s%s", BR.COUNT, BR.Auto() and "on" or "off (the Flow menu, How it's planned): an offer waits for a click",
        (o and BR.Auto()) and string.format("; the countdown now: %s, %.1f s left", tostring(o.state or "not started"), tonumber(o.left) or BR.COUNT) or "")
    local n, lt = ns.db and ns.db.nav and ns.db.nav.quickerTakes or {}, BR.lastTake
    out[#out + 1] = string.format("  taken so far (any session): %d by the countdown, %d by a click%s", n.countdown or 0, n.click or 0,
        lt and string.format("; the last this session: taken by %s at %s, %s first over %s first, %d yd", lt.how == "countdown" and "the countdown" or "a click",
            date and date("%H:%M:%S", lt.t) or tostring(lt.t), tostring(lt.text), tostring(lt.heldText), lt.saves or 0) or "")
    return out
end
