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
--   Keep mine  this offer goes, and isn't made again for the same two steps.
-- Your route stays as it is until you choose. It's logged ("[nav] better route").
-------------------------------------------------------------------------------

local _, ns = ...
local BR = {}
ns.betterRoute = BR

BR.EVERY = 15     -- seconds between looks while a trip is held
BR.SAVE = 300     -- yards shorter, at least, to be worth a word
BR.offer = nil    -- { key, text, held, heldText, saves, alt (the plan) }
BR.declined = {}  -- ["alt>held"] = true
BR.LEFT, BR.PAD, BR.BUTTON_H = 8, 4, 18   -- the bar's words in from the left, the room around them, its buttons' height

-- Pure: the yards a plan covers (its last step's running total).
function BR.Length(plan)
    local last = plan and plan[#plan]
    return last and tonumber(last.cum) or nil
end

-- Pure: is the order without the hold worth offering? -> the offer or nil
--   held: the plan Flow follows (the held step first); alt: the plan without the hold.
function BR.Judge(held, alt, declined, save)
    if not (held and alt and held[1] and alt[1]) then return nil end
    local hk, ak = held[1].goal and held[1].goal.key, alt[1].goal and alt[1].goal.key
    if not hk or not ak or hk == ak then return nil end
    if declined and declined[ak .. ">" .. hk] then return nil end
    local hl, al = BR.Length(held), BR.Length(alt)
    if not (hl and al) then return nil end
    local saves = hl - al
    if saves < (save or BR.SAVE) then return nil end
    return { key = ak, text = alt[1].goal.text or ak, held = hk, heldText = held[1].goal.text or hk, saves = math.floor(saves + 0.5), alt = alt }
end

-- Pure: the bar's words.
function BR.Words(o)
    return string.format("A quicker way: %s first, about %d yd shorter in all.", tostring(o.text), o.saves)
end

local function held() return ns.nav and ns.nav.trip and ns.nav.trip.key and not ns.nav.selection end

-- Works out the order without the hold, and offers it when it's worth it.
function BR.Look()
    local N = ns.nav
    if not (held() and N.plan and ns.planner) then BR.Set(nil) return nil end
    local p = N:PlayerPos()
    if not p then return nil end
    local ok, alt = pcall(ns.planner.Plan, ns.planner, p, N:Goals(), N:Options({ noHold = true }))
    if not ok then return nil end
    local o = BR.Judge(N.plan, alt, BR.declined)
    BR.Set(o)
    return o
end

-- Puts an offer up (or takes it down: nil).
function BR.Set(o)
    local was = BR.offer
    BR.offer = o
    if o and not (was and was.key == o.key) then
        ns:Log("nav", string.format("better route: %s first would be %d yd shorter than %s first (held: %s)",
            tostring(o.text), o.saves, tostring(o.heldText), tostring(ns.nav.trip and ns.nav.trip.why)))
        ns:Print(BR.Words(o) .. " Under the Flow Tracker: Show it, or Take it.")
    end
    if not o and BR.showing and ns.mapOverlay then BR.showing = nil; pcall(ns.mapOverlay.Preview, ns.mapOverlay, nil) end
    pcall(BR.Paint)
end

function BR.Take()
    local o, N = BR.offer, ns.nav
    if not o then return false end
    ns:Log("nav", string.format("better route: taken (%s first, %d yd shorter)", tostring(o.text), o.saves))
    N.trip, ns.db.nav.trip = nil, nil
    N.planDirty = true
    BR.Set(nil)
    return true
end

function BR.Keep()
    local o = BR.offer
    if not o then return false end
    BR.declined[o.key .. ">" .. o.held] = true
    ns:Log("nav", string.format("better route: kept yours (%s first) over %s first", tostring(o.heldText), tostring(o.text)))
    BR.Set(nil)
    return true
end

-- The quicker order on the world map, beside yours (or put away).
function BR.Show(on)
    local o = BR.offer
    if on == nil then on = not BR.showing end
    BR.showing = (on and o) and true or nil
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
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Under the tracker its width follows the tracker's: the words wrap again, and the height with them.
    f:SetScript("OnSizeChanged", function(self, w)
        if w and math.abs(w - (self.fitW or 0)) > 0.5 then BR.Fit(self, w) end
    end)
    f:Hide()
    bar = f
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
function BR.Paint()
    if not BR.offer then if bar then bar:Hide() end return end
    local f = BR.Bar()
    f.text:SetText(BR.Words(BR.offer))
    f.show:SetText(BR.showing and "Hide" or "Show")
    f:Show()
    -- Under the Flow Tracker, after the custom route bar (RouteTracker.lua stacks them), or by the arrow.
    if ns.routeTracker and ns.routeTracker.Hang then ns.routeTracker.Hang(f, 20, BR.Away) else BR.Away(f) end
    BR.Fit(f, f:GetWidth())
end

ns:OnLoad(function()
    local acc = 0
    local d = CreateFrame("Frame")
    ns.perf.SetOnUpdate(d, function(_, dt)
        acc = acc + dt
        if acc < BR.EVERY then return end
        acc = 0
        if InCombatLockdown() then return end
        if held() then pcall(BR.Look) elseif BR.offer then BR.Set(nil) end
    end)
end)

function BR.Lines()
    local o = BR.offer
    local N = ns.nav
    return { string.format("Flow: a quicker way: %s; held: %s",
        o and string.format("%s first, %d yd shorter (than %s first)", tostring(o.text), o.saves, tostring(o.heldText)) or "none offered",
        (N and N.trip) and string.format("%s (%s)", tostring(N.trip.key), tostring(N.trip.why)) or "nothing") }
end
