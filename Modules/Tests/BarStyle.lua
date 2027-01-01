-- Flow - Tests/BarStyle.lua: one style for every bar of Flow's (Modules/UI/Bar.lua, 26.53.93).
local _, ns = ...
local BS = ns.bars

-- Runs fn with the style put back after it, whatever happens.
local function kept(t, fn)
    local s = ns.db.bars
    local style, areas = s.style, s.areas
    local ok, err = pcall(fn, s)
    s.style, s.areas = style, areas
    BS.Repaint()
    t:ok(ok, "it runs: " .. tostring(err))
end

ns:Register("test", "bar style: which one a bar gets, flat until you pick", function(t)
    t:eq(BS.Pick(nil), "flat", "nothing saved: flat")
    t:eq(BS.Pick({}), "flat", "nothing picked: flat")
    t:eq(BS.Pick({ style = "shaded" }), "shaded", "the one you picked")
    t:eq(BS.Pick({ style = "shaded" }, "threat"), "shaded", "everywhere")
    t:eq(BS.Pick({ style = "shaded", areas = { threat = "flat" } }, "threat"), "flat", "the room kept for one part's own")
    t:eq(BS.Pick({ style = "shaded", areas = { threat = "flat" } }, "meters"), "shaded", "and only that part's")
    t:eq(BS.Pick({ style = "a style that's gone" }), "flat", "one that isn't there any more is as none")
    for key, def in ns:Each("barStyle") do
        t:ok(def.label and def.tip and def.texture:find("^Interface\\%a+\\"), key .. ": words, a tip and a whole path")
    end
end)

ns:Register("test", "bar style: a change reaches every bar at once, with its colour and what's laid over it", function(t)
    kept(t, function()
        BS.Set("flat")
        local b = ns.ui.Bar(UIParent, { area = "test" })
        b:SetStatusBarColor(0.2, 0.4, 0.6)
        local region = b:GetStatusBarTexture()
        local tex = b:CreateTexture()
        BS.Fill(tex, 0.2, 0.4, 0.6, 1)
        t:ok(BS._bars[b] ~= nil and BS._fills[tex] ~= nil, "both follow the style")
        local flat = region and region.GetTexture and region:GetTexture()
        t:ok(BS.Set("shaded"), "picked")
        t:eq(BS.Style(), "shaded", "kept")
        local now = b:GetStatusBarTexture()
        t:ok(now == region, "the same fill region: what's anchored to it stays on it")
        local shaded = now and now.GetTexture and now:GetTexture()
        if flat and shaded then t:ok(flat ~= shaded, "another picture on it") end
        if b.GetStatusBarColor then
            local r, g, bl = b:GetStatusBarColor()
            if type(r) == "number" then
                t:near(r, 0.2, 0.02, "its red is as it was"); t:near(g, 0.4, 0.02, "its green"); t:near(bl, 0.6, 0.02, "its blue")
            end
        end
        t:ok(not BS.Set("no such style"), "a style there isn't is refused")
        t:eq(BS.Style(), "shaded", "and changes nothing")
        BS._bars[b], BS._fills[tex] = nil, nil
        b:Hide()
    end)
end)

ns:Register("test", "bar style: Flow's bars all follow it", function(t)
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(40, 40)
    t:ok(BS._bars[ns.EnsurePower(host)] ~= nil, "the power a spell waits for")
    t:ok(BS._fills[host.flowPower.back] ~= nil, "and its coloured part")
    local bar = ns.plateThreat.bar.New(host)
    t:ok(BS._bars[bar.back] ~= nil and BS._bars[bar.own.base] ~= nil, "the threat bar, behind and in front")
    for name, list in pairs({ ["cast line"] = ns.castEdge and ns.castEdge._bars, ["swing line"] = ns.swingEdge and ns.swingEdge._lines }) do
        local _, b = next(list or {})
        if b then t:ok(BS._bars[b] ~= nil, "the " .. name) end
    end
    host:Hide()
end)

ns:Register("test", "click: the bar style, in Flow Settings' rows, the unit frames' menu and on Flow Unit Frames", function(t)
    kept(t, function()
        BS.Set("flat")
        local function press(rows, words)
            for _, it in ipairs(rows) do
                if it.choice == BS.CHOICE and it.text == words then it.func(); it.refresh(it); return it.checked end
            end
        end
        t:eq(press(ns:Get("settingsSection", "bars").build(), "Shaded"), true, "Flow Settings: picked and lit")
        t:eq(BS.Style(), "shaded", "and it's the style")
        local runs = ns.settings.ChoiceRuns(BS.Rows())
        t:ok(#runs == 1 and #runs[1].options >= 2, "one line of buttons there")
        t:eq(press(ns.unitFrames.MenuRows("player"), "Flat"), true, "the unit frames' menu")
        t:eq(BS.Style(), "flat", "changes the same one")

        local X = ns.plateThreat.sample
        local was = X.Shown()
        X.Show(true, "plates")
        for _, want in ipairs({ "shaded", "flat" }) do
            for _, c in ipairs(X.frame.choices) do
                if c.choice.key == "style" and c.option[1] == want then
                    t:runs("a click on " .. want, c:GetScript("OnClick"), c)
                end
            end
            t:eq(BS.Style(), want, "Flow Unit Frames: " .. want)
            for _, c in ipairs(X.frame.choices) do
                if c.choice.key == "style" then t:eq(c:GetChecked() and true or false, c.option[1] == want, c.option[1] .. ": lit only when it's the one") end
            end
        end
        X.Show(was)
    end)
end)
