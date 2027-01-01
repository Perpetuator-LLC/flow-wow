-- Advisor: "what should I change to get better?" Collects advice from every
-- registered advisor (train this spell, equip that item, raise a profession,
-- spend talent points, rotation habits from your best fights) and shows it
-- as a small "!" button with a count. Hover for the list; /flow advice prints it.
--
-- check(rest): a check that looks through much calls rest() between two things, when it's given: the list is worked out a few
-- ms a frame, and that's where it may stop (never inside a pcall: ns.perf.Try). (26.53.55)
-- Add an advisor:
--   ns:Register("advisor", "key", { check = function() return { advice, ... } end })
-- (26.52.76) advice.menu = function: a right-click on its row; advice.tips = { lines } for its tooltip.
-- (26.52.82) An advisor's rows(list, hidden) turns its advice into the rows shown (Nav/TrainTrip.lua: the spells to train
-- as one row); advice.sub = { advice, ... }: a click on the row opens those under it (each with short = its words there).
-- advice = { importance = 0-100, text = "...", improves = { "DPS", ... } }

local _, ns = ...
local Adv = {}
ns.advisor = Adv
-- Flow Improvements' icon, on its tab on the character window (Modules/GameButtons.lua): Flow's logo, as
-- on the ! button that opens it.
Adv.ICON = ns.theme.LOGO

local items = {}
local button

-- rest (26.53.55): the caller spreads this over frames: rest() may stop here for the next one. It's called between the
-- advisors, and each one gets it for its own long lists (check(rest)).
-- ready (26.53.66): stands still until everything in your bags and bank has its verdict (Adv.Start). Half the advisors go
-- through them, and the first after a bag change decided all of them in its one piece: 60 ms.
function Adv:Collect(rest, ready)
    local out = {}
    local call = rest and ns.perf.Try or pcall
    Adv.shared = {}   -- (what one advisor worked out and the next would again: Materials.lua)
    for key, a in ns:Each("advisor") do
        if ready then ready() end
        Adv.asking = key   -- (whose piece of the frame it is: Adv.Start)
        if rest then rest() end
        local ok, list = call(a.check, rest)
        if ok and a.rows then
            -- (The list as it was when its rows can't be made.)
            local okR, rows = pcall(a.rows, list, function(item) item.source = key; return self:IsHidden(item) end)
            if okR then list = rows elseif ns.db.rotation.debug then ns:Debug("advisor " .. key .. " rows: " .. tostring(rows)) end
        end
        if ok then
            for _, item in ipairs(list or {}) do
                item.source = key
                out[#out + 1] = item
            end
        elseif ns.db.rotation.debug then
            ns:Debug("advisor " .. key .. ": " .. tostring(list))
        end
    end
    Adv.shared = nil
    table.sort(out, function(a, b) return (a.importance or 0) > (b.importance or 0) end)
    return out
end

-------------------------------------------------------------------------------
-- How pressing each one is, as a colour (0.35.346). "Things I should be
-- doing that aren't urgent should be white. If they're getting close to
-- their threshold, they should start to turn yellow. And if you hit a cap on
-- a profession, it should turn red, so you know you're capped and should get
-- that trained as soon as possible so you're not missing points."
--   later  white   worth doing, nothing is lost by waiting
--   soon   yellow  close to a limit, or important
--   now    red     you're losing something until it's done (skill points
--                  past a cap, loot with full bags)
-- An advisor says which with advice.urgency; without one, importance decides
-- between white and yellow. Red is only ever said outright.
-------------------------------------------------------------------------------
Adv.URGENCY = {
    now   = { 1, 0.25, 0.25, tip = "Red: you're losing out until this is done." },
    soon  = { 1, 0.82, 0, tip = "Yellow: close to its limit, or important. Do it soon." },
    later = { 1, 1, 1 },
}
Adv.SOON_AT = 70    -- importance from which advice without an urgency is yellow
Adv.CAP_NEAR = 15   -- skill points under a profession's cap from which it's yellow

-- Pure: "now" | "soon" | "later".
function Adv.Urgency(item)
    local u = type(item) == "table" and item.urgency or nil
    if u == "now" or u == "soon" or u == "later" then return u end
    return (type(item) == "table" and (item.importance or 0) >= Adv.SOON_AT) and "soon" or "later"
end
-- Pure: its colour (r, g, b), and the tooltip's line about it (nil for white).
function Adv.Color(item)
    local c = Adv.URGENCY[Adv.Urgency(item)]
    return c[1], c[2], c[3], c.tip
end
-- Pure: a profession against its cap: at it, red; within `near` points, yellow.
function Adv.CapUrgency(rank, max, near)
    if not (rank and max) or max <= 0 then return "later" end
    if rank >= max then return "now" end
    if max - rank <= (near or Adv.CAP_NEAR) then return "soon" end
    return "later"
end

local function line(item)
    local tags = item.improves and #item.improves > 0
        and (" |cff888888(improves " .. table.concat(item.improves, ", ") .. ")|r") or ""
    return item.text .. tags
end

-------------------------------------------------------------------------------
-- Hiding advice: click a row in the list and it goes under "Hidden" at the
-- bottom (collapsed); click it there to bring it back. Kept per character.
-- The key ignores numbers and colours, so "Train 2 spells" stays hidden as
-- "Train 3 spells". An advice whose words change more than that (a zone's
-- name in it) says what it's hidden as: item.hideAs.
-------------------------------------------------------------------------------

function Adv.KeyOf(item)
    if item.hideAs then return tostring(item.source or "?") .. "|" .. item.hideAs end
    local text = tostring(item.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("%d+", "#")
    return tostring(item.source or "?") .. "|" .. text
end
function Adv:IsHidden(item) return ns.db.advisor.hidden[Adv.KeyOf(item)] ~= nil end
function Adv:Hide(item)
    ns.db.advisor.hidden[Adv.KeyOf(item)] = { text = item.text, at = time and time() or 0 }
    self:Refresh(true)
end
function Adv:Unhide(item)
    ns.db.advisor.hidden[Adv.KeyOf(item)] = nil
    self:Refresh(true)
end

-- The advice you haven't hidden, and the hidden advice that still applies.
function Adv.Split(list, isHidden)
    local shown, hidden = {}, {}
    for _, item in ipairs(list) do
        if isHidden(item) then hidden[#hidden + 1] = item else shown[#shown + 1] = item end
    end
    return shown, hidden
end
function Adv:Shown()
    local shown, hidden = Adv.Split(items, function(item) return self:IsHidden(item) end)
    return shown, hidden
end

-------------------------------------------------------------------------------
-- The button's tooltip. Each numbered way to improve stays on ONE line: the
-- tooltip used to be as wide as its last line ("Click to open the list...")
-- and every longer entry wrapped under its number. Now an entry may make the
-- tooltip up to twice that wide ("allow the width to go to 2 times its
-- current", 0.35.180); one longer still is cut with "..." (the list itself,
-- a click away, has it whole).
-------------------------------------------------------------------------------
Adv.TIP_FOOT = "Click to open the list. Ctrl-drag to move."
Adv.TIP_WIDER = 2
Adv.TIP_MAX = 10   -- entries listed

-- Pure: `text` as it is when it fits `max`, else cut to fit and ended with
-- "...". measure(text) -> its width. (A cut line loses its colours: cutting
-- through a colour code would break the rest of the tooltip.)
function Adv.FitLine(text, max, measure)
    if measure(text) <= max then return text end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if measure(plain) <= max then return plain end
    local lo, hi = 0, #plain
    while lo < hi do
        local mid = math.floor((lo + hi + 1) / 2)
        if measure(plain:sub(1, mid) .. "...") <= max then lo = mid else hi = mid - 1 end
    end
    return (plain:sub(1, lo):gsub("%s+$", "")) .. "..."
end

-- Pure: the tooltip's lines: { { text, r, g, b } }.
--   measure(text) -> its width in the tooltip's lettering (nil: don't fit anything)
function Adv.TipLines(shown, hidden, measure)
    local out = { { text = "Flow Improvements", r = 1, g = 0.82, b = 0 } }
    local max = measure and (measure(Adv.TIP_FOOT) * Adv.TIP_WIDER) or nil
    for i = 1, math.min(Adv.TIP_MAX, #shown) do
        local text = i .. ". " .. line(shown[i])
        if max then text = Adv.FitLine(text, max, measure) end
        local r, g, b = Adv.Color(shown[i])
        out[#out + 1] = { text = text, r = r, g = g, b = b }
    end
    if #hidden > 0 then out[#out + 1] = { text = string.format("(%d hidden)", #hidden), r = 0.6, g = 0.6, b = 0.6 } end
    out[#out + 1] = { text = Adv.TIP_FOOT, r = 0.6, g = 0.6, b = 0.6 }
    return out
end

-- How wide a line is in the tooltip's lettering (a hidden line of the same font).
local ruler
function Adv.TipMeasure()
    if not ruler then
        ruler = UIParent:CreateFontString(nil, "ARTWORK", "GameTooltipText")
        ruler:Hide()
    end
    return function(text)
        ruler:SetText(text)
        return (ruler.GetUnboundedStringWidth and ruler:GetUnboundedStringWidth()) or ruler:GetStringWidth() or 0
    end
end

-- (0.35.594) "we seem to be double printing the improvements at the start": at login the "Still to do
-- before you leave" list (Leaving.lua) and this one said the same three lines a second apart. Whatever
-- prints an improvement in chat notes it here; the prints Flow makes by itself (at login, at a level)
-- leave out what was said in the last Adv.SAID_FOR seconds. /flow advice always says everything.
Adv.SAID_FOR = 120
local saidAt = {}   -- [improvement text] = GetTime() it was said
function Adv.NoteSaid(texts, now)
    now = now or GetTime()
    for _, text in ipairs(texts or {}) do saidAt[text] = now end
end
-- Pure: the items not said since `since` (said: { [text] = time }).
function Adv.Unsaid(shown, said, since)
    local out = {}
    for _, it in ipairs(shown or {}) do
        local at = it.text and said[it.text]
        if not (at and at >= since) then out[#out + 1] = it end
    end
    return out
end
function Adv.SaidRecently(text, now) local at = saidAt[text]; return at ~= nil and at >= (now or GetTime()) - Adv.SAID_FOR end
function Adv._ForgetSaid() wipe(saidAt) end   -- (tests)

-- Flow Improvements on or off: the ! button, and its list in chat at login and at a level. On unless you
-- turned it off (its tick in Flow Settings, the ! button's menu, /flow advice off).
-- Pure: a save's advice section with what's missing filled in. On for a save that never chose; a
-- choice already made stays. (offByDefault: pull request 72's one-time switch-off, never released.)
function Adv.Defaults(a)
    a = type(a) == "table" and a or {}
    a.hidden = a.hidden or {}
    if a.enabled == nil then a.enabled = true end
    a.offByDefault = nil
    return a
end
function Adv.Enabled()
    return (ns.db and ns.db.advisor and ns.db.advisor.enabled) and true or false
end
-- The tick, the menu and /flow advice on, off all go through here.
function Adv.SetEnabled(on)
    ns.db.advisor = ns.db.advisor or {}
    ns.db.advisor.enabled = on and true or false
    -- (26.52.47) The list itself doesn't change with the tick (it's kept up either way): drawn again, not every
    -- advisor asked again, some 40 ms a click.
    if Adv.listed then Adv:Paint() else Adv:Refresh() end
end

-- A numbered line of the list in chat (Flow's own, so a test can listen in without touching print).
function Adv.Say(text) print(text) end

-- auto: a print Flow makes by itself (leaves out what was just said; says nothing when that's all).
function Adv:Print(limit, auto)
    local shown, hidden = self:Shown()
    if auto then
        -- advice off: nothing said by itself in chat either (only /flow advice asks for it)
        if not Adv.Enabled() then return end
        shown = Adv.Unsaid(shown, saidAt, GetTime() - Adv.SAID_FOR)
        if #shown == 0 then return end
    end
    local more = #hidden > 0 and string.format(" |cff888888(%d hidden)|r", #hidden) or ""
    if #shown == 0 then ns:Print("nothing to improve right now |cff888888(Flow v" .. (ns.Version and ns.Version() or "?") .. ")|r." .. more) return end
    ns:Print("ways to improve |cff888888(Flow v" .. (ns.Version and ns.Version() or "?") .. ")|r:" .. more)
    local texts = {}
    for i = 1, math.min(limit or #shown, #shown) do
        Adv.Say("  " .. i .. ". " .. line(shown[i]))
        texts[#texts + 1] = shown[i].text
    end
    Adv.NoteSaid(texts)
end

-- Pure: a spot on the minimap's rim, from its centre. width: the minimap's;
-- degrees: 0 = right, 90 = top, 315 = bottom right. nil with no minimap.
Adv.MINIMAP_ANGLE = 315
function Adv.MinimapSpot(width, degrees)
    width = tonumber(width)
    if not width or width <= 0 then return nil end
    local r = width / 2 + 6
    local a = math.rad(degrees or Adv.MINIMAP_ANGLE)
    return math.floor(r * math.cos(a) + 0.5), math.floor(r * math.sin(a) + 0.5)
end

local function buildButton()
    local b = CreateFrame("Button", "FlowAdviceButton", UIParent)
    -- A round, minimap-style button: an icon in a gold ring, with a small
    -- orange count bubble. Pulses gently when new important advice appears.
    b:SetSize(34, 34)
    b:SetFrameStrata("MEDIUM")   -- (under the game's own windows: the game menu, Settings; 0.35.163)
    -- Where you put it; never moved: on the minimap's rim, bottom right, like
    -- the game's own minimap buttons ("can we place the Flow spyglass on the
    -- mini-map border by default? If people set a position take what they
    -- picked", 0.35.229; it used to start in the middle of the screen).
    local p = ns.db.advisor.point
    if p then
        b:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        local mm = _G.Minimap
        local x, y = Adv.MinimapSpot(mm and mm.GetWidth and mm:GetWidth() or nil, Adv.MINIMAP_ANGLE)
        if mm and x then b:SetPoint("CENTER", mm, "CENTER", x, y)
        else b:SetPoint("CENTER", UIParent, "CENTER", 52, -160) end
    end
    -- (0.35.547: put back by Flow after login and when the screen changes, from where you
    -- left it: ScreenChange.lua. Never moved: it stays on the minimap's rim.)
    if ns.Placed then
        ns.Placed(b, function()
            local q = ns.db.advisor.point
            if q then b:ClearAllPoints(); b:SetPoint(q[1], UIParent, q[2], q[3], q[4]) end
        end)
    end

    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetSize(26, 26)
    b.back:SetPoint("CENTER")
    b.back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    b.back:SetVertexColor(0, 0, 0, 0.85)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(21, 21)
    b.icon:SetPoint("CENTER")
    ns.theme.RoundIcon(b.icon, ns.theme.LOGO)   -- (0.35.827: Flow's logo; it was a spyglass)

    -- The standard minimap-button ring (sits offset to the top left by design).
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetSize(56, 56)
    b.ring:SetPoint("TOPLEFT", -1, 1)
    b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetSize(30, 30)
    b.hl:SetPoint("CENTER")
    b.hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.hl:SetBlendMode("ADD")

    -- Count bubble (bottom right).
    b.badge = CreateFrame("Frame", nil, b)
    b.badge:SetSize(18, 18)
    b.badge:SetPoint("CENTER", b, "BOTTOMRIGHT", -3, 4)
    b.badge:SetFrameLevel(b:GetFrameLevel() + 3)
    b.badge.bg = b.badge:CreateTexture(nil, "BACKGROUND")
    b.badge.bg:SetAllPoints()
    b.badge.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local o = ns.theme and ns.theme.arrow or { 0.9, 0.62, 0 }
    b.badge.bg:SetVertexColor(o[1], o[2], o[3], 1)
    b.text = b.badge:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetTextColor(1, 1, 1)

    local pulse = b:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.45)
    a:SetDuration(0.6)
    pulse.anim = a
    b.pulse = pulse
    b:SetScript("OnMouseDown", function(self) self.pulse:Stop(); self:SetAlpha(1) end)
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self) if ns.MoveKeyDown() and ns.MovableNow(self) then self:StartMoving() end end)   -- (26.51.47: in a fight too; 0.35.608 kept it still)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local a, _, r, x, y = self:GetPoint()
        ns.db.advisor.point = { a, r, x, y }
        if ns.screenChange then ns.screenChange.AfterDrag(self) end   -- (0.35.547: the game keeps no copy of its own)
    end)
    -- (0.35.609) Right-click: Flow Improvements' own section, then the Flow menu. "I think even the flow
    -- improvements could have its own settings there too. Right click on that and you get into the flow menu."
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then Adv.OpenMenu() return end
        Adv:TogglePanel()
    end)
    b:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        local shown, hidden = Adv:Shown()
        for _, l in ipairs(Adv.TipLines(shown, hidden, Adv.TipMeasure())) do
            GameTooltip:AddLine(l.text, l.r, l.g, l.b, false)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    return b
end

-- (0.35.629) Pulses the advice button a few times: something new and worth a look
-- (an upgrade that landed in your bags, Gear/UpgradeNotice.lua).
function Adv.Pulse()
    if not (button and button:IsShown() and button.pulse) then return false end
    button.pulse:Play()
    C_Timer.After(4, function() button.pulse:Stop(); button:SetAlpha(1) end)
    return true
end

-- (26.53.32) In a dungeon or a raid it isn't gathered by itself (InsidePause.lua: once in 63 ms, for a trainer and a talent
-- to see to later): once when you're out. Opening the list, /flow advice and a level still answer in there.
-- asked: you want it now. done(): the list is in. -> true when it was gathered, or is being gathered
-- (26.53.55) A few ms a frame (Adv.Start): all 24 advisors in one frame were 112 ms, 261 at worst, a second after every thing
-- looted. The list you have stays till the new one is whole. In one go only where the next frame isn't to be had.
Adv.owed = false
function Adv:Refresh(asked, done)
    if InCombatLockdown and InCombatLockdown() then return end
    if ns.Paused() then
        if not asked then Adv.owed = true return false end
        ns.insidePause.Allow("Flow Improvements")
    end
    Adv.owed = false
    if ns.planJob.On() then return Adv.Start(asked, done) end
    local ok = self:Gather()
    if done then done() end
    return ok
end
Adv.MS, Adv.HAND_MS = 3, 6   -- a frame's share, in ms (HAND_MS: you're looking at the list)
Adv.slow = {}                -- { [advisor] = its longest piece of a frame, in ms } (the diagnostics)
Adv.READY = 8                -- seconds a list waits for the verdicts at most, in all
local job
function Adv.Start(asked, done)
    if job then
        -- (One is under way: this one's answer is that one's, and what changed meanwhile comes with the next.)
        if done then job.done[#job.done + 1] = done end
        if asked then job.asked, job.h.ms, job.h.hand = true, Adv.HAND_MS, true end
        return true
    end
    local mine = { done = { done }, asked = asked or false }
    local clock, at, who = debugprofilestop or function() return 0 end, 0, nil
    local function take()
        local ms = clock() - at
        if who and ms > (Adv.slow[who] or 0) then Adv.slow[who] = ms end
    end
    local list
    local function later(_, go, h)
        -- (A fight: the rest of it waits till it's over, unless you're looking at it.)
        local function look()
            if job ~= mine then return end
            if ns.InFight() and not mine.asked then (Adv.later or ns.turns.After)(1, look, h) return end
            at = clock()
            go()
        end
        (Adv.later or ns.turns.After)(0, look, h)
    end
    mine.h = ns.perf.Spread("Flow Improvements", function(breathe, _, wait)
        at = clock()
        local D, since = ns.disposition, GetTime()
        local function patience()
            while not D.Warmed(true) and GetTime() - since < Adv.READY do
                if mine.asked then D.Hurry() end
                take()
                who = nil
                if not wait() then break end
                at = clock()
            end
        end
        -- (26.53.68) Waited long enough: what isn't decided yet is, a thing at a time (D.Settle). The first advisor to ask
        -- had all of it decided in one piece: "keptForUnlearned" 51 ms, "materials" 46.
        -- (26.53.74) At every rest, not only before an advisor: a bag change while one rested on its way, and its next line
        -- had them all decided: "tidy" 77 ms.
        local stand = D.Resting(breathe, true, patience)
        list = Adv:Collect(function()
            take()
            who = nil
            stand()
            who, at = Adv.asking, clock()
        end, function()
            take()
            who = nil
            stand()
            at = clock()
        end)
        take()
    end, function(ok, err)
        job, Adv.shared = nil, nil
        if not ok then ns:Log("advisor", "the list: " .. tostring(err)) return end
        items = list
        Adv.listed, Adv.gatheredAt = true, GetTime()
        Adv:Paint()
        for _, fn in ipairs(mine.done) do
            local okD, errD = pcall(fn)
            if not okD then ns:Log("advisor", tostring(errD)) end
        end
    end, later)
    mine.h.ms, mine.h.hand = asked and Adv.HAND_MS or Adv.MS, asked and true or nil
    job = mine
    return true
end
function Adv.Working() return job ~= nil end
function Adv._Items() return items end   -- (tests)
Adv.later = nil   -- (self-tests: the next frame is theirs to give)
ns:Register("testAside", "advice being worked out", {
    take = function() local was = { job, items, Adv.listed, Adv.gatheredAt }; job = nil; return was end,
    back = function(was) job, items, Adv.listed, Adv.gatheredAt, Adv.later = was[1], was[2], was[3], was[4], nil end,
})
function Adv:Gather()
    items = self:Collect()
    Adv.listed, Adv.gatheredAt = true, GetTime()
    self:Paint()
    return true
end
Adv.Gather = ns.perf.Wrap("Flow Improvements", Adv.Gather)
-- The button, its count and the panel from the list as last gathered.
function Adv:Paint()
    if not button or (InCombatLockdown and InCombatLockdown()) then return end
    local shown = self:Shown()
    if Adv.Enabled() and #shown > 0 then
        button.text:SetText(#shown > 99 and "99+" or tostring(#shown))
        -- Pulse a few times when something important (an upgrade, training,
        -- a capped profession) shows up that wasn't there before.
        local top = shown[1] and shown[1].importance or 0
        if top >= 60 and top > (self.lastTop or 0) then
            button.pulse:Play()
            C_Timer.After(4, function() button.pulse:Stop(); button:SetAlpha(1) end)
        end
        self.lastTop = top
        -- (New to Flow: it comes in after your first level or 10 minutes, Reveal.lua.)
        button:SetShown(not (ns.reveal and not ns.reveal:Shown("advice")))
    else
        button:Hide()
    end
    self:FillPanel()
end

-- Many events fire in bursts; refresh once things settle.
-- (26.53.55) Every thing looted had the whole list made again, a second later, with nobody looking. Now: a second later
-- while the list is open, and after what you'd look for in it (Adv.SOON); else at most every Adv.EVERY seconds, for the count on
-- the ! button, and every Adv.UNSEEN when that's off.
Adv.EVERY, Adv.UNSEEN = 30, 120
Adv.SOON = { PLAYER_LEVEL_UP = true, TRAINER_CLOSED = true, PLAYER_EQUIPMENT_CHANGED = true, CHARACTER_POINTS_CHANGED = true,
             PLAYER_ENTERING_WORLD = true }
-- Pure: seconds from now until the list is made again. open: it's on screen; soon: one of Adv.SOON; enabled: the ! button is on;
-- since: seconds since it was last made (nil: not yet)
function Adv.Wait(open, soon, enabled, since)
    if open or soon or not since then return 1 end
    return math.max(1, (enabled and Adv.EVERY or Adv.UNSEEN) - since)
end
local dueAt   -- (GetTime() when the next one is; a sooner one takes its place)
local function schedule(ev)
    local now = GetTime()
    local at = now + Adv.Wait(Adv.IsOpen(), ev == nil or Adv.SOON[ev] == true, Adv.Enabled(), Adv.gatheredAt and now - Adv.gatheredAt)
    if dueAt and dueAt <= at then return end
    dueAt = at
    ns.perf.Later(at - now, function()
        if dueAt ~= at then return end
        dueAt = nil
        pcall(Adv.Refresh, Adv)
    end)
end
ns:Register("insidePause", "advice", { went = function() if Adv.owed then schedule() end end })
Adv.Schedule = function() schedule("a part's answer") end   -- (26.52.82: a part whose answer comes later, TrainTrip.lua)

ns:OnLoad(function(saved)
    saved.advisor = Adv.Defaults(saved.advisor)   -- (on unless you turned it off)
    button = buildButton()
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", window = "improvements",
        label = "Flow Improvements: the ! button and its list in chat",
        note = "(at login and at a level)",
        tip = "The round ! button with a count lists what would make you better now (a spell to train, an upgrade in your bags, "
            .. "talent points to spend), and Flow says the top ones in chat at login and when you level. Off: no button, and nothing "
            .. "said by itself; /flow advice still prints the list when you ask. Also /flow advice on, /flow advice off.",
        synonyms = { "advice", "improvements", "tips", "spyglass", "minimap button", "login" },
        get = function() return Adv.Enabled() end,
        set = function(on) Adv.SetEnabled(on) end,
    })
end
ns:PerCharacter("advisor.hidden")   -- what you hid is about your character

for _, ev in ipairs({ "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
                      "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "TRAINER_CLOSED",
                      "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED",
                      "CHARACTER_POINTS_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    ns:On(ev, function() schedule(ev) end)
end

ns:On("PLAYER_LOGIN", function()
    ns.perf.After(6, function()
        pcall(Adv.Refresh, Adv, nil, function() if #items > 0 then Adv:Print(3, true) end end)
    end)
end)

ns:On("PLAYER_LEVEL_UP", function()
    C_Timer.After(2, function()
        local ok, going = pcall(Adv.Refresh, Adv, true, function() Adv:Print(5, true) end)
        if not (ok and going) then Adv:Print(5, true) end   -- (in a fight: the list as it was)
    end)
end)

ns.commands.advice = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        Adv.SetEnabled(arg == "on")   -- (the same switch as its tick in Flow Settings)
        ns:Print("Flow Improvements " .. arg .. (arg == "off" and ": no ! button, nothing said by itself (/flow advice still prints the list)" or ""))
    else
        if not Adv:Refresh(true, function() Adv:Print() end) then Adv:Print() end
    end
end

-------------------------------------------------------------------------------
-- Advice panel (click the ! button). Each row has two icons on its right:
--   * the link icon (and a click on the row) opens what it's about: the step
--     (its card: where it is, go here next, point the arrow here), the spell
--     (place it or bind a key), the item, the profession picker, the talent
--     plan. A step is found on the route, among the locked ones (a trainer
--     you can't pay yet) and among those you hid, so training always leads to
--     your trainer and a class quest to its giver.
--   * the hide icon puts the row under "Hidden" at the bottom (collapsed);
--     click "Hidden (N)" to open that list; a row there (or its plus) comes back
-------------------------------------------------------------------------------

local panel
local ROWS = 16
function Adv.IsOpen() return panel ~= nil and panel:IsShown() end

-- Pure: the step with this key, wherever it is: on the route, locked (no
-- money for the trainer yet, no known place), or hidden by you. A locked or
-- hidden step still has a card to open, and still says where to go.
--   ...: the lists to look in, in order (route steps, locked steps, hidden
--        steps); one that isn't there is skipped
function Adv.FindGoal(key, ...)
    if not key then return nil end
    for i = 1, select("#", ...) do
        for _, g in ipairs((select(i, ...)) or {}) do
            if g.key == key then return g end
        end
    end
    return nil
end
local function goalFor(key)
    local N = ns.nav
    if not (key and N) then return nil end
    -- (On a custom route the other steps are off the route, but still there to link to: Focus.lua.)
    return Adv.FindGoal(key, N:Goals(), N.blockedGoals, N.hiddenGoals)
        or Adv.FindGoal(key, ns.focus and ns.focus.all or nil)
end

-- What a row's link opens: kind ("open", "goal", "spell", "item") and a label,
-- or nil when there's nothing to open. goalOf(key) -> the route step or nil.
-- (26.53.71) advice.act = function, advice.actLabel: a click does it at once ("do"): "Put Rank 7 there".
function Adv.LinkOf(item, goalOf)
    if item.act then return "do", item.actLabel or "Do it" end
    if item.onClick or item.open then return "open", item.openLabel or "it" end
    local g = item.goalKey and goalOf(item.goalKey)
    if g then return "goal", "the step on your route: " .. tostring(g.text or g.title or item.goalKey) end
    if item.spell then return "spell", item.spell .. " (put it on a bar or bind a key)" end
    local link = tostring(item.text or ""):match("(|c%x+|Hitem:.-|h.-|h|r)")
    if link then return "item", link end
end

-- (26.52.68) Pure: the item a row names in its words, as a link (nil: none, or a heading).
function Adv.RowItem(row)
    if not (row and row.kind ~= "header" and row.item) then return nil end
    return tostring(row.item.text or ""):match("|Hitem:.-|h")
end
-- Pure: the link button's tooltip: what the click does first, as a heading,
-- then the explanation on lines of its own (0.35.371: "it should just say at
-- the very top, Add to custom route ... so people understand that these
-- buttons add to the custom route").
--   kind, label: Adv.LinkOf's; step: the step's words (a "goal" link);
--   state: "add" (it can be walked to: its line joins your custom route),
--          "on" (it's on your custom route already), "open" (it can't be added)
--   ctrl (26.51.18): Ctrl is held: the heading is "Set as my custom route (clears it first)" (Nav.lua
--          N.CustomAddLabel, the words of every such entry; it follows Ctrl while you point at it)
--   -> { heading, line, ... }
function Adv.LinkTip(kind, label, step, state, ctrl)
    if kind == "do" then return { tostring(label) } end
    if kind ~= "goal" then return { "Open " .. tostring(label or "it") } end
    local N = ns.nav
    if state == "add" or (state == "on" and ctrl) then
        return { N.CustomAddLabel(ctrl), tostring(step or "this step"),
                 N.CustomAddTip("The step opens too."),
                 "The bar under the Flow Tracker clears a custom route." }
    elseif state == "on" then
        return { "On your custom route", tostring(step or "this step"), "Click: open the step. Ctrl+click: " .. N.CUSTOM_SET .. "." }
    end
    return { "Open the step", tostring(step or "this step"),
             "It can't be walked to from where you are, so it isn't added to a custom route." }
end
-- Which of those a step is now.
function Adv.LinkState(g)
    local F = ns.focus
    if not (g and F) then return "open" end
    if F.Active() and F.LineOf(g.key) then return "on" end
    return F.Routable(g) and "add" or "open"
end

function Adv.Open(item, anchor, ctrl)
    if ctrl == nil then ctrl = ns.nav and ns.nav.CtrlHeld and ns.nav.CtrlHeld() or false end
    local kind = Adv.LinkOf(item, goalFor)
    if kind == "open" or kind == "do" then
        local fn = item.act or item.onClick or item.open
        local ok, err = pcall(fn)
        if not ok then ns:Print("couldn't open it: " .. tostring(err)) end
    elseif kind == "goal" then
        local g = goalFor(item.goalKey)
        -- It goes on your custom route (26.52.101: at the top, your route after it; Nav.lua N.CustomAdd) (0.35.358: "if the user clicks that
        -- button, it should make that the route; on another one, that also
        -- gets added"), and its card opens as before.
        -- Only a step the route can take you to: one with no place (a book
        -- sold across the sea) would be a custom route of nothing.
        -- (26.51.18) Ctrl held: your custom route is cleared first (Nav.lua N.CustomAdd, as every such entry).
        if g and ns.focus and ns.focus.AddKey and ns.focus.Routable(g) then
            local okA, title = pcall(ns.nav.CustomAdd, ctrl, function() return ns.focus.AddKey(g.key, g.text or g.title) end, g.text or g.title)
            if okA and title then ns:Print(ns.nav.AddedWords(title) .. " The bar under the Flow Tracker clears it.") end
        end
        if g and g.points and #g.points > 0 then
            ns.nav:OpenStop(g, anchor)   -- its card: where it is, go here next, point the arrow here
        elseif g then
            ns:Print((g.text or g.title or "that step") .. ": " .. (g.blockedBy or "Flow doesn't know where it is yet"))
        end
    elseif kind == "spell" then
        if ns.newSpell and ns.newSpell.Offer then ns.newSpell:Offer(item.spell) end
    elseif kind == "item" then
        local link = tostring(item.text):match("(|c%x+|Hitem:.-|h.-|h|r)")
        if link then Adv.ShowItemLink(link:match("|H(.-)|h")) end
    end
end

-- The item's tooltip, as a click on its link in chat opens it. (0.35.930) A tooltip with no lines
-- doesn't show, and an item the game hasn't loaded this session has none yet: Flow asks the game for
-- it and tries again as it comes (Adv.itemWait, at most 3 tries, half a second apart).
function Adv.ShowItemLink(hyper, tries)
    if not (ItemRefTooltip and hyper) then return end
    ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE")
    ItemRefTooltip:SetHyperlink(hyper)
    ItemRefTooltip:Show()
    if ItemRefTooltip:IsShown() then Adv.itemWait = nil return end
    tries = (tries or 0) + 1
    if tries > 3 or not (C_Timer and C_Timer.After) then Adv.itemWait = nil return end
    local id = tonumber(tostring(hyper):match("^item:(%d+)"))
    if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    Adv.itemWait = hyper
    ns.perf.Later(0.5, function()
        if Adv.itemWait == hyper then Adv.ShowItemLink(hyper, tries) end
    end)
end

-- An advice's words on its row: an upgrade (advice.arrow: the spec it's for) has the one arrow before them (Gear/SpecBadge.lua).
function Adv.ItemText(item) return ns.UpgradeMark(item.arrow) .. tostring(item.text) end

-- The rows on screen: your advice, then "Hidden (N)" and (opened) the hidden ones.
--   -> { { kind = "item" | "sub" | "header" | "hidden", item } }, at most `max`
-- opened (26.52.82): { [Adv.KeyOf(item)] = true }, the rows whose own list (item.sub) is open
function Adv.Rows(shown, hidden, open, max, opened)
    local rows = {}
    local room = #hidden > 0 and max - 1 or max
    for _, item in ipairs(shown) do
        if #rows >= room then break end
        local isOpen = item.sub and opened and opened[Adv.KeyOf(item)] or nil
        rows[#rows + 1] = { kind = "item", item = item, open = isOpen }
        for _, s in ipairs(isOpen and item.sub or {}) do
            if #rows >= room then break end
            rows[#rows + 1] = { kind = "sub", item = s }
        end
    end
    if #hidden > 0 then
        rows[#rows + 1] = { kind = "header", count = #hidden, open = open }
        if open then
            for _, item in ipairs(hidden) do
                if #rows >= max then break end
                rows[#rows + 1] = { kind = "hidden", item = item }
            end
        end
    end
    return rows
end

-- The link button's picture: a chain link where the game has one, else a spyglass.
local LINK_ICON, LINK_FALLBACK = "Interface\\Buttons\\UI-LinkProfession-Up", "Interface\\Icons\\INV_Misc_Spyglass_02"
local function linkButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    b:SetPoint("RIGHT", -2, 0)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    local ok = b.tex:SetTexture(LINK_ICON)
    if ok == false or (b.tex.GetTextureFileID and not b.tex:GetTextureFileID()) then
        b.tex:SetTexture(LINK_FALLBACK); b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.25)
    return b
end

-- The hide button: a crossed circle; under Hidden it's a plus (bring it back).
local HIDE_ICON, SHOW_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", "Interface\\Buttons\\UI-PlusButton-Up"
local function hideButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    b:SetPoint("RIGHT", -2, 0)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexture(HIDE_ICON)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.25)
    return b
end

local function buildPanel()
    local f = CreateFrame("Frame", "FlowAdvicePanel", UIParent)
    f:SetSize(440, 46 + ROWS * 20)
    f:SetFrameStrata("DIALOG")
    local p = ns.db.advisor.panelPoint
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER", 0, 80) end
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.92)
    local top = f:CreateTexture(nil, "BORDER")
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(2)
    top:SetColorTexture(1, 0.65, 0, 0.9)
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.advisor end, "panelPoint"), true)
    f:EnableMouse(true)
    tinsert(UISpecialFrames, "FlowAdvicePanel")
    ns.windows.Register(f)   -- (it has no title bar to do it: stacks with the other Flow windows)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetText("Flow Improvements")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetSize(416, 18)
        r:SetPoint("TOPLEFT", 12, -30 - (i - 1) * 20)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.08)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 2, 0)
        r.text:SetPoint("RIGHT", -40, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.link = linkButton(r)
        r.link:ClearAllPoints()
        r.link:SetPoint("RIGHT", -20, 0)
        r.link:SetScript("OnClick", function(self) Adv.Open(r.row.item, self) end)
        -- Hide it (or, under Hidden, bring it back): an icon of its own, so a
        -- click on the row can open what it's about.
        r.hide = hideButton(r)
        r.hide:SetScript("OnClick", function()
            local row = r.row
            if not (row and row.item) then return end
            GameTooltip:Hide()
            if row.kind == "hidden" then Adv:Unhide(row.item) else Adv:Hide(row.item) end
        end)
        r.hide:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(r.row and r.row.kind == "hidden" and "Bring it back." or "Hide it (it goes under Hidden at the bottom).", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.hide:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- (26.53.144) One that opens the game's Click Casting: the press has to be the game's (ClickOpen.lua).
        local function arm(self)
            local item = r.row and r.row.kind == "item" and r.row.item
            if item and item.arm and not item.sub then item.arm(self, function() return r.row ~= nil and r.row.item == item end) end
        end
        r.link:SetScript("OnEnter", function(self)
            local kind, label = Adv.LinkOf(r.row.item, goalFor)
            ns.Tip(self, "ANCHOR_RIGHT")
            local g = kind == "goal" and goalFor(r.row.item.goalKey) or nil
            for n, line in ipairs(Adv.LinkTip(kind, label, g and (g.text or g.title), Adv.LinkState(g), ns.nav.CtrlHeld())) do
                if n == 1 then GameTooltip:AddLine(line, 1, 0.82, 0)
                elseif n == 2 and kind == "goal" then GameTooltip:AddLine(line, 1, 1, 1, true)
                else GameTooltip:AddLine(line, 0.75, 0.75, 0.75, true) end
            end
            if r.row.item.goalKey and ns.mapOverlay then ns.mapOverlay:Preview(r.row.item.goalKey) end
            GameTooltip:Show()
            arm(self)
        end)
        r.link:SetScript("OnLeave", function()
            GameTooltip:Hide()
            if ns.mapOverlay then ns.mapOverlay:Preview(nil) end
        end)
        r:SetScript("OnEnter", function(self)
            local row = self.row
            ns.Tip(self, "ANCHOR_RIGHT")
            if row.kind == "header" then
                GameTooltip:AddLine(row.open and "Click to fold the hidden ones away." or "Click to see what you hid.", 1, 1, 1, true)
            else
                GameTooltip:AddLine(row.item.text, 1, 1, 1, true)
                local ur, ug, ub, utip = Adv.Color(row.item)
                if utip and row.kind == "item" then GameTooltip:AddLine(utip, ur, ug, ub, true) end
                for _, l in ipairs(row.item.tips or {}) do GameTooltip:AddLine(l, 0.4, 0.8, 1, true) end
                if row.item.improves then GameTooltip:AddLine("Improves: " .. table.concat(row.item.improves, ", "), 0.7, 0.7, 0.7) end
                local _, opens = Adv.LinkOf(row.item, goalFor)
                if row.kind == "hidden" then
                    GameTooltip:AddLine("Click to bring it back.", 1, 0.65, 0)
                elseif row.item.sub then
                    GameTooltip:AddLine(row.open and "Click to fold the list away." or "Click for the list.", 1, 0.65, 0)
                elseif opens and row.kind ~= "sub" then
                    local kindR = Adv.LinkOf(row.item, goalFor)
                    local gR = kindR == "goal" and goalFor(row.item.goalKey) or nil
                    GameTooltip:AddLine((kindR == "goal" and Adv.LinkState(gR) == "add") and "Click: add to my custom route (and open the step). Ctrl+click: set as my custom route (clears it first)."
                        or (kindR == "do" and ("Click: " .. tostring(opens) .. "."))
                        or ("Click to open " .. tostring(opens) .. "."), 1, 0.65, 0, true)
                end
                local hint = ns.priceChart.ClickHint(self)
                if hint then GameTooltip:AddLine(hint, 1, 0.65, 0, true) end
            end
            GameTooltip:Show()
            arm(self)
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self, mouse)
            local row = self.row
            if mouse == "RightButton" then   -- (26.52.76: its choices, for advice that has some)
                if row and row.item and row.item.menu then GameTooltip:Hide(); pcall(row.item.menu) end
                return
            end
            if row.kind == "header" then
                f.hiddenOpen = not f.hiddenOpen
                Adv:FillPanel()
            elseif row.kind == "hidden" then
                Adv:Unhide(row.item)
            elseif row.item.sub then
                f.opened = f.opened or {}
                local key = Adv.KeyOf(row.item)
                f.opened[key] = not f.opened[key] or nil
                GameTooltip:Hide()
                Adv:FillPanel()
            elseif row.kind ~= "sub" and Adv.LinkOf(row.item, goalFor) then
                Adv.Open(row.item, self)   -- (hiding is the row's own icon now)
            end
        end)
        ns.priceChart.AltClick(r, function(self) return Adv.RowItem(self.row) end)   -- (26.52.68)
        f.rows[i] = r
    end
    -- (26.51.18) The link's tooltip follows Ctrl while you point at it: "Add to my custom route" or "Set as
    -- my custom route (clears it first)".
    if ns.nav and ns.nav.OnCtrl then
        ns.nav.OnCtrl(function()
            if not f:IsShown() then return end
            for _, r in ipairs(f.rows) do
                if r.link and r.link:IsVisible() and GameTooltip:GetOwner() == r.link and r.row then
                    r.link:GetScript("OnEnter")(r.link)
                end
            end
        end)
    end
    f:Hide()
    return f
end

function Adv:FillPanel()
    if not (panel and panel:IsShown()) then return end
    local shown, hidden = self:Shown()
    local rows = Adv.Rows(shown, hidden, panel.hiddenOpen, ROWS, panel.opened)
    local pickup = 0
    for i = 1, ROWS do
        local r, row = panel.rows[i], rows[i]
        if row then
            r.row = row
            local label
            if row.kind == "header" then
                label = string.format("|cffffd200%s Hidden (%d)|r", row.open and "-" or "+", row.count)
            else
                label = row.kind == "item" and Adv.ItemText(row.item) or row.item.text
                if row.item.goalKey and row.item.goalKey:find("^pickup:") then
                    pickup = pickup + 1
                    local c = ns.theme and ns.theme.changed
                    label = string.format("|cff%s!%d|r %s", c and c.hex or "0072B2", pickup, label)
                end
                if row.item.sub and row.kind == "item" then label = (row.open and "- " or "+ ") .. label end
                if row.kind == "sub" then label = "      |cffbbbbbb" .. tostring(row.item.short or label) .. "|r" end
                if row.kind == "hidden" then label = "|cff888888" .. label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r" end
            end
            -- Its colour says how pressing it is (white, yellow, red). Set on the
            -- line itself, so a coloured word inside it goes back to that colour.
            if row.kind == "item" then local cr, cg, cb = Adv.Color(row.item); r.text:SetTextColor(cr, cg, cb)
            else r.text:SetTextColor(1, 1, 1) end
            r.urgency = row.kind == "item" and Adv.Urgency(row.item) or nil
            r.text:SetText(label)
            r.link:SetShown(row.kind ~= "header" and row.kind ~= "sub" and Adv.LinkOf(row.item, goalFor) ~= nil)
            r.hide:SetShown(row.kind ~= "header")
            r.hide.tex:SetTexture(row.kind == "hidden" and SHOW_ICON or HIDE_ICON)
            r:Show()
        else
            r:Hide()
        end
    end
    panel:SetHeight(46 + math.max(1, #rows) * 20)
    if #rows == 0 then
        panel.rows[1].row = { kind = "header", count = 0 }
        panel.rows[1].text:SetText(Adv.listed and "|cff888888Nothing to improve right now.|r" or "|cff888888Looking...|r")
        panel.rows[1].link:Hide()
        panel.rows[1].hide:Hide()
        panel.rows[1]:Show()
    end
    -- As wide as its longest row needs, up to twice its usual width: every
    -- row stays one line, and fewer of them end in "...".
    local need = 0
    for i = 1, ROWS do
        local r = panel.rows[i]
        if r:IsShown() and r.text.GetUnboundedStringWidth then
            need = math.max(need, r.text:GetUnboundedStringWidth() or 0)
        end
    end
    local width = Adv.PanelWidth(need)
    panel:SetWidth(width)
    for i = 1, ROWS do panel.rows[i]:SetWidth(width - Adv.PANEL_PAD) end
end

-- Pure: the list's width for its longest row's text.
Adv.PANEL_W, Adv.PANEL_PAD, Adv.PANEL_ROOM = 440, 24, 66   -- usual width; the rows' side margins; margins + the two icons
function Adv.PanelWidth(textWidth)
    return math.min(Adv.PANEL_W * 2, math.max(Adv.PANEL_W, math.ceil((textWidth or 0) + Adv.PANEL_ROOM)))
end

function Adv:TogglePanel()
    GameTooltip:Hide()
    panel = panel or buildPanel()
    if panel:IsShown() then panel:Hide() return end
    self:Refresh(true)
    panel:Show()
    self:FillPanel()
end

-- (0.35.609) The ! button's right-click: Flow Improvements' own section (open it, say it in chat, the
-- button itself, and every Flow setting about it), then the Flow menu.
function Adv.MenuItems()
    local shown, hidden = Adv:Shown()
    local own = {
        { text = string.format("Open Flow Improvements (%d)", #shown), func = function() Adv:TogglePanel() end },
        { text = "Say them in chat", func = function() Adv:Print() end },
        { text = string.format("Hidden ones: %d (open the list to bring one back)", #hidden), disabled = true },
    }
    local items
    if ns.settings and ns.settings.WindowItems then
        local ok, rows = pcall(ns.settings.WindowItems, ns.settings, "improvements", "Flow Improvements", own)
        items = ok and rows or nil
    end
    items = items or { { title = true, text = "Flow Improvements" }, own[1], own[2] }
    -- (The first section shows as it is: a line after it, then the Flow menu's folded sections.)
    items[#items + 1] = { sep = true }
    for _, it in ipairs(ns.menu and ns.menu:RouteItems() or {}) do items[#items + 1] = it end
    return items
end
function Adv.OpenMenu()
    if not (ns.menu and ns.menu.Open) then return false end
    return ns.menu:Open(Adv.MenuItems())
end

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "improvements", { label = "Improvements", title = "Flow Improvements", order = 20,
    tip = ns.menu.WINDOW_TIPS.Improvements, open = function() ns.advisor:TogglePanel() end })
