-- Self-tests for what of the game's own goes while Flow shows the same (26.53.207): Modules/Frames/Hide.lua, Modules/BuffsFight.lua, and
-- "Edit Flow's frames" in the game's menus (Modules/Frames/GameMenu.lua).
-- Same harness as Modules/Tests.lua. Nothing of the game's is hidden here: what does it is stood in for, in Tests/FramesBack.lua's world.

local _, ns = ...
local with, world = ns.tests.With, ns.tests.FrameWorld
local UF, C, HD, B, BF, FB, RF, AR, PG, GM = ns.unitFrames, ns.frameChoices, ns.frameHide, ns.buffStrip, ns.buffsFight, ns.fallBack, ns.raidFrames, ns.auraArea,
    ns.framePage, ns.frameMenu

local function set(...)
    local out = {}
    for _, name in ipairs({ ... }) do out[name] = true end
    return out
end
local function same(t, a, b, msg)
    local function words(list)
        local out = {}
        for name in pairs(list) do out[#out + 1] = name end
        table.sort(out)
        return table.concat(out, ", ")
    end
    t:eq(words(a), words(b), msg)
end
-- fn(w) in the frames' world, with the game's buffs and debuffs in it too: w.buffs (the names hidden now), w.instant (given back at once).
-- Flow Buffs isn't there unless the test says so: its strip isn't made.
local function hiding(fn)
    world(function(w)
        w.buffs, w.instant = {}, {}
        HD.still = nil
        C.elsewhere = nil
        with(HD, "Fade", function(names, on)
            if w.fight then w.waits = true return end
            w.buffs = on and set(unpack(names)) or {}
        end, function()
            with(HD, "Back", function(names) for _, n in ipairs(names) do w.buffs[n] = nil; w.instant[n] = true end end, function()
                with(HD, "Fight", function() return w.fight end, function() fn(w) end)
            end)
        end)
    end)
end
-- A list as the game would fill it, in plain frames: made rows, calls kept.
local function gameList(calls)
    local all = {}
    return function(parent)
        local box = CreateFrame("Frame", nil, parent)
        for _, name in ipairs({ "SetAuraGroupMaxFrameCount", "SetFlowLayoutAnchorPoint", "SetFlowLayoutGrowthDirection", "SetFlowLayoutMaximumLineSize", "SetUnit", "UpdateAllAuras",
            "SetAuraGroupFilterString", "SetAuraGroupCandidateFilters", "SetAuraGroupLayout", "SetAuraGroupEnabled" }) do
            box[name] = function(_, ...) calls[name] = { ... } end
        end
        box.AddAuraGroup = function(self, _, filter, o)
            calls.filter, calls.options = filter, o
            local b = CreateFrame("Frame", nil, self)
            b.put = {}
            for _, name in ipairs({ "SetMouseClickEnabled", "SetIcon", "SetSpellName", "SetDurationText", "SetDurationBar", "SetApplicationCount", "SetDurationCooldown", "AddDispelTypeTexture" }) do
                b[name] = function(_, v) if calls.refuse == name then error("not for you") end b.put[name] = v end
            end
            o.initializeFrame(b)
            calls.row = b
        end
        all[#all + 1] = box
        return box
    end, all
end

local function ready(on, fn) with(BF, "Ready", function() return on end, fn) end

ns:Register("test", "frames hide: each tick by itself, and the ones you never touched follow the old one (26.53.207)", function(t)
    hiding(function()
        for _, key in ipairs({ "units", "group", "buffs", "debuffs" }) do t:ok(HD.On(key), key .. ": on at first") end
        t:ok(not HD.On("strip"), "the raid's strip stays until you tick it")
        ns.db.screen.unitFrameHideGame = false
        t:ok(not HD.On("group") and not HD.On("buffs"), "you had unticked it before there were more: they stay too")
        ns.db.screen.unitFrameHideGame = nil
        HD.Set("units", false)
        t:ok(not HD.On("units") and HD.On("group") and HD.On("buffs") and HD.On("debuffs"), "one unticked: the others as they were")
        HD.Set("group", false); HD.Set("units", true)
        t:ok(HD.On("units") and not HD.On("group"), "and each goes on by itself")
        t:eq(HD.Set("nothing", true), false, "one there isn't")
    end)
end)

ns:Register("test", "frames hide: the party's and the raid's go by their own tick, yours and your target's by theirs (26.53.207)", function(t)
    hiding(function(w) with(RF, "InRaid", function() return false end, function()
        w.raid = false
        UF.Apply()
        t:ok(w.away.PlayerFrame and w.away.PartyFrame and w.away.CompactPartyFrame, "all ticked: yours and the party's")
        HD.Set("group", false)
        t:ok(w.away.PlayerFrame and not w.away.PartyFrame and not w.away.CompactRaidFrameContainer, "party and raid unticked")
        HD.Set("units", false); HD.Set("group", true)
        t:ok(not w.away.PlayerFrame and not w.away.BossTargetFrameContainer and w.away.PartyFrame, "the other way round")
        t:ok(not w.away.CompactRaidFrameManager, "the strip is nobody's but its own tick's")
        HD.Set("group", false); HD.Set("strip", true)
        same(t, w.away, set("CompactRaidFrameManager"), "only the strip")
        HD.Set("strip", false)
        same(t, w.away, {}, "nothing ticked")
    end) end)
end)

ns:Register("test", "frames hide: no raid frames of the game's, in a raid or out of one (26.53.207)", function(t)
    hiding(function(w)
        local raid, coming, stands = false, false, false
        with(RF, "InRaid", function() return raid end, function() with(RF, "Coming", function() return coming end, function()
            with(RF, "Apply", function() RF.on = stands return stands end, function()
                local was = RF.on
                local ok, err = pcall(function()
                    UF.Apply()
                    t:ok(w.away.CompactRaidFrameContainer, "out of a raid: gone, though Flow's were never made")
                    t:eq(w.how.party1, "unit", "and your party's frames don't make room for a raid that isn't there")
                    raid, coming = true, true
                    UF.Apply()
                    t:ok(w.away.CompactRaidFrameContainer, "in one, while Flow's are being made: no flash of the game's")
                    w.fight = true
                    t:ok(UF.RaidCheck(), "a fight before they're done")
                    t:ok(not w.away.CompactRaidFrameContainer, "the game's are in sight: you're never without")
                    w.fight, coming, stands = false, false, true
                    UF.Apply()
                    t:ok(w.away.CompactRaidFrameContainer and w.how.party1 ~= "unit", "Flow's stand: gone again, and the party makes room")
                    w.fight = true
                    t:ok(not UF.RaidCheck() and w.away.CompactRaidFrameContainer, "the next fight: Flow's are there")
                    w.fight, stands = false, false
                    UF.Apply()
                    t:ok(not w.away.CompactRaidFrameContainer, "Flow's can't be made: the game's stay")
                end)
                RF.on = was
                if not ok then error(err, 0) end
            end)
        end) end)
    end)
end)

ns:Register("test", "frames hide: the game's buffs go while Flow Buffs is on, its debuffs only where Flow shows them in a fight too (26.53.207)", function(t)
    hiding(function(w)
        local screen = ns.db.screen
        screen.unitFrames = false
        ready(true, function()
            HD.Buffs()
            same(t, w.buffs, {}, "no Flow Buffs, no frames of Flow's: both stay")
            t:ok(HD.Why("buffs"):find("Flow Buffs is off", 1, true) ~= nil, "and it says so")
            screen.buffStrip = true
            HD.Buffs()
            same(t, w.buffs, set("BuffFrame"), "Flow Buffs without debuffs")
            screen.buffStripLook = { debuffs = "apart" }
            HD.Buffs()
            same(t, w.buffs, set("BuffFrame", "DebuffFrame"), "with them: both, Flow Unit Frames off or not")
            t:ok(HD.Why("debuffs") == nil, "nothing to explain")
        end)
        ready(false, function()
            HD.Buffs()
            same(t, w.buffs, set("BuffFrame"), "the game won't fill Flow Buffs' in a fight: its own debuffs stay")
            t:ok(HD.Why("debuffs"):find("in a fight", 1, true) ~= nil, "and it says so: " .. tostring(HD.Why("debuffs")))
            HD.Set("buffs", false)
            same(t, w.buffs, {}, "unticked: back")
        end)
    end)
end)

ns:Register("test", "frames hide: your own frame has your debuffs only while Flow Buffs hasn't, unless you chose (26.53.207)", function(t)
    hiding(function(w)
        local screen = ns.db.screen
        ready(true, function() with(AR, "NewBox", gameList({}), function()
            UF.Apply()
            t:eq(C.Get("player", "debuffs"), "top", "without Flow Buffs: over your frame")
            t:eq(C.Get("player", "buffs"), "off", "no buffs on it, ever, by itself")
            t:ok(w.buffs.DebuffFrame and not w.buffs.BuffFrame, "which shows them, so the game's own go")
            C.Set("player", "debuffWhich", "mine")
            t:ok(not w.buffs.DebuffFrame, "only some of them: the game's stay")
            C.Set("player", "debuffWhich", "all")
            screen.buffStrip, screen.buffStripLook = true, { debuffs = "with" }
            B.Told()
            t:eq(C.Get("player", "debuffs"), "off", "Flow Buffs lists them: none on your frame")
            t:ok(w.buffs.DebuffFrame and w.buffs.BuffFrame, "the game's stay away")
            C.Set("player", "debuffs", "left")
            t:eq(C.Get("player", "debuffs"), "left", "your own choice")
            screen.buffStrip = false
            B.Told()
            t:eq(C.Get("player", "debuffs"), "left", "stays")
            C.Set("player", "debuffs", "top")
            screen.buffStrip = true
            B.Told()
            t:eq(C.Get("target", "debuffs"), "top", "your target's are nobody else's business")
        end) end)
    end)
end)

ns:Register("test", "frames hide: broken in a fight, the game's own are in sight at once (26.53.207)", function(t)
    hiding(function(w)
        local screen = ns.db.screen
        screen.buffStrip, screen.buffStripLook = true, { debuffs = "apart" }
        ready(true, function()
            UF.Apply()
            same(t, w.buffs, set("BuffFrame", "DebuffFrame"), "hidden")
            w.fight = true
            FB.OnPurpose(function()
                with(B, "Refresh", function() error("broken on purpose") end, function()
                    for i = 1, FB.LONG do
                        with(FB, "SAME", -1, function() FB.Run("buffs", B.Refresh) end)
                        if i == 2 then t:ok(w.buffs.BuffFrame, "an error or two: Flow Buffs goes on") end
                    end
                end)
            end)
            t:ok(FB.IsDown("buffs") and w.instant.BuffFrame and w.instant.DebuffFrame, "too many: both are back, in the fight")
            same(t, w.buffs, {}, "and nothing is asked away")
            t:ok(not B.Stands() and HD.Why("buffs") ~= nil, "Flow Buffs is away till the next /reload")
        end)
    end)
    hiding(function(w)
        with(AR, "NewBox", gameList({}), function()
            UF.Apply()
            t:ok(w.buffs.DebuffFrame, "your own frame has your debuffs")
            w.fight = true
            local f = w.frames.player
            with(UF, "Numbers", function() error("broken on purpose") end, function() f.listen:GetScript("OnEvent")(f.listen, "UNIT_HEALTH", "player") end)
            t:ok(w.instant.DebuffFrame and not w.buffs.DebuffFrame, "it breaks in a fight: the game's debuffs are back with the game's frame")
        end)
    end)
    hiding(function(w)
        local screen = ns.db.screen
        screen.buffStrip, screen.buffStripLook = true, { debuffs = "apart" }
        BF.refused, BF.now, FB.down = nil, {}, {}
        HD.Buffs()
        t:ok(w.buffs.DebuffFrame, "the game fills Flow Buffs' debuffs in a fight")
        w.fight = true
        BF.Broke("broken on purpose")
        t:ok(w.instant.DebuffFrame and w.buffs.BuffFrame, "a row of it goes wrong: the game's debuffs are back, the buffs are still Flow's")
    end)
end)

ns:Register("test", "buffs in a fight: where the game won't say, it fills Flow Buffs' debuffs itself, in Flow's look (26.53.207)", function(t)
    hiding(function(w)
        local calls, fight, told = {}, false, {}
        local newBox, boxes = gameList(calls)
        local o = { style = "list", dir = "down", perRow = 8, size = 20, width = 220 }
        local strip = CreateFrame("Frame", nil, UIParent)
        strip:SetSize(220, 26)
        strip:SetPoint("TOPLEFT", 50, -60)
        BF.refused = nil
        local function follow(from)
            o.from = from
            BF.Follow(strip, B.Layout(0, o), o)
        end
        with(AR, "NewBox", newBox, function() with(BF, "Fight", function() return fight end, function()
            follow(100)
            t:ok(BF.Ready() and calls.filter == "HARMFUL" and calls.SetUnit[1] == "player", "your debuffs, asked of the game")
            local put = calls.row.put
            t:ok(put.SetIcon == calls.row.icon and put.SetSpellName == calls.row.name and put.SetDurationText == calls.row.right and put.SetDurationBar == calls.row.bar,
                "a list row: icon, name, time and bar")
            t:near(calls.row:GetWidth(), 220, 0.1, "as wide as Flow Buffs' own")
            t:ok(not BF.host:IsShown(), "out of sight while the game tells Flow")
            t:near(BF.host:GetLeft() * BF.host:GetEffectiveScale(), strip:GetLeft() * strip:GetEffectiveScale(), 0.5, "at its left edge")
            t:near((strip:GetTop() - BF.host:GetTop()), 100, 0.5, "under your buffs")
            t:eq(#boxes, 1, "one list")
            fight = true
            BF.See(true)
            t:ok(BF.host:IsShown() and calls.UpdateAllAuras, "the game won't say: in sight")
            o.style, o.size = "icons", 32
            follow(60)
            t:eq(#boxes, 1, "nothing is made or moved in a fight")
            fight = false
            BF.See(false)
            follow(60)
            t:ok(#boxes == 2 and calls.row.put.SetDurationText == calls.row.under and not calls.row.put.SetDurationBar, "another look after it: icons with the time under them")
            calls.refuse = "SetIcon"
            o.size = 40
            with(FB, "Note", function(_, err) told[#told + 1] = err end, function() follow(60) end)
            t:ok(not BF.Ready() and #told == 1, "the game refuses a part of it: not ready, and told of once: " .. tostring(told[1]))
        end) end)
        strip:Hide()
        for _, box in ipairs(boxes) do box:Hide() end
        t:ok(w ~= nil)
    end)
end)

ns:Register("test", "click: a tick for each thing of the game's on the page, grey with its reason where Flow has nothing for it (26.53.207)", function(t)
    hiding(function()
        local was, back = PG.picked, ns.tests.HudWas()
        local ok, err = pcall(function()
            PG.Open(PG.ALL)
            local seen = {}
            for _, c in ipairs(PG.page.ticks) do if c:IsShown() and c.def and c.def.key == "hide" then seen[c.def.of] = c end end
            for _, d in ipairs(HD.WHAT) do t:ok(seen[d.key] ~= nil, d.label .. ": there") end
            t:ok(not seen.buffs:IsEnabled() and seen.buffs.lines[2]:find("Flow Buffs is off", 1, true) ~= nil, "buffs: grey, and why")
            t:ok(seen.group:IsEnabled() and seen.group:GetChecked(), "party and raid: ticked")
            seen.group:GetScript("OnClick")(seen.group)
            t:ok(not HD.On("group"), "a click: unticked")
            local rows = {}
            for _, row in ipairs(B.MenuRows()) do if row.key then rows[row.key] = row end end
            t:ok(rows.hidebuffs and rows.hidedebuffs, "in Flow Buffs' own menu too")
            rows.hidebuffs.func()
            t:ok(not HD.On("buffs"), "a click there")
        end)
        PG.picked = was
        back()
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "click: \"Edit Flow's frames\" in the game's menus opens Flow Edit Mode on that frame, never in a fight (26.53.207)", function(t)
    hiding(function()
        local rows, opened, fight = {}, nil, false
        -- (Anything but adding one at the end would be a call on what isn't there.)
        local root = { CreateButton = function(_, text, fn) rows[#rows + 1] = { text, fn } end }
        with(GM, "Fight", function() return fight end, function() with(ns.editPanes, "Open", function(key, at) opened = { key, at } return true end, function()
            GM.Opened("TARGET", root, { unit = "target" })
            t:ok(#rows == 1 and rows[1][1] == GM.TEXT, "one line, on your target's too (26.53.285)")
            rows[1][2]()
            t:ok(opened[1] == "unitframes" and opened[2] == "target", "a click: at your target")
            with(ns.plateOwn, "Chosen", function() return true end, function() GM.Opened("PLAYER", root, { unit = "target" }) end)
            t:ok(#rows == 2 and table.remove(rows)[1] == GM.TEXT, "with Flow's nameplates on as well: the same one")
            t:ok(GM.OfTarget("PLAYER", "target") and not GM.OfTarget("PARTY", "party1"), "a player you target is your target, a party member's frame isn't")
            GM.Opened("PARTY", root, { unit = "party3" })
            rows[2][2]()
            t:eq(opened[2], "party3", "at the one you clicked")
            GM.Opened("RAID_PLAYER", root, { unit = "raid12" })
            rows[3][2]()
            t:eq(C.KindOf(opened[2]), "raid", "a raid's")
            GM.Opened("PLAYER", root, { unit = "nameplate4" })
            rows[4][2]()
            t:ok(opened[1] == "unitframes" and opened[2] == nil, "somebody with no frame of Flow's: all of them")
            fight = true
            GM.Opened("SELF", root, { unit = "player" })
            t:eq(#rows, 4, "none in a fight")
            opened = nil
            with(ns, "Print", function() end, function() rows[1][2]() end)
            t:ok(opened == nil, "a menu still up as one starts: nothing opens")
            fight = false
            ns.db.screen.unitFrames = false
            GM.Opened("SELF", root, { unit = "player" })
            t:eq(#rows, 4, "none while Flow's frames are off")
            with(ns.plateOwn, "Chosen", function() return true end, function() GM.Opened("TARGET", root, { unit = "target" }) end)
            t:ok(#rows == 5 and rows[5][1] == GM.PLATES, "the nameplates, when only they are Flow's")
            local shown
            with(ns.editPanes, "Show", function(key) shown = key end, rows[5][2])
            t:eq(shown, "plates", "a click there: at the nameplates, without Flow Edit Mode")
        end) end)
    end)
end)

ns:Register("test", "taint: the game's unit menus carry no mark of Flow's (26.53.207)", function(t)
    if not issecurevariable then return end
    for _, name in ipairs({ "UnitPopupManager", "UnitPopupMenus", "UnitPopupSetFocusButtonMixin", "UnitPopupTargetButtonMixin", "UnitPopup_OpenMenu", "Menu", "BuffFrame", "DebuffFrame", "CompactRaidFrameContainer" }) do
        if _G[name] ~= nil then
            local ok, who = issecurevariable(name)
            t:ok(ok or who ~= ns.name and who ~= "Flow", name .. " is the game's own")
        end
    end
    for _, mixin in ipairs({ "UnitPopupSetFocusButtonMixin", "UnitPopupTargetButtonMixin" }) do
        if type(_G[mixin]) == "table" then
            local ok, who = issecurevariable(_G[mixin], "OnClick")
            t:ok(ok or who ~= "Flow", mixin .. ": what it does, too")
        end
    end
end)
