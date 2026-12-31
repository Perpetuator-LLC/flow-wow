-------------------------------------------------------------------------------
-- Flow - Nav/InsideView.lua (26.53.33)
-- What Flow Arrow is inside a dungeon or a raid: a small panel where the arrow stands outside.
--
-- "I know that we don't show the flow arrow inside of dungeons, but after I finish a dungeon, I need to know if I should
-- hearth." The game gives no position in there, so there is nothing to point at. The panel tells what's done (26.53.81: "it does
-- make sense for it to start telling the user what's done"): the bosses beaten and the last one, your quests here, what's
-- still yours, the next boss. All of it was worked out at the dungeon's last moment (DungeonMoments.lua); the panel only
-- writes it, always the same size. "What's next?" is the one thing that costs something, and it's done when you click it, once.
--
-- The question: your steps are gathered as if you stood at the dungeon's door (N.AsIfAt), a source a frame, and put in order
-- by the route's own planner (N.NextFrom), so the step it names is the one the arrow has when you come out. Then the ways
-- there are weighed (WaysOut.lua). A fight holds it. The answer stays as it is until you ask again or leave.
--
-- The panel has a frame of its own, hung from the arrow's place; the arrow and all that's drawn round it stay hidden in
-- there. Moving the panel moves the arrow's place.
-- (26.53.89) It lay over the game's red messages ("Out of range"): it's low now, its title bar carries the dungeon's name and
-- "What's next?" stands beside the last line, and where the arrow stands above the red text the panel does too (IV.Above).
-- Flow Dungeon Reminder has the same button and shows the same answer (IV.Box).
-------------------------------------------------------------------------------

local _, ns = ...
local IV = {}
ns.insideView = IV

IV.WIDTH = 300
IV.PAD = 10
IV.HEAD_H = 18    -- the title bar, slimmer than a window's: with the lines the panel is 80 high, and there are 86 between
IV.LINE_H = 14    -- Flow Top Bar and the red text
IV.ASK_W, IV.ASK_H = 92, 16
IV.INDEX_SECS = 20   -- the dungeons are still being read from the quest data: waited for this long
IV.ROW = "what's next, asked in a dungeon"   -- (/flow perf)

IV.ans = nil   -- the answer: WaysOut.lua's { step, noDoor, from, ways }, and { at = time(), sig, name = the dungeon's }
IV.job = nil   -- the question being worked out: { name, wait = "fight" or nil }
IV.asked = nil -- where it was asked: "panel" or "reminder"

ns:Register("testAside", "inside view", { of = function() return IV end, none = { "ans", "job", "asked", "failed" } })

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: what you had finished and handed in: changes when a quest or a line of one is done, taken or given in; not at every kill.
function IV.Sig(entries)
    local parts = {}
    for i, q in ipairs(entries or {}) do
        local n = 0
        for _, o in ipairs(q.objectives or {}) do if o.finished then n = n + 1 end end
        parts[i] = tostring(q.id) .. (q.complete and "!" or "") .. n
    end
    table.sort(parts)
    return table.concat(parts, "|")
end

-- Pure: the panel's lines, at most IV.LINES of them, each short enough for one line. o: { place, known = it has been worked
-- out, beaten, all = bosses beaten of how many (0: Flow has no list), last = the last one beaten, done, quests = your quests
-- here done of how many, left = what's still yours (DungeonLeft.lua's DL.Left), boss = the next one's name }
IV.LINES = 5
-- Pure: you just came in, or reloaded: what the panel and the Flow Tracker say until the first look.
function IV.NotYet(fight) return "Your quests and bosses here: " .. (fight and "after this fight." or "in a moment.") end
function IV.Text(o)
    local out = { "|cffffd200" .. tostring(o.place) .. "|r" }
    if not o.known then
        out[2] = "|cff888888" .. IV.NotYet(o.fight) .. "|r"
        return out
    end
    if o.all > 0 and o.beaten >= o.all then out[2] = string.format("|cff66ff66All %d bosses beaten|r", o.all)
    elseif o.beaten == 0 then out[2] = o.all > 0 and string.format("Bosses: none of %d beaten yet", o.all) or "Bosses: none beaten yet"
    else
        out[2] = "Bosses: " .. (o.all > 0 and string.format("%d of %d", o.beaten, o.all) or o.beaten) .. " beaten" .. (o.last and (", last " .. o.last) or "")
    end
    local n = #o.left
    if n > 0 then
        out[3] = string.format("Your quests here: %d of %d done", o.done, o.quests)
        -- (What there is most need to see first, and how many: a long name is cut at the panel's edge. All of them: its tooltip.)
        out[4] = string.format("|cffff9040Still yours%s:|r %s", n > 1 and string.format(" (%d)", n) or "", o.left[1].text)
    elseif o.quests > 0 then out[3] = "|cff66ff66Your quests here are all done|r"
    else out[3] = "|cff888888No quest of yours in here|r" end
    if o.boss then out[#out + 1] = "Next boss: " .. o.boss end
    return out
end

-- Pure: its tooltip: what's still yours, each on a line, where it lies when that's known.
function IV.Tip(o)
    local out = { "Flow Arrow, in a dungeon" }
    for i, l in ipairs(o and o.left or {}) do
        if i > 8 then out[#out + 1] = string.format("and %d more", #o.left - 8) break end
        out[#out + 1] = string.format("|cffffd200%s:|r %s%s", l.title, l.text, l.where and (". " .. l.where) or "")
    end
    out[#out + 1] = "The game doesn't say where you are in here, so there's nothing to point at. Flow rests until you're out: it looks again "
        .. "when a boss is beaten or a quest of yours here moves on, never in a fight."
    out[#out + 1] = "Ctrl + drag: move it (and the arrow). Right-click: options."
    return out
end

-- Pure: does it stand there? inside: in a dungeon or a raid; the rest: the arrow's setting, the panel's, the arrow's first
-- showing to a new player, the login picture playing.
function IV.Wanted(inside, arrow, panel, revealed, intro)
    return (inside and arrow ~= false and panel ~= false and revealed and not intro) and true or false
end

-- Pure: what stands under the button when there's no answer yet. -> words, or nil
function IV.Waiting(job, failed)
    if job then return job.wait == "fight" and "After this fight Flow works it out." or "Working it out..." end
    return failed and "Flow couldn't work it out. Click to try again." or nil
end

-- Pure: how far the panel steps aside for Flow Look's button, which stands under the arrow outside and in here too. at: "TOP"
-- (the panel hangs down from y) or "BOTTOM" (it stands on y); x: its middle, half: half its width; look: { l, r, b, t } or
-- nil. All in the screen's units. -> up (+) or down (-)
IV.REACH = 320   -- (as far as a long answer reaches, so it doesn't step aside only when one opens)
function IV.Aside(at, x, y, half, look)
    if not (look and look.l and look.r > x - half and look.l < x + half) then return 0 end
    if at == "TOP" then return look.t > y - IV.REACH and look.b < y and look.b - 4 - y or 0 end
    return look.b < y + IV.REACH and look.t > y and look.t + 4 - y or 0
end

-- The panel's height with no answer open.
function IV.Rest() return IV.HEAD_H + 3 + (IV.LINES - 1) * IV.LINE_H + 3 end
-- Pure: how much higher it hangs so that it ends above the game's red text. All in the screen's units, from its top down. o:
-- { top = where it would hang (the arrow's top edge), arrow = the arrow's bottom edge, tall = its height with no answer,
-- l, r = its sides, red, redL, redR = where the red text starts and its sides (nil: not said), bar = the bottom of Flow Top Bar }
-- 0: it's clear of it, or the arrow isn't kept above the red text: then it stays where the arrow is.
function IV.Above(o)
    if not o.red or o.arrow > o.red or o.top + o.tall <= o.red then return 0 end
    if o.redL and o.redR and (o.r <= o.redL or o.l >= o.redR) then return 0 end
    return math.max(0, o.top - math.max(o.red - o.tall, o.bar or 0))
end

-------------------------------------------------------------------------------
-- The question
-------------------------------------------------------------------------------

-- The dungeon the question is about: the one you're in, or the one your body lies in. -> name, visit (DungeonLeft.lua)
function IV.Here()
    local name = ns.dungeonTracker.Inside()
    local v = ns.dungeonLeft.cur
    if name then return name, v and v.name == name and v or nil end
    if v and not v.out and ns.dungeonLeft.Ghost() then return v.name, v end
    return nil
end

-- Where the ways are planned from: the dungeon's door; or, when Flow doesn't know it, where a way of yours lands.
-- -> { map, x, y, cont, wx, wy }, is it the door?, what it is instead
function IV.Spot(name, visit)
    local D, WA = ns.dungeons, ns.waysOut
    local key = visit and visit.key or D.KeyNamed(name)
    local e = key and D:EntranceFor(key, nil, visit and visit.wing) or nil
    local door = e and WA.World(e.map, e.x, e.y)
    if door then return door, true end
    for _, w in ipairs(WA.Homes()) do if w.land then return w.land, false, w.name end end
    for _, w in ipairs(WA.Casts()) do if w.land then return w.land, false, w.city or w.name end end
    return nil, false
end

-- The crossing to another continent is made from the steps of the gathering before (Crossings.lua C.Waiting): after a reload
-- in here there was none, and quests handed in since may have been what it was for. Pure: are the crossings of a gathering
-- still those the steps ask for now? list: the gathering's; now: the crossing source, asked again with its steps in.
function IV.SameCrossings(list, now)
    local function sig(steps)
        local out = {}
        for _, g in ipairs(steps) do if g.provider == "crossing" then out[#out + 1] = tostring(g.key) .. "=" .. tostring(g.text) end end
        table.sort(out)
        return table.concat(out, "|")
    end
    return sig(list) == sig(now)
end

-- The work, in pieces (N.Sliced's fn). spot, door, from: IV.Spot's; gather: the steps have to be gathered first.
function IV.Work(pause, spot, door, from, gather)
    local N = ns.nav
    local again = gather
    for _ = 1, 2 do
        if not again then break end
        local piece = N.Gatherer()
        local done, list = piece()
        while not done do
            pause()
            done, list = piece()
        end
        N.gatherQuiet = nil
        N:Collect(list)
        N.litePending = true   -- (you do more in here before you're out: gathered again then)
        pause()
        local now = {}
        N._gatherFrom("crossing", ns:Get("navGoal", "crossing"), now)
        again = not IV.SameCrossings(list, now)
        pause()
    end
    local choice, plan = N.NextFrom(spot, true)
    pause()
    local ans = ns.waysOut.Look(door and spot or nil, choice, plan, pause)
    ans.from = from
    return ans
end

-- Your quests as the dungeon's last moment had them; a ghost's outside, from the log.
local function sigNow(name)
    local f = ns.dungeonMoments.Facts(name)
    return IV.Sig(f and f.log or ns.quests.LogEntries())
end

local tick
local function later(secs) ns.perf.Later(secs or 0, function() tick() end) end
local function finish(job)
    IV.job = nil
    ns.insidePause.Asked(job.was)   -- (/flow perf: what ran for this was meant)
    IV.Changed()
end
local function give(job)
    local spot, door, from = IV.Spot(job.name, job.visit)
    job.spot = spot
    if not spot then   -- (nowhere to plan from: it says so, with the ways that can still be named)
        job.step = ns.nav.Sliced(function(pause) return ns.waysOut.Look(nil, nil, nil, pause) end)
        return
    end
    local N = ns.nav
    local gather = ns.inside.Where() or N.cameOutAt ~= nil or #(N:Goals() or {}) == 0
    job.step = N.Sliced(function(pause) return IV.Work(pause, spot, door, not door and from or nil, gather) end)
end
local function piece(job)
    if not job.step then give(job) return false end
    if job.spot then return ns.nav.AsIfAt(job.spot, job.step) end
    return job.step()
end
local timed
tick = function()
    local job = IV.job
    if not job then return end
    if ns.InFight() then
        if job.wait ~= "fight" then job.wait = "fight"; IV.Changed() end
        return   -- (PLAYER_REGEN_ENABLED goes on with it)
    end
    if job.wait then job.wait = nil; IV.Changed() end
    if ns.dungeons.Indexing() and GetTime() - job.at < IV.INDEX_SECS then return later(0.5) end
    timed = timed or ns.perf.Wrap(IV.ROW, piece)
    job.frames = job.frames + 1
    local ok, done, ans = pcall(timed, job)
    if not ok then
        ns:Log("dungeon", "what's next: " .. tostring(done))
        if ns.problems then ns.problems.Note("error", "InsideView.lua", tostring(done)) end
        IV.failed = true
        return finish(job)
    end
    if not done then return later(0) end
    ans.at, ans.name, ans.sig, ans.frames = time(), job.name, sigNow(ns.dungeonTracker.Inside()), job.frames
    IV.ans = ans
    ns:Log("dungeon", string.format("what's next in %s: %s, %d way(s), %d frame(s)", tostring(job.name),
        ans.step and tostring(ans.step.key) or "no step", #ans.ways, job.frames))
    finish(job)
end
IV._Tick = function() tick() end   -- (tests: a frame)

-- A click on "What's next?". where: "panel" or "reminder". -> true when it's being worked out
function IV.Ask(where)
    local name, visit = IV.Here()
    if not name then return false end
    IV.asked = where
    if IV.job then IV.Changed() return true end   -- (asked already)
    IV.failed = nil
    IV.job = { name = name, visit = visit, at = GetTime(), frames = 0, was = ns.insidePause.Snap(ns.perf.stats),
        wait = ns.InFight() and "fight" or nil }
    IV.Changed()
    if not IV.job.wait then later(0) end
    return true
end
function IV.PutAway()
    IV.ans, IV.job, IV.failed = nil, nil, nil
    IV.Changed()
end

-------------------------------------------------------------------------------
-- The answer, drawn: the same in the panel and in Flow Dungeon Reminder
-------------------------------------------------------------------------------
local function height(fs, lines) return tonumber(ns.api.Safe(fs:GetStringHeight())) or 13 * (lines or 1) end
local function clock(t) return date("%H:%M", t) end

local function row(box, i)
    local r = box.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, box)
    r:SetPoint("LEFT"); r:SetPoint("RIGHT")
    r.hot = r:CreateTexture(nil, "HIGHLIGHT"); r.hot:SetAllPoints()
    r.hot:SetColorTexture(1, 1, 1, 0.08)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("TOPLEFT", 2, -2); r.text:SetPoint("RIGHT", -2, 0)
    r.text:SetJustifyH("LEFT")
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 8, -1); r.sub:SetPoint("RIGHT", -2, 0)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetTextColor(0.75, 0.75, 0.75)
    r:SetScript("OnClick", function(self) if self.way then ns:Print(ns.waysOut.Where(self.way)) end end)
    ns.TipOnHover(r, function() return r.tip or {} end)
    box.rows[i] = r
    return r
end
function IV.Box(parent)
    local box = CreateFrame("Frame", nil, parent)
    box.rows = {}
    box.head = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    box.head:SetPoint("TOPLEFT", 2, 0); box.head:SetPoint("RIGHT", -2, 0)
    box.head:SetJustifyH("LEFT")
    box.foot = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    box.foot:SetPoint("RIGHT", -2, 0)
    box.foot:SetJustifyH("LEFT")
    box:Hide()
    return box
end
-- Writes what there is to say into a box. -> its height (0: nothing, and it's hidden)
function IV.Fill(box, width)
    local ans = not IV.job and IV.ans or nil
    local wait = IV.Waiting(IV.job, IV.failed)
    if not (ans or wait) then box:Hide() return 0 end
    box:SetWidth(width)
    local rows, head = {}, wait
    if ans then rows, head = ns.waysOut.Rows(ans, time(), clock) end
    box.head:SetText(head)
    local y = height(box.head) + 4
    for i, d in ipairs(rows) do
        local r = row(box, i)
        r.way, r.tip = d.way, d.tip
        r.text:SetText(d.text)
        r.sub:SetText(d.sub or "")
        local h = height(r.text) + (d.sub and height(r.sub) + 1 or 0) + 5
        r:SetHeight(h)
        r:SetPoint("TOP", box, "TOP", 0, -y)
        r:Show()
        y = y + h
    end
    for i = #rows + 1, #box.rows do box.rows[i]:Hide() end
    local old = ans and ans.sig ~= sigNow(ns.dungeonTracker.Inside())
    box.foot:SetShown(old and true or false)
    if old then
        box.foot:SetText("Worked out at " .. clock(ans.at) .. ". You've done more since: ask again for how it is now.")
        box.foot:SetPoint("TOPLEFT", 2, -(y + 2))
        y = y + 2 + height(box.foot, 2)
    end
    box:SetHeight(y)
    box:Show()
    return y
end

-------------------------------------------------------------------------------
-- The panel
-------------------------------------------------------------------------------
local panel
function IV._Frame() return panel end

-- Where the panel hangs: from the arrow's place, away from the nearer edge of the screen, so a longer answer has room.
-- -> the edge, how far from the arrow's (in the arrow's units; up is +)
function IV.Place()
    local arrow = ns.nav.arrowFrame
    local cx, cy = arrow:GetCenter()
    local k = (arrow:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local high = UIParent:GetHeight() or 0
    local at = (cy or 0) * k >= high / 2 and "TOP" or "BOTTOM"
    local top, bottom = arrow:GetTop(), arrow:GetBottom()
    if not (cx and top and bottom) then return at, 0 end
    local half, up = IV.WIDTH * k / 2, 0
    if at == "TOP" then
        local red, redL, redR = ns.errorBand.Starts()
        up = IV.Above({ top = high - top * k, arrow = high - bottom * k, tall = IV.Rest() * k, l = cx * k - half, r = cx * k + half,
            red = red, redL = redL, redR = redR, bar = ns.infoBar.Ends() })
    end
    local look, box = _G.FlowLookButton, nil
    if look and look:IsShown() then box = ns.guides.RectOf(look) end
    return at, (up + IV.Aside(at, cx * k, (at == "TOP" and top or bottom) * k + up, half, box)) / k
end
local hung = {}   -- the edge it hangs by, and how far from the arrow's
function IV.Hang()
    local arrow = ns.nav.arrowFrame
    hung.at, hung.off = IV.Place()
    panel:SetScale(arrow:GetScale() or 1)
    panel:ClearAllPoints()
    panel:SetPoint(hung.at, arrow, hung.at, 0, hung.off)
end
-- The panel was dragged: the arrow's place goes with it, and is saved as after a drag of its own.
function IV.Moved()
    local arrow = ns.nav.arrowFrame
    if InCombatLockdown() then return IV.Hang() end   -- (never moved in a fight, as the arrow)
    if select(2, panel:GetPoint()) == arrow then return IV.Hang() end   -- (it still hangs from the arrow: nothing was dragged)
    local _, cy = panel:GetCenter()
    local k = (panel:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local at = (cy or 0) * k >= (UIParent:GetHeight() or 0) / 2 and "TOP" or "BOTTOM"
    local function put(off)
        arrow:ClearAllPoints()
        arrow:SetPoint(at, panel, at, 0, -off)
    end
    -- (26.53.89) What it stands aside by isn't the arrow's: saved with it, the arrow's place went that much further at each
    -- drag. Dropped where nothing is in its way, the arrow has the very place you gave the panel.
    local off = hung.at == at and hung.off or 0
    put(off)
    if off ~= 0 then
        local _, still = IV.Place()
        if still == 0 then put(0) end
    end
    arrow.savePlace()   -- (from the screen's nearest edge, so it hangs from the panel no more)
    ns.screenChange.AfterDrag(panel)
    IV.Hang()
end

local function build()
    local f = CreateFrame("Frame", "FlowInsideView", UIParent)
    f:SetSize(IV.WIDTH, 110)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.85)
    f.head = ns.theme:TitleBar(f, "Flow Arrow", "Interface\\Icons\\INV_Misc_Map_01")   -- (its words: the dungeon's name, IV.Refresh)
    f.head:SetHeight(IV.HEAD_H)
    f.head.icon:SetSize(13, 13)
    f.head.text:SetPoint("RIGHT", -IV.PAD, 0)
    f.head.text:SetJustifyH("LEFT")
    f.head.text:SetWordWrap(false)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if not ns.MoveKeyDown() or InCombatLockdown() then return end
        local ok, held = pcall(ns.guides.Hold, self, IV.Moved)
        if not (ok and held) then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        local ok, held = pcall(ns.guides.Release, self)
        if ok and held then return end
        self:StopMovingOrSizing()
        IV.Moved()
    end)
    -- The arrow's own menu: how it looks, what it shows, this panel's tick.
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then ns.nav.arrowFrame:GetScript("OnClick")(ns.nav.arrowFrame, button) end
    end)
    ns.TipOnHover(f, function() return IV.Tip(f.facts) end)
    -- (Each line has its place, said or not: the panel keeps its size, and the button stays under your mouse.)
    f.lines = { f.head.text }
    for i = 2, IV.LINES do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        l:SetPoint("TOPLEFT", IV.PAD, -(IV.HEAD_H + 3 + (i - 2) * IV.LINE_H))
        l:SetPoint("RIGHT", i == IV.LINES and -(IV.PAD + IV.ASK_W) or -IV.PAD, 0)
        l:SetJustifyH("LEFT")
        l:SetWordWrap(false)
        f.lines[i] = l
    end
    f.ask = ns.theme.PanelButton(f, "What's next?", IV.ASK_W, IV.ASK_H)
    f.ask:SetNormalFontObject(GameFontNormalSmall); f.ask:SetHighlightFontObject(GameFontHighlightSmall); f.ask:SetDisabledFontObject(GameFontDisableSmall)
    f.ask:SetPoint("TOPRIGHT", -4, -(IV.Rest() - 2 - IV.ASK_H))
    f.ask:SetScript("OnClick", function() IV.Ask("panel") end)
    ns.TipOnHover(f.ask, IV.ASK_TIP)
    f.away = ns.theme.PanelButton(f, "Put away", 70, IV.ASK_H)
    f.away:SetNormalFontObject(GameFontNormalSmall); f.away:SetHighlightFontObject(GameFontHighlightSmall)
    f.away:SetPoint("TOPRIGHT", -4, -1)
    f.away:SetFrameLevel(f.head:GetFrameLevel() + 2)
    f.away:SetScript("OnClick", function() IV.PutAway() end)
    ns.TipOnHover(f.away, { "Put away", "Closes the answer. The panel stays." })
    f.box = IV.Box(f)
    f.box:SetPoint("TOPLEFT", IV.PAD - 2, -(IV.Rest() + 6))
    f:Hide()
    return f
end
IV.ASK_TIP = { "What's next?", "Your next step outside, and the ways to it with their times: running out, your hearthstone, your own "
    .. "travel spells, a portal when there's a mage with you. Worked out once, when you click; in a fight, when it's over." }

-- What the panel says, from what was worked out at the dungeon's last moment (f: DungeonMoments.lua's facts, or nil).
-- (A quest whose rest is in another wing, or that failed, isn't one to do in here.)
function IV.Facts(name, f)
    if not f then return { place = name, fight = ns.InFight() } end
    local done, quests = 0, 0
    for _, q in ipairs(f.mine) do
        local s = ns.dungeonTracker.State(q)
        if s == "done" then done = done + 1 end
        if s == "done" or s == "todo" then quests = quests + 1 end
    end
    return { place = f.wing and (name .. ", " .. f.wing) or name, known = true, left = f.left, done = done, quests = quests,
        beaten = f.beaten, all = f.all, last = f.last, boss = f.ahead[1] and tostring(f.ahead[1].name) or nil }
end

function IV.Refresh()
    local name = ns.dungeonTracker.Inside()
    -- Out of it: the answer was about getting out. (A ghost running back is still about to be in there.)
    local here = name or IV.Here()
    for _, x in ipairs({ "ans", "job" }) do if IV[x] and IV[x].name ~= here then IV[x] = nil end end
    if not here then IV.failed, IV.asked = nil, nil end
    local nav = ns.db.nav
    if not (IV.Wanted(name ~= nil, nav.enabled, nav.insidePanel, ns.reveal:Shown("arrow"), ns.nav.intro) and ns.nav.arrowFrame) then
        if panel then panel:Hide() end
        return false
    end
    panel = panel or build()
    panel.facts = IV.Facts(name, ns.dungeonMoments.Facts(name))
    local text = IV.Text(panel.facts)
    for i, l in ipairs(panel.lines) do l:SetText(text[i] or "") end
    -- (Asked in Flow Dungeon Reminder: it's read there, while that is up.)
    local there = IV.asked == "reminder" and ns.dungeonNotice.Up()
    local h = 0
    if there then panel.box:Hide() else h = IV.Fill(panel.box, IV.WIDTH - 2 * IV.PAD + 4) end
    panel.away:SetShown(h > 0 and not IV.job)
    panel.ask:SetEnabled(IV.job == nil)
    panel:SetHeight(IV.Rest() + (h > 0 and h + 6 + IV.PAD or 0))
    IV.Hang()
    if not panel:IsShown() then panel:Show() end
    return true
end
-- The question began, waits, or is answered: in both places.
function IV.Changed()
    IV.Refresh()
    if ns.dungeonNotice.Up() then ns.dungeonLeft.Refresh() end
end

local function safely()
    local ok, err = pcall(IV.Refresh)
    if not ok then
        ns:Log("dungeon", "the arrow's panel: " .. tostring(err))
        if ns.problems then ns.problems.Note("error", "InsideView.lua", tostring(err)) end
    end
end
IV.Again = safely
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do ns:On(ev, safely) end
ns:On("PLAYER_REGEN_ENABLED", function() if IV.job and IV.job.wait == "fight" then ns.perf.After(1, function() tick() end) end end)

-- In Flow Edit Mode it stands for the arrow: a drag moves the arrow's place, the wheel sizes both.
ns:Register("editFrame", "arrowInside", { name = "the arrow", frame = "FlowInsideView", noSize = true, wheel = function(delta)
    local h = ns.editFrames.handles.arrow
    if h then h:ScaleBy(delta); IV.Hang() end
    return true
end })

ns.settings:AddCheck({
    group = "route", topic = "travel.arrow", window = "arrow",
    label = "In a dungeon, a panel in the arrow's place",
    note = "(what's done, what's left, \"What's next?\")",
    tip = "Inside a dungeon or a raid the game doesn't say where you are, so the arrow can't point. In its place stands a small panel: the bosses "
        .. "beaten, your quests in there done and what's still yours, the next boss, and \"What's next?\", which names your next step outside and "
        .. "the quickest way to it. It's brought up to date after a boss and when a quest of yours moves on, never in a fight. "
        .. "Off: nothing stands there. Flow Dungeon Reminder keeps its own \"What's next?\".",
    get = function() return ns.db.nav.insidePanel ~= false end,
    set = function(on)
        if on then ns.db.nav.insidePanel = nil else ns.db.nav.insidePanel = false end
        IV.Refresh()
    end,
})

-- For the diagnostics (DungeonLeft.lua's lines).
function IV.Lines()
    local a = IV.ans
    local out = { string.format("The arrow's panel in a dungeon (InsideView.lua): %s%s", panel and panel:IsShown() and "shown" or "not shown",
        ns.db.nav.insidePanel == false and " (turned off)" or "") }
    local red = panel and panel:IsShown() and ns.errorBand.Starts()
    local box = red and ns.guides.RectOf(panel)
    if box then
        local high = UIParent:GetHeight() or 768
        out[#out + 1] = string.format("  from the top of the screen: %.1f to %.1f (%.1f with no answer open), moved %.1f from the arrow's edge; the bar ends at %.1f, the red text starts at %.1f",
            high - box.t, high - box.b, high - box.t + IV.Rest() * (panel:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1), hung.off or 0, ns.infoBar.Ends(), red)
    end
    if IV.job then out[#out + 1] = "  what's next: being worked out" .. (IV.job.wait and ", waits for the fight" or "") end
    if a then
        out[#out + 1] = string.format("  what's next, worked out at %s in %d frame(s): %s%s", clock(a.at), a.frames or 0,
            a.step and tostring(a.step.key) or "no step", a.noDoor and "; the door isn't known" or "")
        for _, w in ipairs(a.ways) do
            out[#out + 1] = string.format("    %s: %s%s%s", ns.waysOut.Title(w), w.sec and math.floor(w.sec + 0.5) .. " s" or "?",
                (w.wait or 0) > 0 and string.format(" (%d s of it the cooldown)", w.wait) or "", w.on and (", " .. w.on) or "")
        end
    end
    return out
end
