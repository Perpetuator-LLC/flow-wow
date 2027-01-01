-- Flow - Tests/BarStyle.lua: one style for every bar of Flow's (Modules/UI/Bar.lua, 26.53.93), its fills (BarFills.lua) and the dropdown
-- they're picked from (Drop.lua, 26.53.252).
local _, ns = ...
local BS = ns.bars

-- Runs fn with the style put back after it, whatever happens.
local function kept(t, fn)
    local s = ns.db.bars
    local style, areas = s.style, s.areas
    s.areas = nil
    local ok, err = pcall(fn, s)
    s.style, s.areas = style, areas
    BS.Repaint()
    t:ok(ok, "it runs: " .. tostring(err))
end
-- A bar of its own for a test, and its picture's file as Flow last gave it.
local function bar(parent, opts)
    local b = ns.ui.Bar(parent or UIParent, opts or { area = "test" })
    local file
    hooksecurefunc(b, "SetStatusBarTexture", function(_, x) file = x end)
    return b, function() return file and file:match("[^\\]+$") end
end
local function drop(...) for i = 1, select("#", ...) do local r = select(i, ...); BS._bars[r], BS._fills[r] = nil, nil; r:Hide() end end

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
        t:ok(def.order and (def.thin == nil or def.thin:find("^Interface\\AddOns\\Flow\\")), key .. ": its place in the list, and a thin one of Flow's own")
    end
    local list = BS.List()
    t:eq(list[1].key, "flat", "flat is the first of them")
    for i = 2, #list do t:ok(list[i].def.order > list[i - 1].def.order, list[i].key .. ": in order, no two at one place") end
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
    t:ok(BS._bars[bar.gray[1]] ~= nil and BS._bars[bar.mine] ~= nil and BS._bars[bar.warn] ~= nil, "the threat bar: the gray band, your line, its colours")
    for name, list in pairs({ ["cast line"] = ns.castEdge and ns.castEdge._bars, ["swing line"] = ns.swingEdge and ns.swingEdge._lines }) do
        local _, b = next(list or {})
        if b then t:ok(BS._bars[b] ~= nil, "the " .. name) end
    end
    host:Hide()
end)

ns:Register("test", "bar style: nameplates and unit frames can have one of their own", function(t)
    kept(t, function(s)
        local was = { style = "shaded" }
        t:eq(BS.Pick(was, "frames") .. BS.Pick(was, "plates"), "shadedshaded", "what you had picked stays, everywhere")
        t:eq(BS.Pick({ style = "soft", areas = { plates = "lit" } }, "threat"), "lit", "the threat line is part of the nameplate")
        t:eq(BS.Pick({ style = "soft", areas = { plates = "lit" } }, "frames"), "soft", "and the unit frames aren't")
        BS.Set("shaded")
        t:ok(BS.SetArea("frames", "round"), "the unit frames' own")
        t:eq(BS.Style("frames") .. " " .. BS.Style("plates") .. " " .. BS.Style(), "round shaded shaded", "theirs only")
        t:ok(not BS.SetArea("frames", "no such style"), "one there isn't is refused")
        t:ok(BS.SetArea("frames", nil), "as the rest")
        t:eq(BS.Style("frames"), "shaded", "as the rest again")
        t:eq(s.areas, nil, "and nothing is kept of it")
        local f = ns.plateSlim.New(UIParent)
        local u = ns.plateSlim.New(UIParent, 1, { power = true })
        t:eq(BS._bars[f.health], "plates", "a nameplate's health")
        t:ok(BS._bars[u.health] == "frames" and BS._bars[u.power] == "frames" and BS._bars[u.cast] == "frames", "a unit frame's health, power and cast")
        drop(f.health, f.cast, u.health, u.power, u.cast); f:Hide(); u:Hide()
    end)
end)

ns:Register("test", "bar style: a very thin bar gets the picture made for one", function(t)
    kept(t, function()
        BS.Set("soft")
        local b, file = bar()
        local k = ns.barParts.PixelsOf(b)
        BS.High(b, 3 / k)
        t:eq(file(), "FillSoftThin", "three pixels")
        t:ok(BS.IsThin(b), "it's thin")
        BS.High(b, BS.THIN / k)
        t:eq(file(), "FillSoftThin", "as high as a thin one may be")
        BS.High(b, 20 / k)
        t:eq(file(), "FillSoft", "twenty pixels: the whole one")
        BS.High(b, nil); BS.High(b, 0)
        t:ok(not BS.IsThin(b), "a height the game won't say changes nothing")
        -- (What sets the height of a nameplate's bars says so.)
        ns.barParts.Line(UIParent, 0, 2 / k, b)
        t:eq(file(), "FillSoftThin", "a line on a nameplate")
        local on, its = bar(nil, { area = "test", like = b })
        BS.Repaint()
        t:eq(its(), "FillSoftThin", "a bar that lies on it is as thin")
        BS.High(b, 20 / k)
        t:eq(its(), "FillSoft", "and grows with it")
        BS.High(b, 2 / k)
        BS.Set("flat"); t:eq(file(), "WHITE8X8", "flat is flat at any height")
        BS.Set("shaded"); t:eq(file(), "UI-StatusBar", "one with no thin picture keeps its own")
        drop(b, on)
    end)
end)

ns:Register("test", "bar style: a picture the game can't load leaves the bars flat, and that's said once", function(t)
    local loads, asks, note = {}, BS.Asks, ns.problems.Note
    for k, v in pairs(BS._loads) do loads[k] = v end
    local said = {}
    local ok, err = pcall(function()
        ns.problems.Note = function(kind, where) said[#said + 1] = kind .. " " .. where end
        wipe(BS._loads)
        BS.Asks = function(file) return not file:find("FillSoft$") end
        local flat = ns:Get("barStyle", "flat").texture
        t:eq(BS.File("soft"), flat, "flat instead")
        t:eq(BS.File("soft"), flat, "the next bar too")
        t:eq(#said, 1, "said once")
        t:eq(said[1], "bar style FillSoft", "and which picture")
        t:ok(BS.File("lit"):find("FillLit$"), "another style isn't touched by it")
        wipe(BS._loads); said = {}
        BS.Asks = function() return false end
        t:ok(BS.File("soft"):find("FillSoft$"), "no to a file that's surely there as well: the answer isn't believed")
        t:eq(#said, 0, "and nothing is said")
    end)
    BS.Asks, ns.problems.Note = asks, note
    wipe(BS._loads)
    for k, v in pairs(loads) do BS._loads[k] = v end
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "bar style: an error in the thin bars is theirs alone: the nameplate is laid out all the same", function(t)
    local was, off, note, said = BS._told, BS.noThin, ns.problems.Note, 0
    local b = bar()
    BS._told, BS.noThin = function() error("on purpose") end, nil
    ns.problems.Note = function() said = said + 1 end
    t:runs("a line of a nameplate", ns.barParts.Line, UIParent, 4, 9, b)
    t:runs("and the next", ns.barParts.Line, UIParent, 4, 7, b)
    BS._told, BS.noThin, ns.problems.Note = was, off, note
    t:near(b:GetHeight(), 7, 0.1, "it has its height")
    t:eq(said, 1, "noted once")
    drop(b)
end)

ns:Register("test", "bar style: the game loads every fill's pictures", function(t)
    for _, d in ipairs(BS.List()) do
        t:ok(BS.Loads(d.def.texture), d.key .. ": " .. d.def.texture)
        if d.def.thin and d.def.thin ~= "flat" then t:ok(BS.Loads(d.def.thin), d.key .. ": " .. d.def.thin) end
    end
end)

ns:Register("test", "bar style: trying one shows it on the samples only, and keeps nothing", function(t)
    kept(t, function(s)
        BS.Set("flat")
        local root = CreateFrame("Frame", nil, UIParent)
        local within = CreateFrame("Frame", nil, root)
        local a, inA = bar(within)
        local p, inP = bar(within, { area = "plates" })
        local z, inZ = bar(UIParent)
        BS.Repaint()
        t:eq(BS.Try("soft", nil, root), 2, "the two on the page")
        t:eq(inA() .. " " .. inP() .. " " .. inZ(), "FillSoft FillSoft WHITE8X8", "they show it, one elsewhere doesn't")
        t:ok(s.style == nil and BS.Style() == "flat", "nothing is saved")
        BS.Try("lit", "plates", root)
        t:eq(inA() .. " " .. inP(), "WHITE8X8 FillLit", "a part's own: that part's bars only")
        BS.Try(nil)
        t:eq(inA() .. " " .. inP(), "WHITE8X8 WHITE8X8", "as it was")
        BS.SetArea("plates", "lit")
        BS.Try(nil, "plates", root)
        t:eq(inP(), "WHITE8X8", "as the rest, tried")
        BS.Try(nil)
        t:eq(inP(), "FillLit", "and back")
        drop(a, p, z); root:Hide()
    end)
end)

-- The dropdown on one of the two pages.
local function clicks(t, where)
    kept(t, function(s)
        local M, PG, X = ns.menu, ns.framePage, ns.plateThreat.sample
        local back, picked = ns.tests.HudWas(), PG.picked
        BS.Set("flat"); s.areas = nil
        ns.editPanes.Show(where)
        if where ~= "plates" then PG.picked = PG.ALL; PG.Fill() end
        local lines = where == "plates" and X.page.lines or PG.page.lines
        local d = lines:Find("style")
        t:ok(d ~= nil and lines:Find("stylePlates") ~= nil and lines:Find("styleFrames") ~= nil, where .. ": the one for all, and two parts")
        if d then
            t:eq(d.label:GetText(), "Flat", where .. ": it says what's picked")
            t:runs(where .. ": a click on it", d:GetScript("OnClick"), d)
            t:ok(M.IsUp(), where .. ": the list is there")
            t:eq(#M.items, #BS.List(), where .. ": a row for each, and nothing else")
            local rows, row = M._Rows(), nil
            for _, r in ipairs(rows) do
                if r:IsShown() and r.item and r.item.style then
                    t:ok(r.swatch and r.swatch:IsShown(), where .. ": " .. r.item.text .. " shows itself")
                    if r.item.style == "round" then row = r end
                end
            end
            if row then
                local was, tries = BS.Try, {}
                BS.Try = function(key, area, root) tries[#tries + 1] = tostring(key); return was(key, area, root) end
                t:runs(where .. ": pointing at a row", row:GetScript("OnEnter"), row)
                t:runs(where .. ": and away", row:GetScript("OnLeave"), row)
                t:runs(where .. ": at it again", row:GetScript("OnEnter"), row)
                M:Close()
                BS.Try = was
                t:eq(table.concat(tries, " "), "round nil round nil", where .. ": tried, put back; and put back when the list closes")
                t:eq(BS.Style(), "flat", where .. ": nothing was picked by that")
                d:GetScript("OnClick")(d)
                t:runs(where .. ": a click on the row", row:GetScript("OnClick"), row, "LeftButton")
                t:eq(BS.Style(), "round", where .. ": that's the one")
                t:ok(not M.IsUp(), where .. ": the list is gone")
                t:eq(lines:Find("style").label:GetText(), "Rounded", where .. ": and it says so")
            end
            local part = lines:Find("stylePlates")
            t:eq(part.label:GetText(), BS.REST, where .. ": the nameplates are as the rest")
            part:GetScript("OnClick")(part)
            t:eq(M.items[1].text, BS.REST, where .. ": which comes first in theirs")
            M.Click(M.items[3])
            t:eq(BS.Style("plates") .. " " .. BS.Style(), BS.List()[2].key .. " round", where .. ": one of their own")
        end
        M:Close()
        PG.picked = picked
        back()
    end)
end
ns:Register("test", "click: the dropdown of the bars' fills on the nameplates' page", function(t) clicks(t, "plates") end)
ns:Register("test", "click: the dropdown of the bars' fills on the unit frames' page", function(t) clicks(t, "unitframes") end)

ns:Register("test", "click: the bar style on Flow's page in the game's Options", function(t)
    kept(t, function()
        BS.Set("flat")
        local S, it = ns.settings, ns:Get("settingsSection", "bars").build()[1]
        t:eq(S.MenuRowKind(it), "drop", "a dropdown there too")
        local d = ns.ui.Drop(UIParent)
        d:Put(it.drop)
        t:runs("a click on it", d:GetScript("OnClick"), d)
        for _, x in ipairs(ns.menu.items) do if x.style == "shaded" then ns.menu.Click(x) break end end
        t:eq(BS.Style(), "shaded", "picked")
        d:Again()
        t:eq(d.label:GetText(), "Shaded", "and it says so")
        d:Hide()
    end)
end)
