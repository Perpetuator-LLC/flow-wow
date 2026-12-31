-- Flow Self-Tests: where a run of /flow test is (26.53.51).
--
-- "When we're running the flow test, it's kind of hard to see where we're at in the progress. So maybe if a dialog just
-- popped up and showed us that it was running." A run typed by hand takes half a minute, waits for fights, and said
-- nothing between its first line in the chat and its last.
--
--   * It opens when /flow test starts (TestRun.lua R.Typed), never for the tests a /reload runs by itself.
--   * Its X (or Escape) hides it and the run goes on; /flow test shows it again. Hidden, it stays so at the end: the
--     results are in the chat as ever.
--   * It's written between tests, TW.EVERY seconds apart at most, and what's left is reckoned once a second.
--   * No test touches it: for the length of each it isn't one of Flow's windows (the testAside below), so one that opens,
--     raises, counts or looks through them doesn't meet it.

local _, ns = ...
local TW = {}
ns.testWindow = TW

TW.TITLE = "Flow Self-Tests"
TW.EVERY = 0.2     -- seconds between two looks
TW.NAMES = 8       -- failed tests named in it (all of them: Copy, View)
TW.WIDTH = 400

-- Pure: seconds left. leftMs: what the tests still to do should take; doneMs: what those done since it began should have
-- taken; secs: how long they took, with the game's own frames between (a fight waited for not counted).
function TW.Left(leftMs, doneMs, secs)
    if secs < 1 or doneMs <= 0 then return leftMs / 1000 * 1.5 end
    return leftMs * secs / doneMs
end
function TW.LeftText(secs)
    if secs < 1 then return "nearly done" end
    if secs < 90 then return string.format("about %d s left", math.floor(secs + 0.5)) end
    return string.format("about %d min left", math.floor(secs / 60 + 0.5))
end
-- Pure: the failed tests' names, a line each, or "".
function TW.NamesText(names)
    local out = {}
    for i = 1, math.min(#(names or {}), TW.NAMES) do
        local n = tostring(names[i])
        out[i] = "- " .. (#n > 110 and n:sub(1, 107) .. "..." or n)
    end
    if #(names or {}) > TW.NAMES then out[#out + 1] = string.format("and %d more", #names - TW.NAMES) end
    return table.concat(out, "\n")
end
-- Pure: what it says. s: { state = "run" | "wait" | "stopped" | "done", kept (a whole run, not some by name), version, left (s) };
-- st: the run (TestRun.lua). -> its first line, the line under the bar, the failed ones' names
function TW.Words(s, st)
    local num = ns.testRun.Num
    local of = num(st.i) .. " of " .. num(st.total)
    if s.state == "wait" then return of, "waiting for the fight to end", "" end
    if s.state == "stopped" then
        return of, s.kept and "stopped: Go on does the rest, now or later" or "stopped", TW.NamesText(st.failing)
    end
    if s.state == "done" then
        local n = string.format("%s passed, %s failed", num(st.passed), num(st.failed))
        if s.kept then return "Flow " .. tostring(s.version) .. " is tested whole: " .. n, "A /reload saves the results.", TW.NamesText(st.failing) end
        return n, "Only the tests with that name. All of them: /flow test", TW.NamesText(st.failing)
    end
    return of, TW.LeftText(s.left or 0), ""
end

local function build()
    local f = CreateFrame("Frame", not TW.unnamed and "FlowSelfTests" or nil, UIParent)
    f:SetSize(TW.WIDTH, 124)
    f:SetPoint("TOP", 0, -150)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, TW.TITLE, "Interface\\Icons\\INV_Misc_Note_01")
    if not TW.unnamed then
        local p = ns.db.tests.window
        if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
        ns:MakeMovable(f, ns.PointIn(function() return ns.db.tests end, "window"), true)
        tinsert(UISpecialFrames, "FlowSelfTests")
    end
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's can't close it in a fight)

    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.count:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 10))
    f.count:SetJustifyH("LEFT")
    f.failed = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.failed:SetPoint("TOPRIGHT", -12, -(ns.theme.TITLE_H + 10))
    f.bar = ns.ui.Bar(f)
    f.bar:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 30)); f.bar:SetPoint("TOPRIGHT", -12, -(ns.theme.TITLE_H + 30))
    f.bar:SetHeight(10)
    f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND"); f.bar.bg:SetAllPoints(); f.bar.bg:SetColorTexture(0, 0, 0, 0.5)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 46)); f.note:SetPoint("TOPRIGHT", -12, -(ns.theme.TITLE_H + 46))
    f.note:SetJustifyH("LEFT")
    f.names = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.names:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -6)
    f.names:SetWidth(TW.WIDTH - 24)
    f.names:SetJustifyH("LEFT")

    -- Stop while it runs, Go on once stopped, Reload at the end of a whole run.
    f.go = ns.theme.PanelButton(f, "Stop", 90)
    f.go:SetPoint("BOTTOMRIGHT", -12, 10)
    f.go:SetScript("OnClick", function() TW.Press() end)
    ns.TipOnHover(f.go, function() return TW.Tip() end)
    -- (26.53.120: "just a button I could click, really copy the details ... and then maybe another button that says view".)
    f.copy = ns.theme.PanelButton(f, "Copy", 80)
    f.copy:SetPoint("BOTTOMLEFT", 12, 10)
    f.copy:SetScript("OnClick", function() TW.Copy() end)
    ns.TipOnHover(f.copy, function() return { "Copy", "Opens the results with all of it selected: press " .. ns.copyBox.KeyName() .. " and it says \"Copied\"." } end)
    f.view = ns.theme.PanelButton(f, "View", 80)
    f.view:SetPoint("LEFT", f.copy, "RIGHT", 6, 0)
    f.view:SetScript("OnClick", function() TW.Copy(true) end)
    ns.TipOnHover(f.view, { "View", "The results, to read." })
    f:Hide()
    return f
end
function TW._Frame() return TW.frame end

local BUTTON = { run = "Stop", wait = "Stop", stopped = "Go on", done = "Reload" }
local TIP = {
    run = { "Stop", "Stops after the test it's in. What's done is kept: /flow test does the rest." },
    stopped = { "Go on", "Does the tests that are left." },
    done = { "Reload", "The game saves the results when it reloads." },
}
TIP.wait = TIP.run
function TW.Tip() return TW.s and TIP[TW.s.state] or {} end

-- Writes it. (Nothing when it's hidden: the run doesn't pay for what nobody sees.)
function TW.Paint()
    local f, s = TW.frame, TW.s
    if not (f and s and f:IsShown()) then return false end
    local st = s.st
    local first, note, names = TW.Words(s, st)
    f.count:SetText(first)
    f.failed:SetText(s.state ~= "done" and st.failed .. " failed" or "")
    if st.failed > 0 then f.failed:SetTextColor(1, 0.35, 0.35) else f.failed:SetTextColor(0.7, 0.7, 0.7) end
    f.bar:SetMinMaxValues(0, math.max(1, st.total))
    f.bar:SetValue(st.i)
    f.note:SetText(note)
    if s.drawn ~= s.state then   -- (what changes only with the state)
        s.drawn = s.state
        local c = s.state == "done" and (st.failed > 0 and { 0.8, 0.25, 0.25 } or { 0.3, 0.75, 0.3 }) or ns.theme.arrow
        f.bar:SetStatusBarColor(c[1], c[2], c[3])
        f.names:SetText(names)
        f.go:SetText(BUTTON[s.state])
        f.go:SetShown(s.state ~= "done" or s.kept)
        f.copy:SetShown(s.state == "done")
        f.view:SetShown(s.state == "done")
        f:SetHeight(ns.theme.TITLE_H + 100 + (names ~= "" and (f.names:GetStringHeight() or 0) + 6 or 0))
    end
    return true
end

-- A run began. o: { kept, version, filter, left = fn() -> ms the tests still to do should take, now }
function TW.Begin(st, o)
    TW.frame = TW.frame or build()
    TW.s = { st = st, state = "run", kept = o.kept, version = o.version, filter = o.filter, leftMs = o.left, first = o.left(), secs = 0, at = o.now or GetTime() }
    TW.s.left = TW.Left(TW.s.first, 0, 0)
    if ns.copyBox and ns.copyBox.Old then ns.copyBox.Old(TW.ABOUT, "Old results: another run has begun.") end
    TW.frame:Show()
    TW.Paint()
end
-- Between two lots of tests. waiting: a fight is on, none are run. -> was it written?
function TW.Tick(st, waiting, now)
    local s = TW.s
    if not (s and s.st == st) then return false end
    now = now or GetTime()
    if s.state == "run" and not waiting then s.secs = s.secs + (now - s.at) end
    s.at = now
    local state = waiting and "wait" or "run"
    if state == s.state and s.painted and now - s.painted < TW.EVERY then return false end
    s.state, s.painted = state, now
    if not (TW.frame and TW.frame:IsShown()) then return false end
    if not s.asked or now - s.asked >= 1 then
        s.asked = now
        local left = s.leftMs()
        s.left = TW.Left(left, s.first - left, s.secs)
    end
    return TW.Paint()
end
-- It's over: state "done" or "stopped". lines: what the chat says too; ended: which run it was (TestRun.lua R.ended).
-- -> is it on screen (or was it hidden)?
function TW.End(st, state, lines, ended)
    local s = TW.s
    if not (s and s.st == st) then return false end
    s.state, s.lines, s.ended = state, lines, ended
    return TW.Paint()
end
-- /flow test while one runs: the window again.
function TW.Again()
    if not (TW.frame and TW.s) then return end
    TW.s.drawn = nil
    TW.frame:Show()
    TW.Paint()
end

function TW.Reload() ReloadUI() end   -- (from your click: allowed)
function TW.Press()
    local s = TW.s
    if not s then return end
    if s.state == "done" then TW.Reload()
    elseif s.state == "stopped" then ns.commands.test(s.kept and "" or s.filter or "")   -- (says so itself in a fight)
    else ns.testRun.Stop() end
end
TW.ABOUT = "self-tests"
-- The results in Flow Copy, ready for Ctrl+C. view: only to read.
function TW.Copy(view)
    local s = TW.s
    if not (s and s.lines and ns.copyBox) then return end
    ns.copyBox:Show("self-tests, " .. s.st.failed .. " failed", ns.testRun.Text(s.ended, s.lines), { about = TW.ABOUT, view = view })
end

-- Not one of Flow's windows while a test runs (Windows.lua keeps the list): put back after it, where it was.
ns:Register("testAside", "the self-tests' window", {
    take = function()
        local W, f = ns.windows, TW.frame
        if not (f and W.known[f]) then return nil end
        for i, x in ipairs(W.list) do
            if x == f then W.known[f] = nil; table.remove(W.list, i) return { f, i } end
        end
        return nil
    end,
    back = function(was)
        if not was then return end
        local W = ns.windows
        W.known[was[1]] = true
        table.insert(W.list, math.min(was[2], #W.list + 1), was[1])
    end,
})
