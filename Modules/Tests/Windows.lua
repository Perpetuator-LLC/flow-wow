-- Self-tests for how Flow's windows stack (Modules/Windows.lua, 0.35.817). Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)); the windows they make are their own, hidden
-- again after, and anything of Flow's they open is closed again.

local _, ns = ...

-- Two windows made the way every Flow window is (a title bar, on UIParent), each with
-- rows and a child on each row, for the stacking tests. Made once, kept hidden and
-- invisible between tests (0.35.817).
local stackPair
local function windowPair()
    if not stackPair then
        stackPair = {}
        for i = 1, 2 do
            local f = CreateFrame("Frame", nil, UIParent)
            f:SetSize(200, 120); f:SetPoint("CENTER", (i - 1) * 40, 0); f:SetAlpha(0)
            f:SetFrameStrata("HIGH")   -- (registering moves a window of this strata to W.STRATA)
            f:EnableMouse(true)
            ns.theme:TitleBar(f, "Flow Test " .. i)
            -- (Set after the title bar, as most windows do: the raise must survive it.)
            f:SetScript("OnShow", function(self) self.opened = (self.opened or 0) + 1 end)
            f:SetScript("OnDragStart", function() end)
            f.rows = {}
            for r = 1, 3 do
                local b = CreateFrame("Button", nil, f)
                b:SetSize(180, 18); b:SetPoint("TOPLEFT", 10, -26 - r * 20)
                b:SetFrameLevel(f:GetFrameLevel() + 2)
                b.inner = CreateFrame("Frame", nil, b)
                b.inner:SetAllPoints(); b.inner:SetFrameLevel(b:GetFrameLevel() + 3)
                f.rows[r] = b
            end
            f:Hide()
            stackPair[i] = f
        end
    end
    return stackPair[1], stackPair[2]
end
local function pairDone(a, b) a:Hide(); b:Hide() end

ns:Register("test", "windows: two Flow windows' parts never interleave, whichever is raised", function(t)
    -- "If one's on top of the other, all of its elements should be on top of the other."
    local W = ns.windows
    if InCombatLockdown() then return end
    local a, b = windowPair()
    t:ok(W.known[a] and W.known[b], "a window with a Flow title bar is a Flow window")
    t:eq(a:GetFrameStrata(), W.STRATA, "every Flow window you open lives in one strata")
    t:ok(a:IsToplevel(), "and is toplevel")
    a:Show(); b:Show()
    -- As they were before 0.35.817: both windows at one level, the rows a few above.
    W.SetBase(a, 5); W.SetBase(b, 5)
    t:ok(not W.Above(a, b) and not W.Above(b, a), "at one level, their parts interleave (the report)")
    local off = a.rows[1].inner:GetFrameLevel() - a:GetFrameLevel()
    W.Raise(a)
    t:ok(W.Above(a, b), "raised: every part of the first above every part of the second")
    t:eq(a.rows[1].inner:GetFrameLevel() - a:GetFrameLevel(), off, "its rows kept their place in it")
    W.Raise(b)
    t:ok(W.Above(b, a) and not W.Above(a, b), "the other raised: wholly above, nothing left between")
    local lvl = b:GetFrameLevel()
    W.Raise(b)
    t:eq(b:GetFrameLevel(), lvl, "raised again while on top: nothing moves, the levels don't climb")
    -- Near the game's limit, the windows are packed down again, in the same order.
    W.SetBase(a, W.CEILING - 4)
    W.Raise(b)
    t:ok(W.Above(b, a), "past the ceiling: still wholly above")
    t:ok(select(2, W.Range(b)) < W.CEILING, "and packed back down (" .. tostring(select(2, W.Range(b))) .. ")")
    -- The strata: windows you open in one; the ones under the game's windows keep theirs.
    t:eq(W.StrataFor("HIGH"), W.STRATA, "a HIGH window (Flow Seller) moves to the windows' strata")
    t:eq(W.StrataFor("MEDIUM"), "MEDIUM", "Flow Tracker stays under the game's windows")
    t:eq(W.StrataFor("FULLSCREEN_DIALOG"), "FULLSCREEN_DIALOG", "a full-screen overlay keeps its own")
    t:eq(W.StrataFor("MEDIUM", "DIALOG"), "DIALOG", "asked for: that one")
    for _, f in ipairs(W.list) do
        local s = f:GetFrameStrata()
        if not W.KEEP[s] and s ~= W.STRATA then t:ok(false, "a Flow window out of the windows' strata: " .. tostring(f:GetName())) end
    end
    pairDone(a, b)
end)

ns:Register("test", "click: clicking a Flow window, or any row of it, brings it above the other", function(t)
    local W = ns.windows
    if InCombatLockdown() then return end
    local a, b = windowPair()
    a:Show(); b:Show()
    W.Raise(a)
    t:ok(W.Above(a, b), "the first on top")
    -- (The game's mouse-down, with the frames it says are under the mouse: a click
    -- starts there for a window and its rows alike, and a drag starts with one.)
    local ok, err = pcall(W.OnMouseDown, { b })
    t:ok(ok, "the click runs" .. (ok and "" or (": " .. tostring(err))))
    t:ok(W.Above(b, a), "a click on the window brings it up, whole")
    -- A click on a row (the mouse is over the row, not the window): the game's mouse-down.
    t:eq(W.WindowOf(a.rows[2].inner), a, "a row's child belongs to its window")
    t:eq(W.OnMouseDown({ a.rows[2].inner }), a, "a click on a row of it")
    t:ok(W.Above(a, b), "brings its window up, whole")
    t:eq(W.OnMouseDown({ UIParent }), nil, "a click on nothing of Flow's raises nothing")
    t:ok(W.Above(a, b), "and changes nothing")
    t:ok(W.ClickedNow(), "a click was just now")
    b:Show()   -- (open already: shown again by that click, as a row of Flow Quest Log does Flow Quest Line)
    t:ok(W.Above(b, a), "a window the click shows again, open already, comes up too")
    -- Shown when it was hidden: on top.
    a:Hide(); a:Show()
    t:ok(W.Above(a, b), "opened: on top, though the window set its own OnShow after its title bar")
    t:ok((a.opened or 0) > 0, "and its own OnShow still runs")
    pairDone(a, b)
end)

ns:Register("test", "click: Flow Quest Line opened from Flow Quest Log comes up above it", function(t)
    local W, QR, QL = ns.windows, ns.questReview, ns.questLine
    if InCombatLockdown() or not (QR and QL) then return end
    local logWas = QR._Frame() and QR._Frame():IsShown()
    local lineWas = QL._Frame() and QL._Frame():IsShown()
    local ok, err = pcall(QR.Show, QR)
    t:ok(ok, "Flow Quest Log opens" .. (ok and "" or (": " .. tostring(err))))
    local log = QR._Frame()
    t:ok(log and W.known[log], "Flow Quest Log is a Flow window")
    QL:Show(1182)
    local line = QL._Frame()
    t:ok(line and W.known[line], "Flow Quest Line is a Flow window")
    if log and line then
        -- Flow Quest Line is open already, under Flow Quest Log (it was clicked last).
        W.Raise(log)
        t:ok(W.Above(log, line), "Flow Quest Log clicked: on top")
        local row
        for _, b in ipairs(log.rows or {}) do if b:IsShown() and b.row and b.row.id then row = b; break end end
        if row then
            W.OnMouseDown({ row })   -- (the game's mouse-down on the row, then its click)
            local ok2, err2 = pcall(row:GetScript("OnClick"), row, "LeftButton")
            t:ok(ok2, "a quest's row clicked" .. (ok2 and "" or (": " .. tostring(err2))))
        else
            QL:Show(1182)   -- (no quests to click: opened the way a row does)
        end
        t:ok(line:IsShown() and W.Above(line, log), "Flow Quest Line comes up above Flow Quest Log, whole")
    end
    if not lineWas then QL:Hide() end
    if log and not logWas then log:Hide() end
end)
