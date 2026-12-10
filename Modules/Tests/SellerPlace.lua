-- Self-tests for where Flow Seller stands at a vendor (V.Place in Modules/Items/Vendor.lua, 0.35.863):
-- "The Flow Seller buttons look like they moved down to the bottom of the vendor; they're supposed to be
-- at the top. At the bottom they now cover the tab." On top by default, under it as a setting; either way
-- clear of the window's tabs (the game's and Flow's) and in the window's scale.
-- Same harness as Modules/Tests.lua. The window they make is their own, invisible, hidden again after.

local _, ns = ...

-- A vendor window of our own: two tabs hanging under it, named as the game names the vendor's
-- (MerchantFrameTab1, MerchantFrameTab2), and a Flow tab standing on its top. Made once.
local probe
local function sellerProbe()
    if not probe then
        local win = CreateFrame("Frame", nil, UIParent)
        win:SetSize(336, 440)
        win:SetAlpha(0)
        local tabs = {}
        for i = 1, 2 do
            local tab = CreateFrame("Button", "FlowTestSellerWindowTab" .. i, win)
            tab:SetSize(90, 32)
            tab:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 10 + (i - 1) * 92, 8)   -- (8 into the window, 24 under it)
            tabs[i] = tab
        end
        local flowTab = CreateFrame("Button", nil, win)
        flowTab:SetSize(100, 22)
        local seller = CreateFrame("Frame", nil, UIParent)
        seller:SetSize(400, ns.theme.TITLE_H)
        seller:SetAlpha(0)
        probe = { win = win, tabs = tabs, flowTab = flowTab, seller = seller }
        win:Hide(); seller:Hide()
    end
    return probe
end

local function at(win, y)
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, y)
end

-- In screen pixels: do two rectangles ({ l, b, r, t }) overlap (by more than half a pixel)?
local function overlap(a, b)
    return a.l < b.r - 0.5 and b.l < a.r - 0.5 and a.b < b.t - 0.5 and b.b < a.t - 0.5
end
local function screenRect(fr)
    local l, b, r, t = ns.vendor._RectIn(fr, 1)
    return l and { l = l, b = b, r = r, t = t } or nil
end
-- The window's tabs (V.TabsOf, in its scale) in screen pixels.
local function tabRects(win)
    local ws = win:GetEffectiveScale()
    local out = {}
    for _, x in ipairs((ns.vendor.TabsOf(win))) do
        out[#out + 1] = { l = x.l * ws, b = x.b * ws, r = x.r * ws, t = x.t * ws, name = x.name }
    end
    return out
end

ns:Register("test", "Flow Seller: on top of the vendor window by default, under it as a setting, beside it with no room; clear of every tab (0.35.863)", function(t)
    local V = ns.vendor
    if not (V and V.SpotFor and V.Place and V.TabsOf and V._RectIn) then t:ok(false, "the helpers are there") return end
    local G = V.GAP
    -- Pure: where it goes, from the window (top 900, bottom 460), the screen 1200 high, the Seller 24 high.
    local spot, y = V.SpotFor("top", 900, 460, nil, nil, 1200, 24)
    t:ok(spot == "top" and y == G, "the default: its bottom on the window's top")
    spot, y = V.SpotFor("top", 900, 460, 922, nil, 1200, 24)
    t:ok(spot == "top" and 900 + y == 922 + G, "a tab standing on the window's top: above that tab")
    spot, y = V.SpotFor("top", 1100, 660, nil, nil, 1200, 400)
    t:ok(spot == "beside" and y == 0, "open and too tall for the room above: beside the window, tops level")
    spot = V.SpotFor("top", 1100, 660, nil, nil, 1200, 90)
    t:ok(spot == "top", "folded, there's room above")
    spot, y = V.SpotFor("under", 900, 460, nil, 436, 1200, 24)
    t:ok(spot == "under" and 460 + y == 436 - G, "under: below the vendor's tabs, not on them")
    spot = V.SpotFor("under", 900, 100, nil, 76, 1200, 400)
    t:ok(spot == "beside", "under with no room below: beside")
    spot, y = V.SpotFor("top", 1250, 800, nil, nil, 1200, 400)
    t:ok(spot == "beside" and 1250 + y <= 1200, "a window above the screen's top: beside, still on the screen")
    t:eq(V.SpotWords("top", "top"), "on top of the vendor window", "said in the log")
    t:ok(V.SpotWords("beside", "under"):find("no room under", 1, true) ~= nil, "beside says why")

    if InCombatLockdown() then t:ok(true, "(in a fight: the frames part waits)") return end
    local GB = ns.gameButtons
    local p = sellerProbe()
    local ok, err = pcall(function()
        p.win:Show(); p.seller:Show()
        if GB and GB.PlaceTab then GB.PlaceTab(p.flowTab, p.win, { side = "LEFT", x = 60 }) end
        p.flowTab:Show()
        for _, scale in ipairs({ 0.8, 1.3 }) do
            p.win:SetScale(scale)
            at(p.win, -300 / scale)
            if GB and GB.Replace then GB.Replace(p.flowTab) end
            for _, want in ipairs({ "top", "under" }) do
                p.seller:SetHeight(ns.theme.TITLE_H)
                local s = V.Place(p.seller, p.win, want)
                local tag = string.format(" (%s, window scale %.1f)", want, scale)
                t:eq(s, want, "it stands where it's set to" .. tag)
                t:near(p.seller:GetEffectiveScale(), p.win:GetEffectiveScale(), 0.001, "in the window's scale" .. tag)
                local r = screenRect(p.seller)
                local wt, wb = p.win:GetTop() * p.win:GetEffectiveScale(), p.win:GetBottom() * p.win:GetEffectiveScale()
                if want == "top" then
                    t:ok(r and r.t >= wt - 0.5 and r.b >= wt - 0.5, "its top (and bottom) at or above the window's top" .. tag)
                else
                    t:ok(r and r.t <= wb + 0.5, "under the window's bottom" .. tag)
                end
                local tabs = tabRects(p.win)
                t:ok(#tabs >= 2, "the window's tabs are found: " .. #tabs .. tag)
                for _, tr in ipairs(tabs) do
                    t:ok(r and not overlap(r, tr), "it doesn't cover " .. tostring(tr.name) .. tag)
                end
            end
        end
        -- Open in full near the screen's top: no room above, so beside the window, clear of it.
        p.win:SetScale(1)
        at(p.win, -60)
        p.seller:SetHeight(400)
        t:eq(V.Place(p.seller, p.win, "top"), "beside", "open with no room above: beside")
        local r, w = screenRect(p.seller), screenRect(p.win)
        t:ok(r and w and not overlap(r, w), "beside, it doesn't cover the window")
    end)
    t:ok(ok, "placed on a window of our own" .. (ok and "" or (": " .. tostring(err))))
    p.win:SetScale(1); p.win:Hide(); p.seller:Hide(); p.flowTab:Hide()

    -- At a vendor now: the real Seller by the real vendor window.
    local panel = V.AtVendor() and V:Panel()
    if panel and panel:IsShown() and MerchantFrame and MerchantFrame:IsShown() then
        local r = screenRect(panel)
        if panel.spot == "top" then
            t:ok(r and r.t >= MerchantFrame:GetTop() * MerchantFrame:GetEffectiveScale() - 0.5, "at this vendor: Flow Seller on top of the vendor window")
        end
        for _, tr in ipairs(tabRects(MerchantFrame)) do
            t:ok(r and not overlap(r, tr), "at this vendor: Flow Seller doesn't cover " .. tostring(tr.name))
        end
    end
end)

ns:Register("test", "click: Flow Seller's title bar, Auto-sell, Auto-cleanup and Close; its place is a tick under Loot and selling (0.35.863)", function(t)
    local V = ns.vendor
    if not V then t:ok(false, "the Seller is there") return end
    if InCombatLockdown() then t:ok(true, "(in a fight: waits)") return end
    local f = V:Panel()
    local was = { collapsed = V.visitCollapsed, autoAll = ns.db.sell.autoAll, autoCleanup = ns.db.sell.autoCleanup, place = ns.db.sell.place }
    local print = ns.Print
    ns.Print = function() end   -- (Flow's own: the clicks say what they did in chat)
    local ok, err = pcall(function()
        f.collapsed = true
        f.head:GetScript("OnClick")(f.head)
        t:eq(V.visitCollapsed, false, "a click on the folded title bar opens it")
        f.collapsed = false
        f.head:GetScript("OnClick")(f.head)
        t:eq(V.visitCollapsed, true, "and on the open one folds it")
        V.visitCollapsed = nil
        f.close:GetScript("OnClick")(f.close)
        t:eq(V.visitCollapsed, true, "Close folds it")
        f.auto:SetChecked(was.autoAll ~= true)
        f.auto:GetScript("OnClick")(f.auto)
        t:eq(ns.db.sell.autoAll, was.autoAll ~= true, "the Auto-sell tick sets auto-sell")
        f.clean:SetChecked(was.autoCleanup == false)
        f.clean:GetScript("OnClick")(f.clean)
        t:eq(ns.db.sell.autoCleanup, was.autoCleanup == false, "the Auto-cleanup tick sets it")
        -- The place: a tick in Flow Settings, Loot and selling, filed under Bags, Vendors and Bank.
        local def
        for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == "Flow Seller under the vendor window" then def = d end end
        t:ok(def ~= nil, "Flow Settings has the tick")
        if def then
            t:eq(def.group, "loot", "under Loot and selling")
            t:eq(ns.settings.PlaceOf(def, "subject"), "bags", "filed by subject under Bags, Vendors and Bank")
            ns.db.sell.place = nil
            t:ok(not def.get() and V.PlaceSetting() == "top", "unticked by default: on top")
            def.set(true)
            t:ok(def.get() and V.PlaceSetting() == "under", "ticked: under")
            def.set(false)
            t:ok(ns.db.sell.place == nil and V.PlaceSetting() == "top", "unticked again: on top")
        end
    end)
    ns.Print = print
    V.visitCollapsed = was.collapsed
    ns.db.sell.autoAll, ns.db.sell.autoCleanup, ns.db.sell.place = was.autoAll, was.autoCleanup, was.place
    f.auto:SetChecked(ns.db.sell.autoAll == true)
    f.clean:SetChecked(ns.db.sell.autoCleanup ~= false)
    if V.AtVendor() then V:Refresh() end
    t:ok(ok, "the clicks run" .. (ok and "" or (": " .. tostring(err))))
end)
