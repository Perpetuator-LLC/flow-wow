-- Self-tests for the tooltip of a buff or debuff (AuraTip.lua, 26.52.18). Same harness as Modules/Tests.lua.
-- The tooltip is a stand-in table handed to Flow (T.tt, or T.Fill's first argument), never the game's swapped.

local _, ns = ...

local with = ns.tests.With

-- A tooltip that only writes down what it's told. has: { [method] = function(self, ...) } the ways this "client" has.
local function fakeTip(has)
    local tt = { lines = {}, shown = false }
    function tt:ClearLines() self.lines = {} end
    function tt:SetText(s) self.lines = { s } end
    function tt:AddLine(s) self.lines[#self.lines + 1] = s end
    function tt:NumLines() return #self.lines end
    function tt:Show() self.shown = true end
    function tt:Hide() self.shown = false; self.owner = nil end
    function tt:IsShown() return self.shown end
    function tt:SetOwner(f) self.owner = f; self.lines = {} end
    function tt:IsOwned(f) return self.owner == f end
    function tt:Has(s)
        for _, l in ipairs(self.lines) do if tostring(l):find(s, 1, true) then return true end end
        return false
    end
    for k, fn in pairs(has or {}) do tt[k] = fn end
    return tt
end
-- What the game would write for an aura: its words.
local function says(text) return function(self) self.lines = { text }; return true end end
-- Flow's count of tooltips, kept as it was (the player's own hovers are what the diagnostics say).
local function quietly(tt, fn)
    local T = ns.auraTip
    local at = T.Hovering()
    if at then T.Leave(at) end
    with(T, "stats", { hovers = 0, ways = {}, closed = 0, covered = 0 }, function()
        with(T, "tt", tt, function()
            local ok, err = pcall(fn)
            local f = T.Hovering()
            if f then T.Leave(f) end
            if not ok then error(err, 0) end
        end)
    end)
end

ns:Register("test", "aura tooltip: the first way that works fills it, and the others say why they didn't", function(t)
    local T = ns.auraTip
    local now = GetTime()
    local mark = { unit = "player", name = "Mark", inst = 77, spell = 1126, at = now + 600, hint = "Right-click" }
    local list = { { name = "Thorns", inst = 5, at = now + 60 }, { name = "Mark", inst = 77, at = now + 600 } }
    local env = { read = function() return list end }
    local asked
    local tt = fakeTip({
        SetUnitBuffByAuraInstanceID = function(self, unit, id, filter) asked = { unit, id, filter }; self.lines = { "Mark", "Increases armor" }; return true end,
        SetUnitAura = says("by index"), SetSpellByID = says("by spell") })
    local way, why = T.Fill(tt, mark, env)
    t:eq(way, "instance", "the aura's ID first")
    t:ok(asked and asked[1] == "player" and asked[2] == 77 and asked[3] == "HELPFUL", "asked for that aura on you")
    t:ok(tt:Has("Increases armor") and tt.shown, "the game's own words, shown")
    t:eq(tt.lines[#tt.lines], "Right-click", "Flow's hint is the last line")
    t:eq(#tt.lines, 3, "and Flow adds nothing else: the time and the type are the game's")
    t:eq(T.WhyText(way, why), "", "nothing better failed")

    local at
    tt = fakeTip({ SetUnitAura = function(self, _, i) at = i; self.lines = { "Mark" }; return true end, SetSpellByID = says("by spell") })
    way, why = T.Fill(tt, mark, env)
    t:eq(way, "index", "no way by ID on this client: by its place"); t:eq(at, 2, "the place it has now")
    t:ok(T.WhyText(way, why):find("no such call", 1, true) ~= nil, "and says the ID way isn't there")

    tt = fakeTip({ SetUnitBuffByAuraInstanceID = function() error("secret") end, SetUnitAura = says("by index"), SetSpellByID = says("What it does") })
    way, why = T.Fill(tt, mark, { read = function() return nil end })
    t:eq(way, "spell", "a fight: the ID refused, the auras hidden: the spell's tooltip")
    t:ok(why.instance:find("secret", 1, true) ~= nil and why.index == T.HIDDEN, "each says why")
    t:ok(tt:Has("What it does") and tt:Has("10 min left"), "what it does, and the time left from Flow")

    tt = fakeTip({ SetUnitDebuffByAuraInstanceID = function() return false end, SetUnitDebuff = says("x"), SetSpellByID = function() end })
    way = T.Fill(tt, { unit = "player", name = "Curse", harm = true, inst = 9, spell = 3, at = math.huge }, { read = function() return {} end })
    t:eq(way, "short", "nothing from the game at all: Flow's own")
    t:ok(tt.lines[1] == "Curse" and tt:Has("No end") and tt:Has("A debuff") and tt:Has(T.NO_TEXT), "its name, time and kind, and that the game gives no more")

    tt = fakeTip({ SetSpellByID = says("never") })
    way = T.Fill(tt, { name = "Flow Buffs", plain = true, hint = "Right-click" }, env)
    t:ok(way == "short" and #tt.lines == 2, "edit mode's row: only its name and the hint")
end)

ns:Register("test", "aura tooltip: an aura's place is looked for as you point, and never guessed", function(t)
    local T = ns.auraTip
    local list = { { name = "A", inst = 1, at = 10 }, { name = "Renew", inst = 2, at = 20 }, { name = "Renew", inst = 3, at = 30 } }
    t:eq(T.IndexOf(list, { name = "Renew", inst = 3, at = 20 }), 3, "by its ID, whatever else matches")
    t:eq(T.IndexOf(list, { name = "Renew", inst = 8, at = 20 }), nil, "another ID: not that one, though the name is the same")
    t:eq(T.IndexOf(list, { name = "Renew", at = 30 }), 3, "no ID: by name and end")
    local i, why = T.IndexOf(list, { name = "Renew", at = 99 })
    t:ok(i == nil and why:find("more than one", 1, true) ~= nil, "two of that name and neither ends then: no guess")
    t:eq(T.IndexOf(list, { name = "A", at = 99 }), 1, "one of that name, renewed since: that one")
    i, why = T.IndexOf(list, { name = "Gone", at = 1 })
    t:ok(i == nil and why == T.NOT_THERE, "not on you")
    i, why = T.IndexOf({ {} }, { name = "A" })
    t:ok(i == nil and why == T.HIDDEN, "names the game hides: not known")
    i, why = T.IndexOf(nil, { name = "A" })
    t:ok(i == nil and why == T.HIDDEN, "a refused read: not known")
    t:ok(T.Ended("instance", "spell", { instance = T.NOTHING }, true), "it worked by ID, the game has nothing now and says it's gone: ended")
    t:ok(not T.Ended("instance", "spell", { instance = T.NOTHING }, false), "not said to be gone: not ended")
    t:ok(not T.Ended("instance", "spell", { instance = "error: secret" }, false), "refused in a fight: not ended")
    t:ok(not T.Ended("instance", "index", { instance = T.NOTHING }, true), "found by its place: not ended")
    t:ok(T.Ended("index", "spell", { index = T.NOT_THERE }), "it worked by place and isn't there now: ended")
    t:ok(not T.Ended(nil, "short", { index = T.NOT_THERE }), "pointing at it for the first time: something still shows")
end)

ns:Register("test", "aura tooltip: a row given to another buff while you point changes with it, an ended one closes", function(t)
    local T = ns.auraTip
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(1, 1); f:SetPoint("BOTTOMLEFT")
    local now = GetTime()
    local text = { [1] = "First words", [2] = "Second words" }
    local fills = 0
    local tt = fakeTip({ SetUnitBuffByAuraInstanceID = function(self, _, id)
        if not text[id] then return false end
        fills = fills + 1
        self.lines = { text[id] }
        return true
    end })
    local a = { unit = "player", name = "One", inst = 1, at = now + 60 }
    quietly(tt, function()
        with(T, "Read", function() return {} end, function()
        with(T, "Gone", function() return true end, function()
            T.Attach(f, function() return a end, { clicks = true })
            local enter, leave = f:GetScript("OnEnter"), f:GetScript("OnLeave")
            local ok, err = pcall(enter, f)
            t:ok(ok and tt.shown and tt:Has("First words"), "pointing at it: its own words" .. (ok and "" or ": " .. tostring(err)))
            T.Changed(f)
            t:eq(fills, 1, "drawn again with the same buff: left to the timer")
            text[1] = "First words, 59 seconds"
            T.Refresh()
            t:ok(tt:Has("59 seconds"), "the time counts on while you point")
            a = { unit = "player", name = "Two", inst = 2, at = now + 90 }
            T.Changed(f)
            t:ok(tt.shown and tt:Has("Second words") and not tt:Has("First words"), "the row holds another buff: that one's words at once")
            text[2] = nil
            T.Refresh()
            t:ok(not tt.shown, "that buff ended: closed, not another buff's words")
            T.Refresh()
            t:ok(not tt.shown, "and it stays closed while the row still has it")
            text[3] = "Third words"
            a = { unit = "player", name = "Three", inst = 3, at = now + 90 }
            T.Changed(f)
            t:ok(tt.shown and tt:Has("Third words"), "the next buff in the row: open again")
            tt:Hide()
            T.Refresh()
            t:ok(tt.shown and T.stats.closed == 1, "something else closed it while you point: put back, and counted")
            tt:SetOwner("someone else"); tt:SetText("Theirs")
            T.Refresh()
            t:ok(tt:Has("Theirs"), "someone else's tooltip is never written in")
            ok = pcall(leave, f)
            t:ok(ok and tt.shown and tt:Has("Theirs") and T.Hovering() == nil, "nor closed as you move off")
            pcall(enter, f)
            a = nil
            T.Changed(f)
            t:ok(not tt.shown and T.Hovering() == nil, "the row holds nothing now: closed")
        end)
        end)
    end)
    f:Hide()
end)

ns:Register("test", "hover: a buff in Flow Buffs shows its tooltip, as a list and as icons", function(t)
    local B, T = ns.buffStrip, ns.auraTip
    ns.db.screen = ns.db.screen or {}
    local wasOn, wasLook, wasWeapon = ns.db.screen.buffStrip, ns.db.screen.buffStripLook, ns.db.screen.buffStripWeapon
    ns.db.screen.buffStripLook, ns.db.screen.buffStripWeapon = nil, nil   -- (a stone on your weapon would be one row more)
    local now = GetTime()
    local buffs = { { name = "Test buff", inst = 11, spell = 1, at = now + 60 }, { name = "Test buff two", inst = 12, at = now + 120 } }
    local tt = fakeTip({ SetUnitBuffByAuraInstanceID = function(self, _, id) self.lines = { "words of " .. id }; return true end,
        SetUnitDebuffByAuraInstanceID = function(self, _, id) self.lines = { "harm of " .. id }; return true end })
    local ok, err = pcall(function()
        with(ns.api, "Buffs", function()
            local out = {}
            for i, b in ipairs(buffs) do out[i] = { name = b.name, inst = b.inst, spell = b.spell, at = b.at } end
            return out
        end, function()
        with(ns.api, "Debuffs", function() return { { name = "Test curse", inst = 13, at = now + 30, harm = true } } end, function()
        quietly(tt, function()
            B.Set(true)
            for _, style in ipairs({ "list", "icons" }) do
                B.SetOpt("style", style); B.SetOpt("debuffs", "apart")
                local f, d = B.Face(1), B.Face(3)
                t:ok(f:IsMouseEnabled(), style .. ": a row takes the mouse")
                local okE, errE = pcall(f:GetScript("OnEnter"), f)
                t:ok(okE and tt.shown and tt:Has("words of 11"), style .. ": pointing at a buff shows the game's words for it" .. (okE and "" or ": " .. tostring(errE)))
                t:eq(tt.lines[#tt.lines], B.MENU_HINT, style .. ": the right-click hint last")
                local first = table.remove(buffs, 1)
                B.Refresh()
                t:ok(tt.shown and tt:Has("words of 12") and not tt:Has("words of 11"), style .. ": it ran out and the next moved up: that one's words")
                table.insert(buffs, 1, first)
                B.Refresh()
                t:ok(pcall(f:GetScript("OnLeave"), f) and not tt.shown, style .. ": moving off closes it")
                t:ok(pcall(d:GetScript("OnEnter"), d) and tt:Has("harm of 13"), style .. ": a debuff is asked for as a debuff")
                pcall(d:GetScript("OnLeave"), d)
            end
        end)
        -- And once with the game's own tooltip: a made-up buff, so the game has nothing for it.
        with(T, "stats", { hovers = 0, ways = {}, closed = 0, covered = 0 }, function()
            local f = B.Face(2)
            local okE, errE = pcall(f:GetScript("OnEnter"), f)
            t:ok(okE and T.stats.hovers == 1 and GameTooltip:IsShown(), "the game's own tooltip: it still shows something" .. (okE and "" or ": " .. tostring(errE)))
            t:ok(pcall(f:GetScript("OnLeave"), f) and T.Hovering() == nil, "and lets go")
        end)
        end)
        end)
    end)
    ns.db.screen.buffStripLook, ns.db.screen.buffStrip, ns.db.screen.buffStripWeapon = wasLook, wasOn, wasWeapon
    if wasOn == true then pcall(B.Start) else pcall(B.Stop) end
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)

ns:Register("test", "hover: an aura icon of Flow Unit Frames says what it shows; its unit isn't a unit frame's", function(t)
    local UF, T = ns.unitFrames, ns.auraTip
    t:eq(UF.AuraOf({ auraUnit = "target" }), nil, "an icon with no aura: no tooltip")
    local a = UF.AuraOf({ auraUnit = "player", aura = { name = "Renew", inst = 4, spell = 139, expires = 0, harm = true } })
    t:ok(a.unit == "player" and a.inst == 4 and a.spell == 139 and a.harm == true and a.at == math.huge, "whose, which, and one with no end")
    t:ok(T.Key(a) ~= T.Key({ unit = "player", inst = 4, harm = true, who = "another" }), "another target's aura with the same number is another aura")
    t:ok(T.Key({ unit = "player", inst = 4 }) ~= T.Key({ unit = "player", inst = 5 }), "two auras of one unit are told apart")
    local f = CreateFrame("Frame", nil, UIParent)
    T.Attach(f, function() return a end)
    t:ok(f:GetScript("OnEnter") ~= nil and (not f.IsMouseClickEnabled or not f:IsMouseClickEnabled()), "an icon hears the mouse and lets clicks through")
    f:Hide()
end)

-- The one that asks this client: a buff that's on you now, read and shown the way pointing at it does.
ns:Register("test", "hover: a buff on you now is filled by the game itself", function(t)
    local T = ns.auraTip
    local ok, list = pcall(ns.api.Buffs, "player")
    if InCombatLockdown() or not (ok and type(list) == "table" and list[1]) then
        t:ok(true, "no buff on you that the game lets Flow read: nothing to ask")
        return
    end
    local r = list[1]
    local tt = GameTooltip
    tt:SetOwner(UIParent, "ANCHOR_NONE")
    local okF, way, why = pcall(T.Fill, tt, { unit = "player", name = r.name, inst = r.inst, spell = r.spell, at = r.at })
    t:ok(okF and (way == "instance" or way == "index"), tostring(r.name) .. ": by " .. tostring(way) .. "; " .. (okF and T.WhyText(way, why) or ""))
    tt:Hide()
end)

ns:Register("test", "aura tooltip: the diagnostics say how the last ones were filled", function(t)
    local T = ns.auraTip
    local line = T.LastLine("in a fight", { name = "Mark", view = "Flow Buffs (list)", when = "10:00:00", way = "spell", why = "instance: error: secret", stood = "ours" })
    t:ok(line:find("the spell's tooltip (instance: error: secret)", 1, true) ~= nil and line:find("still up", 1, true) ~= nil, "the way, why a better one failed, and that it stayed: " .. line)
    t:ok(T.LastLine("in a fight", nil):find("none", 1, true) ~= nil, "none yet: says so")
    local f = { IsVisible = function() return true end, IsMouseOver = function() return true end }
    with(T, "stats", { hovers = 0, ways = {}, closed = 0, covered = 0 }, function()
        t:ok(T.Covered({ f }, function() return { "SomeFrame" } end) and T.stats.coveredBy == "SomeFrame", "the mouse on a row that wasn't told: what lies over it is named")
        local lines = T.Lines()
        t:ok(#lines >= 5 and T.WhyText("weapon", {}) == "" and T.WhyText("short", { weapon = "nothing" }) == "weapon: nothing" and table.concat(lines, "\n"):find("SomeFrame", 1, true) ~= nil, "and it's in the lines")
    end)
end)
