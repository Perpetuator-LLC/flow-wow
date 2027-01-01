-- Self-tests for where Flow's tabs stand on the game's windows (GB.PlaceTab in Modules/GameButtons.lua,
-- 0.35.834): "I think all Flow tabs are going to look better if we just move them up a little bit. Then
-- there isn't in front or behind on z-index: it's just aligned with the top of the WoW native window."
-- 0.35.849: "they're far too high, they float above the windows": the bottom on the window frame's own
-- top, touching it, not on art standing out of it (a piece of the window whose rectangle reaches 16 above the frame,
-- clear where it stands out).
-- Same harness as Modules/Tests.lua. The window they make is their own, invisible, hidden again after;
-- the views a click opens are closed again.

local _, ns = ...

-- A window of our own with a tab on it and art that can stand out of its top. Made once (0.35.834).
local probe
local function tabProbe()
    if not probe then
        local win = CreateFrame("Frame", nil, UIParent)
        win:SetSize(300, 200)
        win:SetAlpha(0)
        win:SetFrameStrata("HIGH")
        -- A border corner standing out of the top (clear where it stands out), and a texture doing the same.
        local art = CreateFrame("Frame", nil, win)
        art:SetSize(30, 30)
        local tex = win:CreateTexture(nil, "ARTWORK")
        tex:SetSize(20, 20)
        tex:SetColorTexture(1, 1, 1, 1)
        local tab = CreateFrame("Button", nil, win)
        tab:SetSize(100, 22)
        local other = CreateFrame("Frame", nil, win)
        other:SetSize(40, 22)
        probe = { win = win, art = art, tex = tex, tab = tab, other = other }
        win:Hide()
    end
    return probe
end

local function at(win, y)
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, y)
end

-- The gap between a tab's bottom and its window's border (the frame's top and GB.LIP, 0.35.899), in screen
-- pixels (each in its own effective scale).
local function gapOf(tab, win)
    local b, t = tab:GetBottom(), win:GetTop()
    if not (b and t) then return nil end
    return b * tab:GetEffectiveScale() - (t + ns.gameButtons.LIP) * win:GetEffectiveScale()
end

ns:Register("test", "game tabs: a tab's bottom touches its window's top edge, art standing out of it isn't counted; no room above, it drops inside (0.35.849)", function(t)
    local GB = ns.gameButtons
    if not (GB and GB.TabY and GB.ArtAbove and GB.Measure and GB.PlaceTab) then t:ok(false, "the helpers are there") return end
    -- Pure: where its bottom goes, from the window's top.
    local y, inside = GB.TabY(500, 1200, 22)
    t:ok(y == GB.LIP and not inside, "a window with room above: its bottom on the window's border, GB.LIP above the frame")
    y, inside = GB.TabY(1190, 1200, 22)
    t:ok(inside and 1190 + y + 22 == 1190 - GB.INSIDE, "no room above it on the screen: inside, its top just under the window's")
    y, inside = GB.TabY(1210, 1200, 22)
    t:ok(inside and 1210 + y + 22 <= 1200, "a window above the screen's top: the tab's top on the screen still")
    y, inside = GB.TabY(1200 - 22 - GB.LIP, 1200, 22)
    t:ok(y == GB.LIP and not inside, "just room enough: on top")
    t:eq(select(1, GB.TabY(nil, 1200, 22)), GB.LIP, "a window not laid out yet: no error")
    t:eq(GB.PlaceWords({ y = 0 }), ", on its top edge", "/flow buttons says where it stands")
    t:eq(GB.PlaceWords({ y = -24, inside = true }), ", inside its top (no room above it on the screen)", "or that it dropped inside")
    t:eq(GB.PlaceWords(nil), "", "a tab not placed yet: nothing")
    t:eq(GB.PlaceWords({ y = 0 }, { bottom = 812.2, top = 812, gap = 0.2 }),
        ", on its top edge (its bottom 812, the window's border 812: touching)", "the diagnostics: its bottom and the window's border")
    t:eq(GB.PlaceWords({ y = 0 }, { bottom = 828, top = 812, gap = 16, art = 16, artName = "Corner" }),
        ", on its top edge (its bottom 828, the window's border 812: +16); art over it 16 above the window, not counted: Corner",
        "a gap, and the art over it, said")

    if InCombatLockdown() then t:ok(true, "(in a fight: the frames part waits)") return end
    local p = tabProbe()
    local ok, err = pcall(function()
        p.win:SetScale(1)
        p.tab:SetScale(1)
        at(p.win, -400)
        p.win:Show()
        local top = p.win:GetTop()
        -- A corner at the right end, laid out 16 above the frame over the tab's columns (as the game's
        -- metal border's are), and a texture 5 above.
        p.art:ClearAllPoints(); p.art:SetPoint("TOPRIGHT", p.win, "TOPRIGHT", -20, 16); p.art:Show()
        p.tex:ClearAllPoints(); p.tex:SetPoint("TOPRIGHT", p.win, "TOPRIGHT", -60, 5); p.tex:Show()
        GB.PlaceTab(p.tab, p.win, { x = -40, lift = true, above = true })
        t:ok(p.tab.flowTab and p.tab.tabPlace, "the tab is marked and its place kept")
        t:near(p.tab:GetBottom(), top + GB.LIP, 0.5, "the tab's bottom on the border, GB.LIP above the frame's top, not on the corner's rectangle 16 above")
        t:near(gapOf(p.tab, p.win), 0, 0.5, "touching: no gap")
        t:ok(not p.tab.tabPlace.inside, "standing outside")
        t:eq(p.tab:GetFrameStrata(), "HIGH", "standing outside: in the window's own strata (nothing to stack)")
        -- The art is still seen, for the diagnostics.
        local art, name = GB.ArtAbove(p.win)
        t:near(art, top + 16, 0.5, "the diagnostics see the art standing out of the frame")
        t:ok(type(name) == "string", "and name it")
        local m = GB.Measure(p.tab)
        -- (GB.Measure counts in the window's effective scale, as the diagnostics print it: 16 of the window's
        -- own units are 16 x that. The test took them as equal and failed at any UI scale but 1, 0.35.859.)
        local ws = p.win:GetEffectiveScale() or 1
        t:ok(m and math.abs(m.gap) < 0.5, "GB.Measure: touching")
        t:near(m and m.art or -1, 16 * ws, 0.5, "GB.Measure: the art over it 16 of the window's units above")
        -- Two UI scales: the window and its tab scaled together (what the UI scale does), and a tab of
        -- another scale than its window's.
        for _, s in ipairs({ { 0.7, 1 }, { 1.3, 1 }, { 0.7, 1.5 } }) do
            p.win:SetScale(s[1]); p.tab:SetScale(s[2])
            GB.Replace(p.tab)
            t:near(gapOf(p.tab, p.win), 0, 0.5, string.format("window scale %.1f, tab scale %.1f: still touching", s[1], s[2]))
        end
        p.win:SetScale(1); p.tab:SetScale(1)
        p.art:Hide(); p.tex:Hide()
        -- A piece wholly above the window (someone else's tab), or far up (a menu): not even art of it.
        p.art:ClearAllPoints(); p.art:SetPoint("BOTTOMRIGHT", p.win, "TOPRIGHT", -20, 0); p.art:Show()
        t:near(GB.ArtAbove(p.win), top, 0.5, "a piece standing wholly on top of the window isn't its art")
        p.art:SetHeight(80); p.art:ClearAllPoints(); p.art:SetPoint("TOPRIGHT", p.win, "TOPRIGHT", -20, 50)
        t:near(GB.ArtAbove(p.win), top, 0.5, "nor one reaching more than " .. GB.REACH .. " above it")
        p.art:SetHeight(30); p.art:Hide()
        -- A Flow tab doesn't count as the window's art.
        p.other.flowTab = true
        p.other:ClearAllPoints(); p.other:SetPoint("TOPRIGHT", p.win, "TOPRIGHT", -40, 10)
        t:near(GB.ArtAbove(p.win), top, 0.5, "a Flow tab crossing the top isn't the window's art")
        -- At the top of the screen: inside, still on the screen, a strata up (above = true).
        at(p.win, -5)
        GB.Replace(p.tab)
        local sTop = UIParent:GetTop()
        t:ok(p.tab.tabPlace.inside, "the window 5 under the screen's top: no room for the tab, it drops inside")
        t:ok(p.tab:GetTop() <= sTop + 0.5, "and stays on the screen")
        t:near(p.tab:GetTop(), p.win:GetTop() - GB.INSIDE, 0.5, "its top just under the window's")
        t:eq(p.tab:GetFrameStrata(), GB.Above("HIGH"), "inside, over the window again: a strata up for a window that asks for it")
        p.win:SetScale(1.3)
        GB.Replace(p.tab)
        t:ok(p.tab.tabPlace.inside and p.tab:GetTop() * p.tab:GetEffectiveScale() <= sTop * UIParent:GetEffectiveScale() + 0.5,
            "a bigger scale, still no room: inside and on the screen")
        p.win:SetScale(1)
        at(p.win, 10)
        GB.Replace(p.tab)
        t:ok(p.tab:GetTop() <= sTop + 0.5, "a window pushed above the screen's top: the tab still on the screen")
        at(p.win, -400)
        GB.Replace(p.tab)
        t:ok(not p.tab.tabPlace.inside and p.tab:GetFrameStrata() == "HIGH", "room again: back on top, in the window's strata")
        t:near(gapOf(p.tab, p.win), 0, 0.5, "and touching again")
        -- Beside another tab: bottoms level.
        GB.PlaceTab(p.other, p.win, { beside = function() return p.tab end })
        t:near(p.other:GetBottom(), p.tab:GetBottom(), 0.5, "a row beside a tab: its bottom level with the tab's")
        t:near(p.other:GetRight(), p.tab:GetLeft() - 6, 0.5, "to its left")
    end)
    t:ok(ok, "the frames part ran: " .. tostring(err or ""))
    p.win:SetScale(1); p.tab:SetScale(1)
    p.win:Hide()
end)

-- 0.35.899: "they're still off by like 3 or 4 pixels. They're just a little low": the game's metal border
-- stands about 3 of the window's units above its frame, so the tab's bottom goes there, at any scale.
ns:Register("test", "game tabs: a tab stands 3 of its window's units above the frame's top, on the border, at the player's UI scale too (0.35.899)", function(t)
    local GB = ns.gameButtons
    if not (GB and GB.TabY and GB.Replace) then t:ok(false, "the helpers are there") return end
    t:eq(GB.LIP, 3, "the border's outer line: 3 of the window's units above its frame")
    t:eq(select(1, GB.TabY(500, 1200, 22)), 3, "room above: the tab's bottom 3 above the window's top")
    t:ok(select(2, GB.TabY(1200 - 22 - 2, 1200, 22)), "2 short of room for the tab and the lip: it drops inside")
    if InCombatLockdown() then t:ok(true, "(in a fight: the frames part waits)") return end
    local p = tabProbe()
    local ok, err = pcall(function()
        at(p.win, -400)
        p.win:Show()
        p.art:Hide(); p.tex:Hide()
        p.tab:SetScale(1)
        GB.PlaceTab(p.tab, p.win, { x = -40, lift = true })
        -- 0.64 is the player's UIParent scale on a 4K screen (the diagnostics' "--- screen"); the window's
        -- scale multiplies it, as the UI scale does.
        for _, s in ipairs({ 0.64, 1, 1.25 }) do
            p.win:SetScale(s)
            GB.Replace(p.tab)
            local ws = p.win:GetEffectiveScale()
            local up = p.tab:GetBottom() * p.tab:GetEffectiveScale() - p.win:GetTop() * ws
            t:near(up, 3 * ws, 0.05, string.format("window scale %.2f: its bottom 3 window units (%.2f on the screen) above the frame", s, 3 * ws))
            t:ok(not p.tab.tabPlace.inside, string.format("window scale %.2f: standing on top", s))
            local m = GB.Measure(p.tab)
            t:ok(m and math.abs(m.gap) < 0.05, string.format("window scale %.2f: /flow buttons says touching the border", s))
        end
    end)
    t:ok(ok, "the frames part ran: " .. tostring(err or ""))
    p.win:SetScale(1); p.tab:SetScale(1)
    p.win:Hide()
end)

ns:Register("test", "game tabs: every Flow tab on a game window touches its top edge, at two scales (0.35.849)", function(t)
    local GB = ns.gameButtons
    if not (GB and GB.Placed and GB.Measure) then t:ok(false, "the helpers are there") return end
    local built, waiting = 0, 0
    for _, e in ipairs(GB.List()) do
        local b = GB._Buttons()[e.key]
        if b then
            built = built + 1
            t:ok(b.tabPlace ~= nil and b.tabPlace.lift, e.def.label .. " (" .. e.key .. ") is placed by GB.PlaceTab")
        else waiting = waiting + 1 end
    end
    t:ok(true, string.format("(%d tab(s) built, %d whose window isn't loaded)", built, waiting))
    local checked, measured = 0, 0
    local fight = InCombatLockdown()
    for _, tab in ipairs(GB.Placed()) do
        local p = tab.tabPlace
        local point, rel, relPoint, _, y = tab:GetPoint(1)
        local beside = p.beside and p.beside()
        local name = tostring(tab:GetName() or "a Flow tab")
        checked = checked + 1
        if beside then
            t:ok(rel == beside and point == "BOTTOMRIGHT" and relPoint == "BOTTOMLEFT" and math.abs(y or 0) < 0.01,
                name .. ": beside its tab, bottoms level")
        else
            t:ok(rel == p.win and tostring(point):find("^BOTTOM") and tostring(relPoint):find("^TOP"),
                name .. ": its bottom on its window's top")
            local lip = GB.LIP * (p.win:GetEffectiveScale() or 1) / (tab:GetEffectiveScale() or 1)
            t:ok(p.inside or math.abs((y or 0) - lip) < 0.01, name .. ": on the border itself, not above it or into it (" .. tostring(y) .. ")")
            if not fight and not p.inside and GB.Measure(tab) then
                -- Measured, and again at two scales of its own (Flow's frame: the window isn't touched).
                local own = tab:GetScale()
                for _, s in ipairs({ own, 0.75, 1.4 }) do
                    tab:SetScale(s)
                    GB.Replace(tab)
                    local m = GB.Measure(tab)
                    if m and not p.inside then
                        t:near(m.gap, 0, 0.5, string.format("%s: its bottom touches its window's top at scale %.2f", name, s))
                    end
                end
                tab:SetScale(own)
                GB.Replace(tab)
                measured = measured + 1
                if p.win:IsVisible() and tab:IsVisible() then
                    t:eq(tab:GetFrameStrata(), p.win:GetFrameStrata(), name .. ": in the window's strata (it covers nothing of it)")
                end
            end
        end
    end
    t:ok(checked >= built, string.format("(%d tab(s) checked, %d measured)", checked, measured))
end)

ns:Register("test", "click: every Flow tab on a game window still opens its view, and closes it (0.35.834)", function(t)
    local GB = ns.gameButtons
    if InCombatLockdown() then t:ok(true, "(in a fight: Flow's views wait)") return end
    local function opened(isOpen)
        local ok, v = pcall(isOpen)
        return ok and v and true or false
    end
    local said = ns.Print
    ns.Print = function() end   -- (some say what they did: not in the test's chat)
    local clicked = 0
    -- (26.53.143) "Only this quest" is off while a test runs (OQ.On), unless the test is about it: with a quest's text open
    -- its tab could never say it was on. What it changes of the route is put back after every test (testAside).
    ns.onlyQuest.testing = true
    for _, e in ipairs(GB.List()) do
        local b = GB._Buttons()[e.key]
        if b then
            local isOpen = e.def.isOpen
            local before = isOpen and opened(isOpen)
            local okC, err = pcall(b:GetScript("OnClick"), b, "LeftButton")
            t:ok(okC, e.def.label .. ": the click runs: " .. tostring(err or ""))
            -- (0.35.925) A view that lists what its game window shows (needsWindow: Flow Batch, the
            -- open profession's recipes) rightly stays shut with that window closed, and then its tab
            -- can't be clicked anyway. Its tab was there because a profession window had been opened
            -- earlier in the session (11 Dec, linked professions), and the test failed at the reload.
            if isOpen and e.def.needsWindow and not (b.IsVisible and b:IsVisible()) then
                t:ok(true, e.def.label .. ": its window is closed, so its view can't open now")
                isOpen = nil
            end
            if isOpen then
                t:ok(opened(isOpen) ~= before, e.def.label .. ": the click " .. (before and "closes" or "opens") .. " its view")
            end
            pcall(b:GetScript("OnClick"), b, "LeftButton")   -- (and back as it was)
            if isOpen then t:eq(opened(isOpen), before, e.def.label .. ": a second click puts it back") end
            clicked = clicked + 1
        end
    end
    ns.Print, ns.onlyQuest.testing = said, nil
    t:ok(true, "(" .. clicked .. " tab(s) clicked)")
end)

-- 0.35.913: a piece of a game window that answers with values the game hides (secrets) is passed over,
-- not measured: maths on a secret is blocked and logged as taint from Flow, even in a pcall
-- (taint.log on 0.35.910: "GameButtons.lua:179 look()", from the tab tests' measuring). The window and
-- its pieces are made up here; ns.api.Safe (Flow's own) stands in for the game's secret check.
ns:Register("test", "taint: a game window's art with values the game hides isn't measured (0.35.913)", function(t)
    local GB = ns.gameButtons
    if not (GB and GB.Plain and GB.ArtAbove) then t:ok(false, "the helpers are there") return end
    local HIDDEN = 98765.25
    local function piece(l, b, w, h)
        return { IsShown = function() return true end, GetRect = function() return l, b, w, h end,
            GetName = function() return "piece" end }
    end
    local regions = {}
    local win = { GetTop = function() return 100 end, GetEffectiveScale = function() return 1 end,
        GetRegions = function() return unpack(regions) end, GetChildren = function() end }
    local A = ns.api
    local safe = A.Safe
    A.Safe = function(v) if v == HIDDEN then return nil end return v end
    local ok, err = pcall(function()
        t:ok(GB.Plain(1, nil, 2), "plain values (nil too): fine")
        t:ok(not GB.Plain(1, HIDDEN), "one hidden value: not")
        regions = { piece(10, HIDDEN, 20, 30) }
        t:eq((GB.ArtAbove(win)), 100, "a piece with a hidden bottom: passed over, the window's own top")
        regions = { piece(10, 95, 20, 10), piece(10, HIDDEN, 20, 30) }
        t:eq((GB.ArtAbove(win)), 105, "a plain piece beside it is still measured")
        win.GetTop = function() return HIDDEN end
        t:eq(GB.ArtAbove(win), nil, "a window whose own top is hidden: not laid out, as far as Flow knows")
    end)
    A.Safe = safe
    t:ok(ok, "no error: " .. tostring(err))
end)

-- 26.51.16: "When I open up the professions, I don't see an icon next to the flow professions or the flow
-- batch tabs. It'd be nice to have an icon next to those." Every tab is registered with its view's own
-- icon (the one on that view's title bar), and the game draws each one. The tab drawn here is the test's
-- own, hidden; the tabs already on the game's windows are read as they are.
local iconProbe
ns:Register("test", "game tabs: every Flow tab has its view's icon, and it draws (26.51.16)", function(t)
    local GB = ns.gameButtons
    if not (GB and GB.IconOf and GB.AddIcon) then t:ok(false, "the helpers are there") return end
    t:eq(GB.IconOf({}), ns.theme.LOGO, "a tab registered without one: Flow's logo")
    t:eq(GB.IconOf({ icon = "" }), ns.theme.LOGO, "nor with an empty one")
    local yes, no = function() return true end, function() return false end
    local GAME = "Interface\\Icons\\INV_Test_Icon"
    t:eq(GB.IconOf({ icon = GAME }, yes), GAME, "its own when it has one")
    t:eq(GB.IconOf({ icon = GAME }, no), ns.theme.LOGO, "one this client hasn't got: Flow's logo, not an empty square")
    t:eq(GB.IconOf({ icon = GAME }, function() return nil end), GAME, "the game can't say: its own")
    t:eq(GB.IconOf({ icon = "Interface\\AddOns\\Flow\\X" }, no), "Interface\\AddOns\\Flow\\X",
        "a picture Flow brings isn't asked about (it may have no file number)")
    local has = ns.infoBar and ns.infoBar.GameHasIcon
    -- A view's title bar and its tab share one icon.
    local same = {
        professions = ns.professions.ICON, batch = ns.craftBatch.ICON, talents = ns.talents.ICON,
        spellbook = ns.bind.ICON, character = ns.advisor.ICON,
    }
    for key, icon in pairs(same) do
        local def = ns:Get("gameButton", key)
        t:ok(def ~= nil and icon ~= nil and def.icon == icon, key .. ": its view's own icon")
    end
    if not iconProbe then
        local b = CreateFrame("Button", nil, UIParent)
        b:SetSize(70, GB.HEIGHT)
        b:Hide()
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        iconProbe = b
    end
    local b = iconProbe
    local count = 0
    for _, e in ipairs(GB.List()) do
        local def = e.def
        local name = tostring(def.label) .. " (" .. e.key .. ")"
        t:ok(type(def.icon) == "string" and def.icon ~= "", name .. ": registered with an icon")
        if has and GB.GameIcon(def.icon) then
            t:ok(has(def.icon) ~= false, name .. ": this client has its icon (" .. tostring(def.icon) .. ")")
        end
        b.text:SetText(def.label)
        local okA, drew = pcall(GB.AddIcon, b, GB.IconOf(def))
        t:ok(okA and drew, name .. ": the game loads its icon" .. (okA and "" or (": " .. tostring(drew))))
        t:ok(b.icon ~= nil and b.icon:GetTexture() ~= nil, name .. ": the tab shows it")
        t:ok(b:GetWidth() >= GB.Width(b.text:GetStringWidth(), true) - 0.5, name .. ": the tab is wide enough for it")
        local built = GB._Buttons()[e.key]
        if built then
            t:ok(built.icon ~= nil and built.icon:GetTexture() ~= nil, name .. ": its tab on the game's window shows it")
        end
        count = count + 1
    end
    t:ok(count > 0, "(" .. count .. " tab(s) looked at)")
    -- Flow Batch stands left of Flow Professions on the profession window, however wide that one grew.
    local batch = ns:Get("gameButton", "batch")
    t:eq(batch and batch.beside, "professions", "Flow Batch's tab stands beside Flow Professions'")
    local pb, bb = GB._Buttons().professions, GB._Buttons().batch
    if pb and bb and pb:IsVisible() and bb:IsVisible() and pb:GetLeft() and bb:GetRight() then
        t:ok(bb:GetRight() <= pb:GetLeft() + 0.5, "the two tabs don't overlap")
    end
end)
