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
            -- Its close X, made after the bar as every window's is, and a picture reaching up
            -- under it, made after the X at a level above it (Flow Quest Line's X, 0.35.823).
            f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
            f.close:SetPoint("TOPRIGHT", 2, 2)
            f.close:SetScript("OnClick", function() f:Hide() end)
            f.cover = CreateFrame("Frame", nil, f)
            f.cover:SetPoint("TOPLEFT", 0, -10); f.cover:SetPoint("TOPRIGHT", 0, -10); f.cover:SetHeight(50)
            f.cover:SetFrameLevel(f:GetFrameLevel() + 9)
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
-- No click just now (the tests run in one frame: a click one of them makes would otherwise
-- count for every window the next one shows).
local function noClick() ns.windows.clickAt = GetTime() - 60; ns.windows.clickedWin = nil end
local function pairDone(a, b) a:Hide(); b:Hide(); noClick() end

ns:Register("test", "windows: two Flow windows' parts never interleave, whichever is raised", function(t)
    -- "If one's on top of the other, all of its elements should be on top of the other."
    local W = ns.windows
    if InCombatLockdown() then return end
    noClick()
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
    t:eq(W.StrataFor("MEDIUM", nil, "FlowTracker"), "MEDIUM", "Flow Tracker stays under the game's windows")
    t:eq(W.StrataFor("FULLSCREEN_DIALOG"), "FULLSCREEN_DIALOG", "a full-screen overlay keeps its own")
    t:eq(W.StrataFor("MEDIUM", "DIALOG"), "DIALOG", "asked for: that one")
    -- MEDIUM is also "nobody set it": kept only for the windows named as under the game's on purpose.
    t:eq(W.StrataFor("MEDIUM", nil, "FlowDungeonWindow"), W.STRATA, "a window that set no strata joins the others")
    t:eq(W.StrataFor("MEDIUM"), W.STRATA, "one with no name too")
    t:eq(W.StrataFor("MEDIUM", "MEDIUM", "FlowSomething"), "MEDIUM", "MEDIUM asked for when it's registered: kept")
    t:eq(W.StrataFor("LOW", nil, "FlowSomething"), "LOW", "LOW is never by chance: kept")
    for _, f in ipairs(W.list) do
        local s = f:GetFrameStrata()
        if not W.KEEP[s] and s ~= W.STRATA then t:ok(false, "a Flow window out of the windows' strata: " .. tostring(f:GetName())) end
        if s == "MEDIUM" and not (W.UNDER[f:GetName() or ""] or W.asked[f] == "MEDIUM") then
            t:ok(false, "a Flow window at MEDIUM that isn't named in W.UNDER: " .. tostring(f:GetName()))
        end
    end
    pairDone(a, b)
end)

-- Review of pull request 74: "the map covered the quests window with no way to raise it." Flow Dungeon Quests
-- set no strata (so MEDIUM, which was kept), Flow Dungeon Map DIALOG: a click raises a window only among those
-- of its own strata. Neither sets one for this now: the windows' rule puts both in W.STRATA.
ns:Register("test", "click: Flow Dungeon Map and Flow Dungeon Quests are on one layer, and the one clicked comes in front", function(t)
    local W, DM, DW = ns.windows, ns.dungeonMap, ns.dungeonWindow
    if InCombatLockdown() or not (DM and DW) then return end
    noClick()
    local m0, q0 = DM._Frame(), DW._Frame()
    local mapWas, questsWas = m0 and m0:IsShown(), q0 and q0:IsShown()
    local okQ, errQ = pcall(DW.Show, DW)
    t:ok(okQ, "Flow Dungeon Quests opens" .. (okQ and "" or (": " .. tostring(errQ))))
    -- (ShowMap, not Show: with no run to show, Show opens the list of dungeons a moment later.)
    local okM, errM = true, nil
    if not mapWas then okM, errM = pcall(DM.ShowMap, DM, m0 and m0.dungeon or nil, nil) end
    t:ok(okM, "Flow Dungeon Map opens" .. (okM and "" or (": " .. tostring(errM))))
    local map, quests = DM._Frame(), DW._Frame()
    t:ok(map and W.known[map] and quests and W.known[quests], "both are Flow windows")
    if map and quests then
        t:eq(quests:GetFrameStrata(), map:GetFrameStrata(), "both on one strata")
        t:eq(quests:GetFrameStrata(), W.STRATA, "the one every Flow window you open lives in")
        if map:IsShown() and quests:IsShown() then
            W.OnMouseDown({ quests })
            t:ok(W.Above(quests, map), "Flow Dungeon Quests clicked: wholly in front of the map")
            W.OnMouseDown({ map })
            t:ok(W.Above(map, quests), "Flow Dungeon Map clicked: wholly in front of the quests")
        end
    end
    noClick()
    if map and not mapWas then map:Hide() end
    if quests and not questsWas then quests:Hide() end
end)

ns:Register("test", "click: clicking a Flow window, or any row of it, brings it above the other", function(t)
    local W = ns.windows
    if InCombatLockdown() then return end
    noClick()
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

ns:Register("test", "click: Flow Quest Line opened from Flow Quest Log comes up above it, and closes with it", function(t)
    local W, QR, QL = ns.windows, ns.questReview, ns.questLine
    if InCombatLockdown() or not (QR and QL) then return end
    noClick()
    local logWas = QR._Frame() and QR._Frame():IsShown()
    local lineWas = QL._Frame() and QL._Frame():IsShown() and QL._Frame().view and QL._Frame().view.quest
    local ok, err = pcall(QR.Show, QR)
    t:ok(ok, "Flow Quest Log opens" .. (ok and "" or (": " .. tostring(err))))
    local log = QR._Frame()
    t:ok(log and W.known[log], "Flow Quest Log is a Flow window")
    QL:Show(1182)
    local line = QL._Frame()
    t:ok(line and W.known[line], "Flow Quest Line is a Flow window")
    if log and line then
        -- 0.35.823: "The player clicks the log (it comes forward), then clicks another quest in it.
        -- Flow Quest Line updates its contents but stays behind the log."
        local row
        for _, b in ipairs(log.rows or {}) do if b:IsShown() and b.row and b.row.id then row = b; break end end
        local function click()
            if row then
                W.OnMouseDown({ row })   -- (the game's mouse-down on the row, then its click)
                local ok2, err2 = pcall(row:GetScript("OnClick"), row, "LeftButton")
                t:ok(ok2, "a quest's row clicked" .. (ok2 and "" or (": " .. tostring(err2))))
            else
                W.OnMouseDown({ log })   -- (no quests to click: a click in the log opens it the way a row does)
                QL:Show(1182)
            end
        end
        click()
        t:ok(line:IsShown() and W.Above(line, log), "opened from Flow Quest Log: above it, whole")
        t:eq(W.OpenerOf(line), log, "opened from Flow Quest Log")
        -- The log clicked: it comes forward. Another quest clicked in it: Flow Quest Line, open
        -- already, is refilled and comes in front again.
        W.OnMouseDown({ log })
        t:ok(W.Above(log, line), "Flow Quest Log clicked: in front")
        click()
        t:ok(W.Above(line, log), "another quest clicked in it: Flow Quest Line, refilled, comes in front")
        -- Its close X lies above everything else in it.
        local _, on, rest = W.BarParts(line)
        local top = line:GetFrameLevel()
        for _, c in ipairs(rest) do top = math.max(top, select(2, W.Range(c))) end
        local xs = 0
        for _, c in ipairs(on) do
            xs = xs + 1
            t:ok(W.Range(c) > top, "Flow Quest Line's title bar controls above its rows (" .. W.Range(c) .. " > " .. top .. ")")
        end
        t:ok(xs > 0, "Flow Quest Line's close X found on its title bar")
        -- Closing the log closes what was opened from it.
        log:Hide()
        t:ok(not line:IsShown(), "closing Flow Quest Log closes Flow Quest Line")
    end
    noClick()
    if lineWas then QL:Show(lineWas) else QL:Hide() end
    if logWas then pcall(QR.Show, QR) elseif log then log:Hide() end
end)

ns:Register("test", "click: a Flow window refilled by a click in another comes to the front, and closes with it", function(t)
    local W = ns.windows
    if InCombatLockdown() then return end
    noClick()
    local a, b = windowPair()
    a:Show(); b:Show()
    -- a is open already (Flow Quest Line); b is clicked (Flow Quest Log) and comes forward.
    W.OnMouseDown({ b.rows[1].inner })
    t:ok(W.Above(b, a), "the window clicked comes forward")
    a:Show()   -- (the click refills a: Flow Quest Log's row shows another quest in Flow Quest Line)
    t:ok(W.Above(a, b), "the window that click refills comes in front of it")
    t:eq(W.OpenerOf(a), b, "and was opened from the window clicked")
    -- The game raises the window clicked as the click ends; a frame later, what the click
    -- refilled comes up again.
    W.SetBase(b, select(2, W.Range(a)) + 2)
    t:ok(W.Above(b, a), "(the game raised the window clicked after the click)")
    W.Flush()
    t:ok(W.Above(a, b), "a frame later, the refilled window is in front again")
    -- Closing: the one it came from takes it along; on its own, it goes alone.
    b:Hide()
    t:ok(not a:IsShown(), "closing the window it was opened from closes it too")
    t:eq(W.OpenerOf(a), nil, "and forgets where it came from")
    a:Show(); b:Show()
    W.OnMouseDown({ b }); a:Show()
    a:Hide()
    t:ok(b:IsShown(), "closing the one opened leaves the one it came from")
    -- Shown again with no click (a refresh on a timer): nothing moves.
    if W.mouseEvent then
        a:Show(); W.clickAt = GetTime() - 60
        W.Raise(b)
        a:Show()
        t:ok(W.Above(b, a), "shown again with no click: it stays where it is")
    end
    pairDone(a, b)
end)

ns:Register("test", "click: a Flow window's close X lies above its own contents and closes it", function(t)
    local W = ns.windows
    if InCombatLockdown() then return end
    noClick()
    local a, b = windowPair()
    b:Hide()
    a:Hide(); a:Show()   -- (lifted as it opens)
    local bar, on = W.BarParts(a)
    t:ok(bar ~= nil, "its title bar is found")
    local found = false
    for _, c in ipairs(on) do if c == a.close then found = true end end
    t:ok(found, "the close X lies on the title bar")
    local _, coverHi = W.Range(a.cover)
    t:ok(a.close:GetFrameLevel() > coverHi, "the X above a picture reaching up under it ("
        .. a.close:GetFrameLevel() .. " > " .. coverHi .. ")")
    t:ok(bar and W.Range(bar) > coverHi, "the title bar too")
    t:ok(a.close:GetFrameLevel() > select(2, W.Range(bar)), "and the X above the bar")
    local ok, err = pcall(a.close:GetScript("OnClick"), a.close, "LeftButton")
    t:ok(ok, "the X clicked" .. (ok and "" or (": " .. tostring(err))))
    t:ok(not a:IsShown(), "closes the window")
    -- Every Flow window open now: what lies on its title bar is above the rest of it.
    for _, f in ipairs(W.list) do
        if f:IsShown() then
            local _, fon, frest = W.BarParts(f)
            local top = f:GetFrameLevel()
            for _, c in ipairs(frest) do top = math.max(top, select(2, W.Range(c))) end
            for _, c in ipairs(fon) do
                if W.Range(c) <= top then t:ok(false, "a title bar control under its window's contents: " .. tostring(f:GetName())) end
            end
        end
    end
    pairDone(a, b)
end)

-- 0.35.912: a window made look only (EnableMouse(false): clicks go through it to the game) stays look only
-- when its title bar makes it a Flow window: hooking OnMouseDown had turned the mouse on (Flow Boss Drops
-- failed "look only: it takes no clicks" on 0.35.910). One that takes clicks keeps them.
local lookOnlyWin
ns:Register("test", "windows: a look-only window stays look only once it's a Flow window", function(t)
    if not lookOnlyWin then
        lookOnlyWin = CreateFrame("Frame", nil, UIParent)
        lookOnlyWin:SetSize(100, 40); lookOnlyWin:SetAlpha(0)
        lookOnlyWin:EnableMouse(false)
        ns.theme:TitleBar(lookOnlyWin, "Flow Test Look")
        lookOnlyWin:Hide()
    end
    t:ok(ns.windows.known[lookOnlyWin] == true, "its title bar made it a Flow window")
    t:ok(not lookOnlyWin:IsMouseEnabled(), "it still takes no clicks")
    local a = windowPair()
    t:ok(a:IsMouseEnabled(), "a window that takes clicks still does")
    noClick()
end)
