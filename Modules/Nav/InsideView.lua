-------------------------------------------------------------------------------
-- Flow - Nav/InsideView.lua (26.53.33)
-- What Flow Arrow is inside a dungeon or a raid: a small panel where the arrow stands outside.
--
-- "I know that we don't show the flow arrow inside of dungeons, but after I finish a dungeon, I need to know if I should
-- hearth." The game gives no position in there, so there is nothing to point at. The panel says what is known without any
-- work: the dungeon, how much of yours is left in it, the next boss (all from DungeonLeft.lua and DungeonTracker.lua, when
-- they have looked anyway). "What's next?" is the one thing that costs something, and it's done when you click it, once.
--
-- The question: your steps are gathered as if you stood at the dungeon's door (N.AsIfAt), a source a frame, and put in order
-- by the route's own planner (N.NextFrom), so the step it names is the one the arrow has when you come out. Then the ways
-- there are weighed (WaysOut.lua). A fight holds it. The answer stays as it is until you ask again or leave.
--
-- The panel has a frame of its own, hung from the arrow's place; the arrow and all that's drawn round it stay hidden in
-- there. Moving the panel moves the arrow's place.
-- Flow Dungeon Reminder has the same button and shows the same answer (IV.Box).
-------------------------------------------------------------------------------

local _, ns = ...
local IV = {}
ns.insideView = IV

IV.WIDTH = 270
IV.PAD = 10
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

-- Pure: the panel's lines. o: { place, left = how many things of yours, known = your quests here have been looked at,
-- boss = the next one's name, at, all = which one of how many, dead = every boss of the list is }
function IV.Text(o)
    local out = { "|cffffd200" .. tostring(o.place) .. "|r" }
    if o.known then
        out[2] = o.left == 0 and "|cff66ff66Nothing of yours left in here|r"
            or string.format("|cffff9040%d thing%s of yours left in here|r", o.left, o.left == 1 and "" or "s")
    end
    if o.boss then out[#out + 1] = string.format("Next boss: %s  |cff888888%d of %d|r", o.boss, o.at, o.all)
    elseif o.dead then out[#out + 1] = string.format("|cff66ff66All %d bosses beaten|r", o.all) end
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
    ans.at, ans.name, ans.sig, ans.frames = time(), job.name, IV.Sig(ns.quests.LogEntries()), job.frames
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
    local old = ans and ans.sig ~= IV.Sig(ns.quests.LogEntries())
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
function IV.Hang()
    local arrow = ns.nav.arrowFrame
    local cx, cy = arrow:GetCenter()
    local k = (arrow:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local at = (cy or 0) * k >= (UIParent:GetHeight() or 0) / 2 and "TOP" or "BOTTOM"
    local y = at == "TOP" and arrow:GetTop() or arrow:GetBottom()
    local look, box = _G.FlowLookButton, nil
    if look and look:IsShown() then box = ns.guides.RectOf(look) end
    local dy = cx and y and IV.Aside(at, cx * k, y * k, IV.WIDTH * k / 2, box) or 0
    panel:SetScale(arrow:GetScale() or 1)
    panel:ClearAllPoints()
    panel:SetPoint(at, arrow, at, 0, dy / k)
end
-- The panel was dragged: the arrow's place goes with it, and is saved as after a drag of its own.
function IV.Moved()
    local arrow = ns.nav.arrowFrame
    if InCombatLockdown() then return IV.Hang() end   -- (never moved in a fight, as the arrow)
    local _, cy = panel:GetCenter()
    local k = (panel:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local at = (cy or 0) * k >= (UIParent:GetHeight() or 0) / 2 and "TOP" or "BOTTOM"
    arrow:ClearAllPoints()
    arrow:SetPoint(at, panel, at, 0, 0)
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
    f.head = ns.theme:TitleBar(f, "Flow Arrow", "Interface\\Icons\\INV_Misc_Map_01")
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
    ns.TipOnHover(f, { "Flow Arrow, in a dungeon", "The game doesn't say where you are in here, so there's nothing to point at. "
        .. "Flow rests until you're out: only what you use in here goes on.", "Ctrl + drag: move it (and the arrow). Right-click: options." })
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", IV.PAD, -(ns.theme.TITLE_H + 8))
    f.text:SetPoint("RIGHT", -IV.PAD, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetSpacing(3)
    f.ask = ns.theme.PanelButton(f, "What's next?", 130, 22)
    f.ask:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -8)
    f.ask:SetScript("OnClick", function() IV.Ask("panel") end)
    ns.TipOnHover(f.ask, IV.ASK_TIP)
    f.away = ns.theme.PanelButton(f, "Put away", 90, 22)
    f.away:SetPoint("LEFT", f.ask, "RIGHT", 8, 0)
    f.away:SetScript("OnClick", function() IV.PutAway() end)
    ns.TipOnHover(f.away, { "Put away", "Closes the answer. The panel stays." })
    f.box = IV.Box(f)
    f.box:SetPoint("TOPLEFT", f.ask, "BOTTOMLEFT", -2, -8)
    f:Hide()
    return f
end
IV.ASK_TIP = { "What's next?", "Your next step outside, and the ways to it with their times: running out, your hearthstone, your own "
    .. "travel spells, a portal when there's a mage with you. Worked out once, when you click; in a fight, when it's over." }

-- What the panel says, from what the dungeon's own parts know already.
function IV.Facts(name)
    local DL, DT = ns.dungeonLeft, ns.dungeonTracker
    local v = DL.VisitFor(name)
    local ahead, all = DT.BossesAhead(name)
    local left = v and (DL.lookedAt == v and DL.looked or DL.LeftIn(v))
    return { place = v and v.wing and (name .. ", " .. v.wing) or name, known = v ~= nil, left = left and #left or 0,
        boss = ahead[1] and tostring(ahead[1].name) or nil, at = all - #ahead + 1, all = all, dead = all > 0 and #ahead == 0 }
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
    panel.text:SetText(table.concat(IV.Text(IV.Facts(name)), "\n"))
    -- (Asked in Flow Dungeon Reminder: it's read there, while that is up.)
    local there = IV.asked == "reminder" and ns.dungeonNotice.Up()
    local h = 0
    if there then panel.box:Hide() else h = IV.Fill(panel.box, IV.WIDTH - 2 * IV.PAD + 4) end
    panel.away:SetShown(h > 0 and not IV.job)
    panel.ask:SetEnabled(IV.job == nil)
    panel:SetHeight(ns.theme.TITLE_H + 8 + height(panel.text, 3) + 8 + 22 + (h > 0 and h + 8 or 0) + IV.PAD)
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
    note = "(what's left, the next boss, \"What's next?\")",
    tip = "Inside a dungeon or a raid the game doesn't say where you are, so the arrow can't point. In its place stands a small panel: how much "
        .. "of yours is left in there, the next boss, and \"What's next?\", which names your next step outside and the quickest way to it. "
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
    if IV.job then out[2] = "  what's next: being worked out" .. (IV.job.wait and ", waits for the fight" or "") end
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
