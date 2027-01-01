-- Self-tests for what happens when one of Flow's unit frames breaks (Modules/Frames/Back.lua, UnitFrames.lua, Fade.lua): the game's own
-- comes back, only what broke goes, and each step does its part though another fails. Every test breaks something on purpose.
-- Same harness as Modules/Tests.lua. No secure frame is made: UF.NewButton gives plain ones, and everything that hides the game's frames or
-- has the game show a button is stood in for. Yours, if you use them, are put aside (UF.Fresh) and back.

local _, ns = ...
local with = ns.tests.With
local UF, FB, C, S, RF, AR = ns.unitFrames, ns.frameBack, ns.frameChoices, ns.plateSlim, ns.raidFrames, ns.auraArea

-- fn(w) with Flow Unit Frames on, in a world of its own. w: away (the game's names hidden now), back (given back, in order), said, noted,
-- how (button -> how it's shown), frames, fight and edit (set them: in a fight, in edit mode). Tests/FramesEdit.lua has it too.
local function world(fn)
    local w = { away = {}, back = {}, said = {}, noted = {}, how = {}, fight = false, later = 0 }
    local all, screen = {}, ns.db.screen
    ns.db.screen = { unitFrames = true }
    C.Forget()
    local undo, frames = UF.Fresh()
    local off = FB.off
    FB.off = {}
    w.frames = frames
    local stand = {
        { UF, "NewButton", function()
            local f = CreateFrame("Button", nil, UIParent)
            f:SetPoint("CENTER")
            all[#all + 1] = f
            return f
        end },
        { UF, "Watch", function(f, how) w.how[f.unit] = how; f:SetShown(how ~= "gone") end },
        { UF, "Handle", function() end }, { UF, "Ticks", function() end }, { UF, "Later", function() w.later = w.later + 1 end },
        { UF, "Fight", function() return w.fight end },
        { UF, "EditingNow", function() return w.edit == true end },
        { UF, "FadeGame", function(go, on) w.away = {}; for _, n in ipairs(go) do w.away[n] = on or nil end end },
        { UF, "FadeBack", function(names) for _, n in ipairs(names) do w.away[n] = nil; w.back[#w.back + 1] = n end end },
        { RF, "Base", function() end }, { RF, "Apply", function(on) w.raid = on; return on end }, { RF, "Away", function() w.raid = false end },
        { RF, "MakeSample", function() w.more = (w.more or 0) - 1; return w.more >= 0 end }, { RF, "ToFight", function() w.raidOut = true end },
        -- (Numbers of the test's own: the game may hide yours, and a text it wrote from a hidden number can't be read back. 26.53.259)
        { ns.nameTone, "Side", function(unit) return w.side and w.side(unit) or ns.nameTone.Soft(0, 1, 0) end },
        { UF, "Health", function() return 60, 100 end }, { UF, "Power", function() return 30, 100 end },
        { AR, "NewBox", function() error("none here") end },
        { ns.editPanes, "Follow", function() end },
        { FB, "Tell", function(words) w.said[#w.said + 1] = words end },
        { ns.fallBack, "Note", function(_, err) w.noted[#w.noted + 1] = tostring(err) end },
    }
    local can = AR.can
    local function nest(i)
        local s = stand[i]
        if not s then return fn(w) end
        with(s[1], s[2], s[3], function() nest(i + 1) end)
    end
    local ok, err = pcall(nest, 1)
    for _, f in ipairs(all) do
        if f.listen then f.listen:UnregisterAllEvents() end
        if f.draw then pcall(S.CastOver, f.draw); S.all[f.draw] = nil end
        f:Hide()
    end
    undo()
    AR.can, ns.db.screen, FB.off = can, screen, off
    C.Forget()
    if not ok then error(err, 0) end
end
ns.tests.FrameWorld = world
-- Flow HUD as it stands now: -> fn that puts it back (open or not, and its tab).
function ns.tests.HudWas()
    local P = ns.editPanes
    local on, key = P.Shown(), P.selected
    return function() if on then P.Show(key) else P.Close(); P.selected = key end end
end
-- What stands now, in words: for each kind, whose frame you see.
local function whose(w, unit, stock)
    return (w.how[unit] ~= nil and w.how[unit] ~= "gone" and "Flow's" or "") .. (w.away[stock] and "" or "the game's")
end
local function boom() error("broken on purpose") end

ns:Register("test", "unitframes broken: one that can't be made is the game's again, and only that one", function(t)
    world(function(w)
        local furnish = UF.Furnish
        with(UF, "Furnish", function(f, kind, unit) if kind == "target" then boom() end return furnish(f, kind, unit) end, UF.Apply)
        t:eq(whose(w, "target", "TargetFrame"), "the game's", "your target")
        t:eq(whose(w, "player", "PlayerFrame"), "Flow's", "you")
        t:eq(whose(w, "targettarget", "TargetFrameToT"), "Flow's", "its target")
        t:eq(whose(w, "party4", "PartyFrame"), "Flow's", "and the last of the party")
        t:ok(#w.said == 1 and w.said[1]:find("Your target", 1, true) ~= nil, "said once: " .. tostring(w.said[1]))
        t:ok(#w.noted == 1 and w.noted[1]:find("broken on purpose", 1, true) ~= nil, "and on the problems list")
        UF.Apply()
        t:ok(#w.said == 1 and not w.away.TargetFrame, "asked again: the same, and nothing more said")
        UF.SetShows("target", true)
        t:eq(whose(w, "target", "TargetFrame"), "Flow's", "ticked again, and whole now: Flow's")
    end)
end)

ns:Register("test", "unitframes broken: an error while it's placed, shown, heard or drawn gives that kind back", function(t)
    local ways = {
        placed = function(run) with(UF, "PlaceOf", function(unit) if unit == "target" then boom() end return 1 end, run) end,
        shown = function(run)
            local watch = UF.Watch
            with(UF, "Watch", function(f, how) if f.unit == "target" and how == "unit" then boom() end return watch(f, how) end, run)
        end,
        listening = function(run)
            local events = UF.EventsFor
            with(UF, "EventsFor", function(unit, ...) if unit == "target" then boom() end return events(unit, ...) end, run)
        end,
        drawn = function(run)
            local name = S.Name
            with(S, "Name", function(p, ...) if p.kind == "target" then boom() end return name(p, ...) end, run)
        end,
    }
    for way, broken in pairs(ways) do
        world(function(w)
            broken(UF.Apply)
            t:eq(whose(w, "target", "TargetFrame"), "the game's", way .. ": your target")
            t:eq(whose(w, "player", "PlayerFrame"), "Flow's", way .. ": you")
            t:eq(whose(w, "party1", "PartyFrame"), "Flow's", way .. ": your party")
            t:eq(#w.said, 1, way .. ": said once")
        end)
    end
end)

ns:Register("test", "unitframes broken: one of the party's breaks after others of it stood, and the whole party is the game's", function(t)
    world(function(w)
        with(UF, "PlaceOf", function(unit) if unit == "party3" then boom() end return 1 end, UF.Apply)
        for i = 1, 4 do t:eq(whose(w, "party" .. i, "PartyFrame"), "the game's", "party" .. i) end
        t:eq(whose(w, "target", "TargetFrame"), "Flow's", "your target")
    end)
end)

ns:Register("test", "unitframes broken: an event out of a fight puts Flow's away and the game's back at once", function(t)
    world(function(w)
        UF.Apply()
        t:ok(w.away.PlayerFrame and w.how.player == "unit", "Flow's stands")
        local f = w.frames.player
        with(UF, "Numbers", boom, function() f.listen:GetScript("OnEvent")(f.listen, "UNIT_HEALTH", "player") end)
        t:eq(whose(w, "player", "PlayerFrame"), "the game's", "you")
        t:eq(whose(w, "target", "TargetFrame"), "Flow's", "your target")
        t:ok(not f.plain and w.later == 1, "no plain bar, and the rest follows")
        t:eq(#w.said, 1, "said")
    end)
end)

ns:Register("test", "unitframes broken: in a fight the game's is in sight, and Flow's button stays with a plain bar until it's over", function(t)
    world(function(w)
        UF.Apply()
        local f = w.frames.player
        local function hurt() f.listen:GetScript("OnEvent")(f.listen, "UNIT_HEALTH", "player") end
        w.fight = true
        with(UF, "Watch", function() error("a secure button may not be shown or hidden in a fight") end, function()
            with(UF, "Numbers", boom, function()
                hurt(); hurt(); hurt()
            end)
        end)
        t:ok(not w.away.PlayerFrame and w.away.TargetFrame, "the game's own of you is asked back, no other")
        t:ok(f:IsShown() and f.plain and f.simple:IsShown(), "the button stays, a plain bar on it")
        t:near(f.draw:GetAlpha(), 0, 0.01, "without the broken drawing")
        local _, most = f.simple:GetMinMaxValues()
        t:ok(f.simple.name:GetText() == UnitName("player") and (ns.plateSquare.Hidden(most) or most == UnitHealthMax("player")), "it says who and has their health")
        t:ok(#w.said == 1 and w.said[1]:find("fight", 1, true) ~= nil and #w.noted == 1, "said once, noted once: nothing of it runs on. " .. #w.noted)
        t:ok(UF.pending, "the rest waits for the end of the fight")
        w.fight = false
        UF.Apply()
        t:eq(whose(w, "player", "PlayerFrame"), "the game's", "over: only the game's")
        UF.SetEnabled(true)
        t:ok(whose(w, "player", "PlayerFrame") == "Flow's" and not f.plain and not f.simple:IsShown(), "switched on again: Flow's, whole")
        t:near(f.draw:GetAlpha(), 1, 0.01, "and to be seen")
    end)
end)

ns:Register("test", "unitframes broken: giving back fails at one step, and the others are done all the same", function(t)
    world(function(w)
        UF.Apply()
        local f = w.frames.target
        local function fails(what, owner, key, check)
            FB.off = {}
            w.said, w.noted, w.away.TargetFrame, w.how.target = {}, {}, true, "unit"
            with(owner, key, boom, function() UF.Slip(f, "the first error") end)
            check(what)
            t:eq(FB.off.target, "the first error", what .. ": off, with the first error")
        end
        local function away(what) t:eq(w.how.target, "gone", what .. ": Flow's is away") end
        local function back(what) t:ok(not w.away.TargetFrame, what .. ": the game's is back") end
        local function said(what) t:eq(#w.said, 1, what .. ": it's said") end
        fails("the game's can't be given back", UF, "FadeBack", function(x) away(x); said(x) end)
        fails("Flow's can't be put away", UF, "Watch", function(x) back(x); said(x) end)
        fails("it can't be noted", ns.fallBack, "Note", function(x) back(x); away(x); said(x) end)
        fails("it can't be said", FB, "Tell", function(x) back(x); away(x) end)
        w.fight = true
        fails("no plain bar in a fight", FB, "Plain", function(x) back(x); said(x) end)
    end)
end)

ns:Register("test", "unitframes broken: what they all share breaks, and every one is the game's", function(t)
    world(function(w)
        UF.Apply()
        with(UF, "EditingNow", boom, UF.Apply)
        t:ok(next(w.away) == nil, "every one of the game's frames is back")
        t:ok(w.how.player == "gone" and w.how.target == "gone" and w.raid == false, "and none of Flow's stands")
        t:eq(#w.said, 1, "said once, not once for each")
        for _, name in ipairs(UF.STOCK) do
            local n = 0
            for _, got in ipairs(w.back) do if got == name then n = n + 1 end end
            t:eq(n, 1, name .. " given back")
        end
    end)
end)

ns:Register("test", "unitframes broken: what no frame hangs on costs none of them", function(t)
    local function still(what, owner, key)
        world(function(w)
            with(owner, key, boom, UF.Apply)
            t:ok(whose(w, "player", "PlayerFrame") == "Flow's" and whose(w, "party1", "PartyFrame") == "Flow's", what .. ": Flow's stand")
            t:ok(#w.noted > 0 and #w.said == 0, what .. ": noted")
        end)
    end
    still("the handles of edit mode", UF, "Handle")
    still("which buffs you give", ns.frameActs, "Mark")
    still("the samples in the window", ns.editPanes, "Follow")
    still("the look a few times a second", UF, "Ticks")
end)

ns:Register("test", "unitframes broken: the raid's can't be made, shown or given somebody: the game's raid frames come", function(t)
    world(function(w)
        with(RF, "Apply", boom, UF.Apply)
        t:ok(FB.off.raid and not w.away.CompactRaidFrameContainer and w.raid == false, "shown: the game's")
        t:eq(whose(w, "party1", "PartyFrame"), "Flow's", "your party is still Flow's")
    end)
    world(function(w)
        UF.Apply()
        t:ok(w.away.CompactRaidFrameContainer, "Flow's raid stands")
        with(UF, "Take", boom, function() RF.Given({ kind = "raid" }, "unit", "raid7") end)
        t:ok(FB.off.raid and not w.away.CompactRaidFrameContainer, "somebody comes and that breaks: the game's, and no error in the game's own header")
    end)
    world(function(w)
        local groups, failed = RF.groups, RF.failed
        RF.groups, RF.failed = {}, nil
        local ok, err = pcall(with, RF, "InRaid", function() return true end, function()
            UF.Apply()
            with(RF, "Make", boom, function() RF.Build(); RF.Build() end)
            t:ok((InCombatLockdown() or FB.off.raid) and #w.said <= 1, "made: told once, and no more tries")
        end)
        RF.groups, RF.failed = groups, failed
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "unitframes broken: an error in the drawing they share is that one frame's, one in a cast the cast bars'", function(t)
    world(function(w)
        UF.Apply()
        local place, mine = S.Place, w.frames.target.draw
        with(S, "Place", function(p, ...) if p == mine then boom() end return place(p, ...) end, function() t:runs("all drawn again", S.Again) end)
        t:ok(FB.off.target and not FB.off.player and not w.away.TargetFrame, "drawn again after a choice: your target's only")
        local L, f, now = ns.castLine, w.frames.player, GetTime()
        local bar = f.draw.cast
        f.reading.over = boom
        with(L, "running", { [bar] = f.reading }, function()
            f.reading.way, f.reading.finish, f.reading.start = "own", now * 1000 + 5000, now * 1000
            ns.fallBack.OnPurpose(function() t:runs("a look at the casts", L.Look, now) end)
            t:ok(L.running[bar] == nil and FB.Down("cast") and FB.off.player == nil, "a cast that breaks ends, and only the cast bars go")
        end)
    end)
end)

ns:Register("test", "unitframes broken: an icon the game asks for breaks, and it's the frame's it stands on", function(t)
    world(function(w)
        UF.Apply()
        local f = w.frames.player
        t:runs("the game's call", AR.GameIcon(true, f), {})             -- (nothing an icon could be made on)
        t:ok(FB.off.player ~= nil and not w.away.PlayerFrame, "the game's frame is back")
    end)
end)

ns:Register("test", "unitframes broken: what's said", function(t)
    local words = FB.Words("\"Your target\"", true, false)
    t:ok(words:find("WoW's own is back", 1, true) and not words:find("fight", 1, true), words)
    words = FB.Words("\"Your target\"", true, true)
    t:ok(words:find("plain bar", 1, true) and words:find("can't be clicked yet", 1, true), words)
    words = FB.Words("\"Your party's pets\"", false, false)
    t:ok(words:find("it's off", 1, true) and not words:find("WoW's own", 1, true), "none of the game's to come back: " .. words)
    t:ok(FB.Line():find("none", 1, true) ~= nil, "the diagnostics: none")
    FB.off.target = "x"
    t:ok(FB.Line():find("target (x)", 1, true) ~= nil, "and which: " .. FB.Line())
end)
