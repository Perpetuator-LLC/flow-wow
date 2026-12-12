-- Self-tests for Flow Auctions as one window (0.35.920). Same harness as Modules/Tests.lua.
--
-- "On the Flow Auctioneer, the Summary, Sell, Buy, and the buttons at the very top go behind the bottom
-- frame until I click on the top frame. So it appears that you still have two separate frames there."
-- The bar (Summary, Sell, Buy and its buttons) was one Flow window and each list another, docked under it
-- and raised apart. Now the lists are pages made inside the bar's frame.

local _, ns = ...

-- Another Flow window, made the way every one is (a title bar, on UIParent), with a child above its own
-- level: made once, kept hidden and invisible between tests.
local other
local function otherWindow()
    if not other then
        other = CreateFrame("Frame", nil, UIParent)
        other:SetSize(200, 120); other:SetPoint("CENTER", 60, 0); other:SetAlpha(0)
        other:SetFrameStrata("DIALOG")
        other:EnableMouse(true)
        ns.theme:TitleBar(other, "Flow Test Other")
        other.row = CreateFrame("Frame", nil, other)
        other.row:SetAllPoints(); other.row:SetFrameLevel(other:GetFrameLevel() + 6)
        other:Hide()
    end
    return other
end
-- No click just now (the tests run in one frame: a click made here would count for the next window shown).
local function noClick() ns.windows.clickAt = GetTime() - 60; ns.windows.clickedWin = nil end

-- Every part of Flow Auctions a player sees on top: its three views' words, the bar's buttons, the page.
local function parts(hf, page)
    local out = {}
    for _, v in ipairs(ns.auctionHub.VIEWS) do out[#out + 1] = { "the '" .. v.label .. "' word", hf.tabs[v.key] } end
    out[#out + 1] = { "Post next", hf.postBar }
    out[#out + 1] = { "Buy next", hf.buyBar }
    out[#out + 1] = { "its title bar", hf.head }
    if page then out[#out + 1] = { "the page under the bar", page } end
    return out
end

ns:Register("test", "click: Flow Auctions is one window: its views, buttons and page come up together over another window", function(t)
    if InCombatLockdown() then return end
    local W, H, P, T = ns.windows, ns.auctionHub, ns.posting, ns.trader
    local putBack = H.Keep()
    noClick()
    local okS, err = pcall(H.Show, H, "sell")
    local hf, pf = H._Frame(), P._Frame()
    t:ok(okS and hf and pf and pf:IsShown(), "Flow Auctions opens on Sell" .. (okS and "" or (": " .. tostring(err))))
    if not (hf and pf) then putBack() return end
    -- One window: only the bar's frame is a Flow window; the pages are made inside it.
    t:ok(W.known[hf] and hf:IsToplevel(), "Flow Auctions' frame is the Flow window")
    t:ok(pf:GetParent() == hf and not W.known[pf] and not pf:IsToplevel(), "the Sell page is part of it, not a window of its own")
    t:eq(W.WindowOf(pf.rows[1]), hf, "a click on a Sell row belongs to Flow Auctions")
    local _, rel, relPoint, _, y = pf:GetPoint(1)
    t:ok(rel == hf and relPoint == "TOPLEFT" and (y or 0) <= -H.BAR_H, "the page lies inside the window, under the bar: it covers none of the tabs")
    for _, v in ipairs(H.VIEWS) do
        t:ok(hf.tabs[v.key]:GetFrameLevel() > hf:GetFrameLevel(), "the '" .. v.label .. "' word is above the window's ground")
    end
    t:ok(hf:GetHeight() >= H.BAR_H + pf:GetHeight() - 1, "the window's rect holds the bar and the page (it's clamped and dragged whole)")
    -- Another Flow window comes up over it, then a click on the Sell page brings all of Flow Auctions back up.
    local o = otherWindow()
    o:Show()
    t:ok(W.Above(o, hf), "another window shown after it is above it")
    W.OnMouseDown({ pf.rows[1] })
    noClick()
    t:ok(W.Above(hf, o), "a click on the Sell page brings the whole of Flow Auctions above it")
    for _, p in ipairs(parts(hf, pf)) do
        t:ok(p[2] and W.Above(p[2], o), p[1] .. " is above the other window, not behind it")
    end
    -- Each view's word, clicked the way a click would (the window was raised by the click's mouse-down).
    for _, v in ipairs(H.VIEWS) do
        o:Show(); W.Raise(o)
        local tb = hf.tabs[v.key]
        W.OnMouseDown({ tb })
        local okC, errC = pcall(function() tb:GetScript("OnClick")(tb) end)
        noClick()
        t:ok(okC and H.view == v.key, "the '" .. v.label .. "' word switches to it" .. (okC and "" or (": " .. tostring(errC))))
        local page = (v.key == "sell" and P._Frame()) or (v.key == "buy" and T._Frame()) or nil
        if page then
            t:ok(page:GetParent() == hf and not W.known[page] and page:IsShown(), v.label .. ": its page is part of Flow Auctions and shows")
        end
        t:ok(W.Above(hf, o), v.label .. ": all of Flow Auctions is above the other window")
        for _, p in ipairs(parts(hf, page)) do
            t:ok(p[2] and W.Above(p[2], o), v.label .. ": " .. p[1] .. " stays above it")
        end
    end
    -- Opened by itself, a list opens Flow Auctions on its view: never a window of its own.
    pcall(H.Hide, H)
    pcall(P.Open, P)
    t:ok(H.IsOpen() and H.view == "sell", "/flow auctions show opens Flow Auctions on Sell")
    if ns.db.trader then
        pcall(T.Show, T)
        t:ok(H.IsOpen() and H.view == "buy", "/flow trader show opens it on Buy")
        local tf = T._Frame()
        t:ok(tf and tf:GetParent() == hf and not W.known[tf], "the Buy page is part of it too")
    end
    o:Hide()
    noClick()
    putBack()
end)

-- The rule behind it, for every Flow window: one window is never a part of another. A Flow window inside
-- another is raised apart from it, and its parts go behind or over the other's (the report above).
ns:Register("test", "windows: no Flow window is made inside another Flow window", function(t)
    local W = ns.windows
    local inside = {}
    for _, f in ipairs(W.list) do
        local parent = f.GetParent and f:GetParent()
        local outer = parent and W.WindowOf(parent)
        if outer then inside[#inside + 1] = tostring(f:GetName() or "a window") .. " in " .. tostring(outer:GetName() or "a window") end
    end
    t:eq(#inside, 0, "every Flow window stands on its own: " .. table.concat(inside, ", "))
end)
