-- Diagnostics Claude can read from disk. WoW only lets addons write their
-- saved data (WTF\Account\<name>\SavedVariables\Flow.lua), and only writes it
-- on /reload, logout or exit. So Flow keeps:
--   FlowDB.diag.log       recent Flow errors and notable events (newest last)
--   FlowDB.diag.snapshot  what /flow api, nav why, rot why and key test say,
--                         taken automatically on every /reload and logout
-- /flow dump takes a snapshot now (then /reload to write it to disk).
-- Read it with tools\read-diag.ps1.

local _, ns = ...
local D = {}
ns.diag = D

local MAX_LINES = 400

local function db() return ns.db and ns.db.diag end

-- (26.52.8) What a self-test sets off isn't yours: "[nav] trip: you flew to Thunder Bluff, Mulgore, not Zoram'gar
-- Outpost, Ashenvale as the flight step had it: pickup:6565 isn't held first" was a test's made-up flight, and all but
-- 2 of the 60 log lines read-diag showed came from the run at that reload. The lines a test logs are taken out of
-- your log once it ends (D.TestLogBack, Tests.lua runOne) and kept apart in diag.testLog (the last D.TEST_KEEP),
-- except a blocked action: the game blamed Flow for it, whoever set it off.
D.TEST_KEEP = 60
D.KEEP_IN_LOG = { blocked = true }
local testOwn   -- the lines the test running now logged, in order
function ns:Log(category, msg)
    local d = db()
    if not d then return end
    local line = string.format("%s [%s] %s", date("%H:%M:%S"), category or "?", tostring(msg))
    local log = d.log
    if log[#log] == line then return end  -- don't flood with repeats
    log[#log + 1] = line
    if ns.tests and ns.tests.running and not D.KEEP_IN_LOG[category or ""] then
        testOwn = testOwn or {}
        testOwn[#testOwn + 1] = line
    end
    while #log > MAX_LINES do table.remove(log, 1) end
end
-- Pure: takes each line of own out of log once, the latest copy first. -> how many came out
function D.TakeOut(log, own)
    local n = 0
    for i = #(own or {}), 1, -1 do
        for j = #log, 1, -1 do
            if log[j] == own[i] then table.remove(log, j); n = n + 1; break end
        end
    end
    return n
end
-- After each test: its lines out of your log, into diag.testLog. -> how many
function D.TestLogBack()
    local own = testOwn
    testOwn = nil
    local d = db()
    if not (own and d and d.log) then return 0 end
    local n = D.TakeOut(d.log, own)
    d.testLog = d.testLog or {}
    for _, l in ipairs(own) do d.testLog[#d.testLog + 1] = l end
    while #d.testLog > D.TEST_KEEP do table.remove(d.testLog, 1) end
    return n
end

-- Runs Flow's check commands with chat output captured into a list.
-- Uses the game's print-handler hook (made for this), so nothing global is
-- replaced and the output doesn't appear in chat.
local function capture(fn)
    local lines = {}
    if not (getprinthandler and setprinthandler) then
        local ok, err = pcall(fn)
        if not ok then lines[#lines + 1] = "ERROR: " .. tostring(err) end
        lines[#lines + 1] = "(this client can't capture chat output)"
        return lines
    end
    local previous = getprinthandler()
    setprinthandler(function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        -- Strip colour codes so the file is easy to read.
        lines[#lines + 1] = (table.concat(parts, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end)
    local ok, err = pcall(fn)
    setprinthandler(previous)
    if not ok then lines[#lines + 1] = "ERROR: " .. tostring(err) end
    return lines
end

local clock = debugprofilestop

-- (26.53.66) One section read over frames (the snapshot after a login): its loops call D.Rest() between two things, never
-- inside a pcall, and it goes on in the next frame with room. What others print meanwhile isn't its own.
local reading
function D.Rest()
    if reading and coroutine.running() == reading.co and clock() - reading.t0 >= reading.share then coroutine.yield() end
end
-- -> step(share) -> its lines once it's whole, else nil; and the longest piece so far, ms
function D.Reader(fn)
    local r = { lines = {}, longest = 0 }
    r.co = coroutine.create(fn)
    return function(share)
        r.t0, r.share = clock and clock() or 0, share
        local got = capture(function()
            reading = r
            local ok, err = coroutine.resume(r.co)
            reading = nil
            if not ok then error(err, 0) end
        end)
        for _, l in ipairs(got) do r.lines[#r.lines + 1] = l end
        r.longest = math.max(r.longest, (clock and clock() or 0) - r.t0)
        return coroutine.status(r.co) == "dead" and r.lines or nil, r.longest
    end
end

-- `spread`: one check per frame, so the after-login snapshot never stalls
-- the game (all 13 checks plus the self-tests in one frame did). At logout
-- it runs all at once: the game writes the saved data straight after.
-- Each check's time goes in its heading, and a slow snapshot is logged.
-- Pure: the screen line. s: { pw, ph (the window in pixels), uiScale, useUiScale
-- (the game's settings), scale, effective (UIParent's), w, h (UIParent's size),
-- probe (a 52-wide frame's width as the game reads it back) }.
function D.ScreenText(s)
    local function n(v, f) return v and string.format(f or "%.3f", v) or "?" end
    return string.format("screen: window %sx%s pixels; UI scale setting %s (used: %s); UIParent scale %s, effective %s, size %sx%s; a 52-wide frame reads %s",
        n(s.pw, "%d"), n(s.ph, "%d"), tostring(s.uiScale or "?"), tostring(s.useUiScale or "?"), n(s.scale), n(s.effective),
        n(s.w, "%.1f"), n(s.h, "%.1f"), n(s.probe, "%.2f"))
end
local probe
function D.ScreenLines()
    local s = {}
    if GetPhysicalScreenSize then s.pw, s.ph = GetPhysicalScreenSize() end
    local cv = (C_CVar and C_CVar.GetCVar) or GetCVar
    if cv then
        local ok, v = pcall(cv, "uiScale"); s.uiScale = ok and v or nil
        local ok2, u = pcall(cv, "useUiScale"); s.useUiScale = ok2 and u or nil
    end
    if UIParent then
        s.scale, s.effective = UIParent:GetScale(), UIParent:GetEffectiveScale()
        s.w, s.h = UIParent:GetWidth(), UIParent:GetHeight()
        probe = probe or CreateFrame("Frame", nil, UIParent)
        probe:SetSize(52, 52)
        s.probe = probe:GetWidth()
    end
    local out = { D.ScreenText(s) }
    -- (0.35.547) Each frame Flow puts back, where it is, and whether the game keeps a copy.
    local SC = ns.screenChange
    if SC and SC.Lines then for i, l in ipairs(SC.Lines()) do if i > 1 then out[#out + 1] = l end end end
    return out
end

-- (26.52.78) taint.log, 27 Dec: "Execution tainted by Flow while reading field BottomRightCorner (<table: 000001d0...>)
-- - Backdrop.lua:230 SetupTextureCoordinates()". It names a table, not a frame. A frame Flow gives a border by the
-- game's BackdropTemplate has its corners written by Flow, and the game reads them when that frame changes size:
-- nothing to mend then. On a frame of the game's own it would be. So: every frame whose corner Flow wrote, where it was
-- made and its address, to match that line with.
-- Pure: one frame's line. f: { name, from (the file that made it), at (tostring of it) }.
function D.BackdropText(f)
    local at = tostring(f.at or "?"):gsub("^table: ", "")
    return string.format("  %s: made by %s <%s>", tostring(f.name or "no name"), tostring(f.from or "unknown"), at)
end
D.BACKDROP_MAX = 40
function D.BackdropLines()
    if not (EnumerateFrames and issecurevariable) then return { "this client can't list its frames" } end
    local out, seen, hits = {}, 0, 0
    local f = EnumerateFrames()
    while f and seen < 60000 do
        seen = seen + 1
        local okF, forbidden = pcall(f.IsForbidden, f)
        if okF and not forbidden and rawget(f, "BottomRightCorner") ~= nil then
            local secure, by = issecurevariable(f, "BottomRightCorner")
            if not secure and by == "Flow" then
                hits = hits + 1
                if hits <= D.BACKDROP_MAX then
                    local okN, name = pcall(function() return f:GetDebugName() end)
                    local okS, from = pcall(function() return f:GetSourceLocation() end)
                    out[#out + 1] = D.BackdropText({ name = okN and name or nil, from = okS and from or nil, at = tostring(f) })
                end
            end
        end
        f = EnumerateFrames(f)
    end
    table.insert(out, 1, string.format("%d frame(s) looked at; %d with a border corner Flow wrote (made by Flow's own files: harmless; by a file of the game's: a taint to mend)", seen, hits))
    return out
end

-- (26.52.104) What a reload needn't wait for. Counting every point you ever walked by zone was 80 ms of each one, for
-- an answer that hardly moves in a session. key: its name; fn() -> the answer. While leaving, the one worked out
-- earlier this session (the diagnostics after login do) is given, with when. -> the answer, "16:22:36" or nil
local once = {}
function D.Once(key, fn, leaving)
    if leaving == nil then leaving = ns.loggingOut end
    local e = once[key]
    if leaving and e then return e[1], e[2] end
    local got = fn()
    once[key] = { got, date("%H:%M:%S") }
    return got, nil
end
-- And on a release, a section that took this long after login is kept as it was read then: a player's reload isn't
-- the place for it. A developer install reads all of them again: Claude works from those.
D.HEAVY = 15   -- ms
D.RESTS = { drops = true, walks = true, leftovers = true }   -- (their loops rest: only their pieces count)
D.FRESH = { problems = true, tests = true, reload = true, pauses = true, turns = true }   -- (always as they are now)
D.heavy = {}   -- { [section] = { lines, at, ms } }
-- (26.53.66) "About 13 s after a load, one frame of 100 ms": the snapshot after a login read a section a frame, and some are
-- far more than a frame's. That snapshot is only there for a game that never got to write the one it takes as you leave. So a
-- section whose longest piece was over D.PIECE ms the last time isn't read while you play.
D.PIECE = 8
D.LEAVE_MS = 150   -- a release: as much of those as a reload has time for
function D.TooLong(took) return (took or 0) > D.PIECE end
-- (26.53.68) What a section is taken to need, from the time before and this one, as you leave. What it has worked out once it
-- keeps, so as you leave it's quick, and after the next login it was read while you played, for 62 ms: a dear one is taken for
-- cheap only once it has been cheap many times.
D.CHEAPER = 0.95
function D.TookNow(before, ms) return math.max(ms, (before or 0) * D.CHEAPER) end
-- (26.53.54) What's read when leaving has to be quick (ReloadTime.lua RT.Short): each next to nothing. The rest is said to
-- be left out, or told as it was read after login.
D.QUICK = { screen = true, loading = true, problems = true, ["first up"] = true, ["start up"] = true, pauses = true, turns = true, inside = true, tests = true, reload = true }
function D.CutLines(why, kept)
    if kept then return D.KeptLines(kept) end
    return { "(left out: you left " .. why .. ")" }
end
-- Pure: a section's kept lines, saying so.
function D.KeptLines(e)
    local out = { string.format("(read at %s, soon after login: it takes %.0f ms, and a reload shouldn't wait for it. /flow dump reads it now.)", e.at, e.ms) }
    for _, l in ipairs(e.lines) do out[#out + 1] = l end
    return out
end

function D:Snapshot(reason, spread)
    local d = db()
    if not d then return end
    D.gen = (D.gen or 0) + 1
    local gen = D.gen
    local c = ns.commands
    local _, class = UnitClass("player")
    local out = { "taken " .. date("%Y-%m-%d %H:%M:%S") .. " (" .. (reason or "?") .. ")",
                  "character " .. tostring(UnitName("player")) .. " (" .. tostring(class) .. ")"
                      .. ", version " .. (ns.Version and ns.Version() or "?") .. ", level " .. tostring(UnitLevel("player"))
                      .. ", zone " .. tostring(GetZoneText and GetZoneText()) }
    -- (26.52.62: said, or a quest log of empty quests reads as quests not begun.)
    if ns.testRun and ns.testRun.Gone() then out[2] = out[2] .. ", " .. ns.testRun.GONE end
    -- (26.52.47) Kept from the start as the session ends, and filled as it goes: the game stopped the self-tests in
    -- one, and had it gone further up than that, the whole snapshot would have been the one from before.
    local dev = D:IsDev()
    if dev then out[3] = ns.testRun and ns.testRun.Top() or nil end
    local half = ns.halfLoad.Line()   -- (26.53.233: for everybody, and before anything else is read)
    if half then out[3] = half end
    if not spread then d.snapshot = out end
    local short = ns.loggingOut and ns.reloadTime.Short() or nil
    if short then out[2] = out[2] .. ", CUT SHORT: you left " .. short .. ", so the reload was kept quick (/flow dump, then /reload, has the rest)" end
    local checks = {
        -- (0.35.544) The screen and the game's UI scale: six size tests once read every
        -- frame 1.08 times the size Flow gave it; this says whether the scale or the
        -- window changed.
        { "screen", function() for _, l in ipairs(D.ScreenLines()) do print(l) end end },
        { "loading", function()   -- (0.35.771; the price history's line: 0.35.772)
            print(D.LoadLine(ns.loadClock, ns.auction and ns.auction.Known and ns.auction:Known() or nil))
            if ns.auction and ns.auction.HistoryLine then print(ns.auction.HistoryLine()) end
        end },
        { "problems", function() if ns.problems then for _, l in ipairs(ns.problems.Lines()) do print(l) end end end },
        -- (26.53.54: what came up in the first frame and what the game allowed, what began after it, and every pause.)
        { "first up", function() for _, l in ipairs(ns.firstUp.Lines()) do print(l) end end },
        { "start up", function() for _, l in ipairs(ns.startUp.Lines()) do print(l) end end },
        { "pauses", function() for _, l in ipairs(ns.pauses.Lines()) do print(l) end end },
        { "turns", function() for _, l in ipairs(ns.turns.Lines()) do print(l) end end },   -- (26.53.66: Turns.lua)
        -- (26.53.85: what your stays in dungeons cost. In "perf" only, a reload in there left them out, the very ones to read.)
        { "inside", function()
            for _, l in ipairs(ns.insidePause.Lines()) do print(l) end
            for _, l in ipairs(ns.pullReady.Lines()) do print(l) end
        end },
        { "api", function() c.api("") end },
        { "nav why", function() c.nav("why") end },
        { "places", function() if c.places then c.places() end end },
        -- At logout the game reports nothing as castable (health 0/0), so the
        -- rotation check from while you were playing is the one kept.
        { "rot why", function()
            if reason == "reload or logout" and D.lastRot then
                print("(read while playing, at " .. D.lastRot.at .. ")")
                for _, l in ipairs(D.lastRot.lines) do print(l) end
            else c.rot("why") end
        end },
        { "key test", function() c.key("test") end },
        { "party", function() c.party("") end },
        { "gear why", function() c.gear("why") end },
        { "upgrades", function() if c.upgrades then c.upgrades() end end },   -- (0.35.629: Gear/UpgradeNotice.lua)
        { "inventory", function() if c.inventory then c.inventory("") end end },
        { "bag room", function() if c.bagroom then c.bagroom() end end },   -- (0.35.639: BagRoom.lua)
        { "materials", function() if ns.materials then for _, l in ipairs((ns.materials.Lines())) do print(l) end end end },   -- (0.35.654: Materials.lua)
        { "crates", function() if ns.crates then for _, l in ipairs(ns.crates.Lines()) do print(l) end end end },   -- (0.35.654: Crates.lua)
        { "writs", function() for _, l in ipairs(ns.writs.Lines()) do print(l) end end },   -- (26.53.133: Quests/Writs.lua)
        { "hand-in first", function() for _, l in ipairs(ns.handFirst.Lines()) do print(l) end end },   -- (26.53.166: Quests/HandFirst.lua)
        { "craft bank", function() if ns.craftBank then for _, l in ipairs(ns.craftBank.Lines()) do print(l) end end end },   -- (26.51.28: CraftBank.lua)
        { "craft in a form", function() if ns.craftForm then for _, l in ipairs(ns.craftForm.Lines()) do print(l) end end end },   -- (26.53.90: CraftForm.lua)
        { "buy steps", function() if ns.buySteps then for _, l in ipairs(ns.buySteps.Lines()) do print(l) end end end },   -- (26.52.30: BuySteps.lua)
        { "shop ahead", function() for _, l in ipairs(ns.shopAhead.Lines()) do print(l) end end },   -- (26.53.189: ShopAhead.lua)
        { "vendor buying", function() if ns.vendorBuy then for _, l in ipairs(ns.vendorBuy.Lines()) do print(l) end end end },   -- (26.53.92: VendorBuy.lua)
        { "route keeps", function() if ns.routeKeep then for _, l in ipairs(ns.routeKeep.Lines()) do print(l) end end end },   -- (26.52.4: RouteKeep.lua)
        { "bag sweep", function() if ns.bagSweep then for _, l in ipairs(ns.bagSweep.Lines()) do print(l) end end end },   -- (26.52.11: BagSweep.lua: the best of each kind, every bank item's verdict)
        { "bank bags", function() if ns.bankBags then for _, l in ipairs(ns.bankBags.Lines()) do print(l) end end end },   -- (26.52.119: BankBags.lua: the bank's bags, what goes in, what this client says)
        { "vendor sales", function() if ns.salesLog then for _, l in ipairs(ns.salesLog.Lines()) do print(l) end end end },   -- (26.52.119: SalesLog.lua: the last 200 and why)
        { "sell choices", function() if ns.sellChoice then for _, l in ipairs(ns.sellChoice.Lines()) do print(l) end end end },   -- (26.53.106: SellChoice.lua: each lasting choice, by what click and when)
        { "use now", function() for _, l in ipairs(ns.useNow.Lines()) do print(l) end end },   -- (26.53.109: UseNow.lua: what has the (o) in your bags, and why)
        { "how you got it", function() if ns.howGot then for _, l in ipairs(ns.howGot.Lines()) do print(l) end end end },   -- (26.53.94: HowGot.lua: counts, no names)
        { "kept worth selling", function() if ns.keptWorth then for _, l in ipairs(ns.keptWorth.Lines()) do print(l) end end end },   -- (26.51.10: KeptWorth.lua)
        { "prof plan", function() c.professions("plan") end },
        { "professions mode", function()   -- (26.52.3: ProfFocus.lua, FishSpots.lua)
            for _, m in ipairs({ ns.profFocus or false, ns.fishSpots or false }) do
                if m then for _, l in ipairs(m.Lines()) do print(l) end end
            end
        end },
        { "profession choices", function() if ns.profChoice and ns.profChoice.DiagLines then for _, l in ipairs(ns.profChoice.DiagLines()) do print(l) end end end },   -- (0.35.1040: ProfChoice.lua)
        { "held materials", function() if ns.heldMats then for _, l in ipairs(ns.heldMats.Lines()) do print(l) end end end },   -- (0.35.952: HeldMats.lua)
        { "skills", function()   -- (26.53.185: and each run Flow started, CraftCap.lua)
            if c.skills then c.skills("") end
            for _, l in ipairs(ns.craftCap.Lines()) do print(l) end
        end },
        { "recipes read", function() if ns.recipes and ns.recipes.Lines then for _, l in ipairs(ns.recipes.Lines(nil, time())) do print(l) end end end },   -- (0.35.922: Recipes.lua)
        { "talents", function() c.talents("dump") end },
        { "spell reagents", function() if ns.spellReagents then for _, l in ipairs(ns.spellReagents.Lines()) do print(l) end end end },   -- (26.52.79: SpellReagents.lua: what each spell's tooltip says it takes)
        { "trainer", function() if ns.trainerAdvice and ns.trainerAdvice.Lines then for _, l in ipairs(ns.trainerAdvice.Lines()) do print(l) end end end },   -- (0.35.1032: Advisor/Builtins.lua)
        { "class training", function() if ns.trainTrip then for _, l in ipairs(ns.trainTrip.Lines()) do print(l) end end end },   -- (26.52.82: Nav/TrainTrip.lua: every trainer weighed)
        { "mount", function() if ns.mounts and ns.mounts.Lines then for _, l in ipairs(ns.mounts.Lines()) do print(l) end end end },   -- (26.52.65: riding's price and where it's from, what the trainer listed: Nav/Mounts.lua)
        { "fights", function() c.fights("") end },
        { "choices", function() if c.choices then c.choices("") end end },
        { "press audit", function() if c.audit then c.audit("") end end },
        { "presses of buttons 2 to 4", function() for _, l in ipairs(ns.audit.PressLines()) do print(l) end end },   -- (26.52.25)
        { "spell ranks", function() if ns.ranks and ns.ranks.Lines then for _, l in ipairs(ns.ranks.Lines()) do print(l) end end end },   -- (26.51.18: which press a lower rank came from)
        { "game buttons", function() if c.buttons then c.buttons("") end end },
        { "world map", function()
            local M = ns.mapOverlay
            if M and M.Lines then for _, l in ipairs(M.Lines()) do print(l) end end
        end },
        { "clicks", function() if c.clicks then c.clicks("") end end },
        { "gates", function() if c.gates then c.gates("") end end },
        { "rides", function() if c.rides then c.rides("") end end },
        { "crossings", function() if c.crossings then c.crossings("") end end },
        { "hearthstone", function() if ns.hearthWhere then for _, l in ipairs(ns.hearthWhere.Lines()) do print(l) end end end },   -- (HearthWhere.lua)
        { "dungeon map", function() if c.dungeonmap then c.dungeonmap("print") end end },
        { "dungeon tracker", function() if ns.dungeonTracker then for _, l in ipairs(ns.dungeonTracker.Lines()) do print(l) end end end },   -- (0.35.916: DungeonTracker.lua)
        { "left in a dungeon", function() for _, l in ipairs(ns.dungeonLeft.Lines()) do print(l) end end },   -- (26.52.120: DungeonLeft.lua, DungeonPickups.lua)
        { "minimap tiles", function() if ns.mapTiles then for _, l in ipairs(ns.mapTiles.Lines()) do print(l) end end end },   -- (0.35.633: MapTiles.lua)
        { "tab complete", function() for i, l in ipairs(ns.tabComplete and ns.tabComplete.Lines() or {}) do if i == 1 then ns:Print(l) else print(l) end end end },
        { "minimap tracking", function() if c.tracking then c.tracking("") end end },
        { "quest levels", function() if c.questlevels then c.questlevels("") end end },
        { "legs", function() if c.legs then c.legs("") end end },
        { "areas", function() if c.areas then c.areas("") end end },
        { "area spots", function() if ns.areaHop and ns.areaHop.SpotLines then for _, l in ipairs(ns.areaHop.SpotLines()) do print(l) end end end },   -- (0.35.984: AreaHop.lua)
        { "areas pointed at", function() if ns.areaTip then for _, l in ipairs(ns.areaTip.DiagLines()) do print(l) end end end },   -- (AreaTip.lua)
        { "overlap", function() if c.overlap then c.overlap("") end end },
        { "escorts and givers", function() if c.escorts then c.escorts("") end end },   -- (0.35.860: Escorts.lua, WhoGives.lua)
        { "started quests", function() for _, l in ipairs(ns.startedLog.Lines()) do print(l) end end },   -- (26.53.232: StartedLog.lua: waves, uses of its thing, why it failed)
        { "transit", function() if c.transit then c.transit("") end end },
        { "drops seen", function() if ns.dropLog then for _, l in ipairs(ns.dropLog.Lines()) do print(l) end end end },   -- (0.35.646: DropLog.lua)
        { "skinning", function() if ns.skinLog then for _, l in ipairs(ns.skinLog.Lines()) do print(l) end end end },   -- (SkinLog.lua)
        { "quicker way", function() if ns.betterRoute then for _, l in ipairs(ns.betterRoute.Lines()) do print(l) end end end },   -- (0.35.636: BetterRoute.lua)
        { "route changes", function() if ns.routeWatch then for _, l in ipairs(ns.routeWatch.Lines()) do print(l) end end end },   -- (0.35.704: RouteWatch.lua)
        { "quests ahead", function() if ns.projection then for _, l in ipairs(ns.projection.Lines()) do print(l) end end end },   -- (0.35.821: Projection.lua)
        { "xp bonuses", function() if ns.boons then for _, l in ipairs(ns.boons.Lines()) do print(l) end end end },   -- (0.35.939: Boons.lua)
        { "borders", function() for _, l in ipairs(D.BackdropLines()) do print(l) end end },   -- (26.52.78: for taint.log's Backdrop lines)
        { "top bar", function() if ns.infoBar and ns.infoBar.Lines then for _, l in ipairs(ns.infoBar.Lines()) do print(l) end end end },   -- (0.35.1051: InfoBar.lua)
        { "look ahead", function() if ns.lookAhead then for _, l in ipairs(ns.lookAhead.Lines()) do print(l) end end end },   -- (26.52.114)
        { "elite areas", function() if ns.eliteAreas then for _, l in ipairs(ns.eliteAreas.Lines()) do print(l) end end end },   -- (26.52.127: EliteAreas.lua)
        { "rare drops", function() if ns.rareDrops then for _, l in ipairs(ns.rareDrops.DiagLines()) do print(l) end end end },   -- (26.53.5: RareDrops.lua)
        { "broken promises", function() if ns.routeWatch and ns.routeWatch.PromiseLines then for _, l in ipairs(ns.routeWatch.PromiseLines()) do print(l) end end end },   -- (0.35.775)
        { "first 30 seconds", function() for _, l in ipairs(ns.routeReady.Lines()) do print(l) end end },   -- (26.53.236: RouteReady.lua)
        { "logout and login", function() if ns.loginPromise and ns.loginPromise.Lines then for _, l in ipairs(ns.loginPromise.Lines()) do print(l) end end end },   -- (0.35.927: LoginPromise.lua)
        { "quest icons", function() if ns.questIcons then for _, l in ipairs(ns.questIcons.Lines()) do print(l) end end end },   -- (0.35.722: QuestIcons.lua)
        { "flight routes", function() if ns.flightNet and ns.flightNet.Lines then for _, l in ipairs(ns.flightNet.Lines()) do print(l) end end end },   -- (0.35.641)
        { "flight paths to learn", function() if ns.flightPaths and ns.flightPaths.Lines then for _, l in ipairs(ns.flightPaths.Lines()) do print(l) end end end },   -- (0.35.764)
        { "flight step", function() if ns.flightStep and ns.flightStep.Lines then for _, l in ipairs(ns.flightStep.Lines()) do print(l) end end end },   -- (0.35.807: FlightStep.lua)
        { "route settling", function() if ns.routeSettle and ns.routeSettle.Lines then for _, l in ipairs(ns.routeSettle.Lines()) do print(l) end end end },   -- (0.35.852: RouteSettle.lua)
        { "on a flight", function() if ns.aloftPlan and ns.aloftPlan.Lines then for _, l in ipairs(ns.aloftPlan.Lines()) do print(l) end end end },   -- (0.35.1016: AloftPlan.lua)
        { "slow plans", function() if ns.planner and ns.planner.SlowLines then for _, l in ipairs(ns.planner.SlowLines()) do print(l) end end end },   -- (0.35.949: Planner.lua P.NoteSlow)
        { "custom route", function() if c.focus then c.focus("") end end },
        { "game pin", function() if c.gamepin then c.gamepin("") end end },
        { "menu sections", function() if c.menusections then c.menusections("") end end },
        { "height", function() if c.height then c.height("") end end },
        { "quest items", function() if c.questitems then c.questitems("") end end },
        { "quest bags", function() if c.questbags then c.questbags("") end end },
        { "quest data", function() if c.questdata then c.questdata("") end end },
        { "events", function() if ns.events then for _, l in ipairs(ns.events.Lines()) do print(l) end end end },   -- (0.35.793: Events.lua)
        { "new quests", function() if ns.newQuests then for _, l in ipairs(ns.newQuests.Lines()) do print(l) end end end },   -- (0.35.793: NewQuests.lua)
        { "auto accept", function() if ns.autoTurnIn and ns.autoTurnIn.Lines then for _, l in ipairs(ns.autoTurnIn.Lines()) do print(l) end end end },   -- (0.35.826: AutoTurnIn.lua)
        { "off the route", function() if ns.whyOff then for _, l in ipairs(ns.whyOff.Lines()) do print(l) end end end },   -- (26.52.84: WhyOff.lua)
        { "offered, not a step", function() if ns.offRoute then for _, l in ipairs(ns.offRoute.Lines()) do print(l) end end end },   -- (26.52.17: OffRoute.lua)
        { "quests coming up", function() if ns.quests and ns.quests.ComingLines then for _, l in ipairs(ns.quests.ComingLines()) do print(l) end end end },   -- (26.53.70: QuestData.lua)
        { "lead-ins", function() if ns.leadIns then for _, l in ipairs(ns.leadIns.Lines()) do print(l) end end end },   -- (LeadIns.lua)
        { "shared quests", function() if ns.questShare and ns.questShare.Lines then for _, l in ipairs(ns.questShare.Lines()) do print(l) end end end },   -- (0.35.950: QuestShare.lua)
        { "quest log", function() if ns.questHere then for _, l in ipairs(ns.questHere.Lines()) do print(l) end end end },   -- (26.52.91: QuestHere.lua)
        { "dropped for now", function() for _, l in ipairs(ns.forNow.Lines()) do print(l) end end },   -- (ForNow.lua)
        { "tidy", function() if ns.tidy and ns.tidy.Lines then for _, l in ipairs(ns.tidy.Lines()) do print(l) end end end },   -- (0.35.950: Tidy.lua)
        { "quest text", function() if ns.questText then for _, l in ipairs(ns.questText.Lines()) do print(l) end end end },   -- (26.52.26: QuestText.lua)
        { "reputation", function() if ns.repGood then for _, l in ipairs(ns.repGood.DiagLines()) do print(l) end end end },   -- (RepGood.lua)
        { "rival quests", function() if ns.rivals and ns.rivals.Lines then for _, l in ipairs(ns.rivals.Lines()) do print(l) end end end },   -- (0.35.844: Rivals.lua)
        { "quest mobs' sides", function() if ns.mobSides then for _, l in ipairs(ns.mobSides.Lines()) do print(l) end end end },   -- (26.52.41: MobSides.lua)
        { "repeatables", function() if c.repeatables then c.repeatables("") end end },
        { "dungeon quests", function() if c.dungeonquests then c.dungeonquests("") end end },
        { "quest journal", function() if c.journal then c.journal("25") end end },
        { "banker", function() if c.banker then c.banker("") end end },
        { "kept gear's tooltips", function() if ns.gear and ns.gear.TipReport then for _, l in ipairs(ns.gear.TipReport()) do print(l) end end end },   -- (26.52.80: TipLines.lua)
        { "gear set icons", function() if c.setsicons then c.setsicons("") end end },
        { "keep sets", function() if c.keepsets then c.keepsets("") end end },
        { "set copies", function() if c.sets then c.sets("") end end },
        { "paths", function() if c.paths then c.paths("") end end },   -- (0.35.553: walked paths, MapPaths.lua)
        { "walks", function() if ns.walks then for _, l in ipairs(ns.walks.Lines()) do print(l) end end end },   -- (0.35.630: Walks.lua)
        { "trail levels", function() for _, l in ipairs(ns.trailLevels.Lines()) do print(l) end end },   -- (26.53.170: TrailLevels.lua)
        { "drops", function() if ns.drops then for _, l in ipairs(ns.drops.Lines()) do print(l) end end end },   -- (0.35.728: Drops.lua)
        { "button jobs", function() if c.jobs then c.jobs("print") end end },
        { "developer mode", function() if ns.devMode and ns.devMode.Lines then for _, l in ipairs(ns.devMode.Lines()) do print(l) end end end },   -- (0.35.1044: DevMode.lua)
        { "gear set marks", function() if ns.setMarks and ns.setMarks.Lines then for _, l in ipairs(ns.setMarks.Lines()) do print(l) end end end },   -- (0.35.1044: SetMarks.lua)
        { "button plan", function() if ns.buttonPlan then for _, l in ipairs(ns.buttonPlan.Lines()) do print(l) end end end },   -- (0.35.576)
        -- (0.35.983: the fight's spells in priority order, the ring, the pet: FightOrder.lua, FightMark.lua, PetSend.lua)
        { "fight order", function()
            if ns.fightOrder then for _, l in ipairs(ns.fightOrder.Lines()) do print(l) end end
            if ns.fightMark then for _, l in ipairs(ns.fightMark.Lines()) do print(l) end end
            if ns.pressFace then for _, l in ipairs(ns.pressFace.Lines()) do print(l) end end
            if ns.swingEdge then for _, l in ipairs(ns.swingEdge.Lines()) do print(l) end end   -- (0.35.1044)
        end },
        { "spell queue", function() for _, l in ipairs(ns.spellQueueLog.Lines()) do print(l) end end },   -- (26.53.62: presses the game kept or lost, how long its window is: SpellQueueLog.lua)
        { "cast bar", function() for _, l in ipairs(ns.castBar.Lines()) do print(l) end end },   -- (26.53.272)
        { "emergency heals", function() for _, l in ipairs(ns.emergencyHeals.Lines()) do print(l) end end },   -- (26.52.117)
        { "pet", function() if ns.petSend then for _, l in ipairs(ns.petSend.Lines()) do print(l) end end end },
        { "button pins", function() if ns.buttonPins then for _, l in ipairs(ns.buttonPins.Lines()) do print(l) end end end },   -- (0.35.879: presses you gave a spell, ButtonPins.lua)
        { "what the buttons are used for", function() for _, l in ipairs(ns.useCount.Lines()) do print(l) end end },   -- (26.53.315: UseCount.lua)
        { "shown once", function() for _, l in ipairs(ns.shownOnce.Lines()) do print(l) end end },   -- (26.53.315: ShownOnce.lua)
        { "situations", function() if ns.situations then for _, l in ipairs(ns.situations.Lines()) do print(l) end end
            if ns.formFollow then for _, l in ipairs(ns.formFollow.Lines()) do print(l) end end   -- (0.35.1044)
            if ns.buttonsView and ns.buttonsView.FitLines then for _, l in ipairs(ns.buttonsView.FitLines()) do print(l) end end
            if ns.textFit then for _, l in ipairs(ns.textFit.Lines()) do print(l) end end end },   -- (0.35.990: Situations.lua; 26.52.1: button words, TextFit.lua)
        { "fight tuning", function() if c.adapt then c.adapt("") end end },   -- (0.35.590: Adapt.lua)
        { "profession arrow", function() if ns.nav and ns.nav.ProfArrowLines then for _, l in ipairs(ns.nav.ProfArrowLines()) do print(l) end end end },   -- (0.35.597)
        { "professions here", function() if ns.zoneGather then for _, l in ipairs(ns.zoneGather.Lines()) do print(l) end end end },   -- (26.52.108: ZoneGather.lua)
        { "gather spots", function() if ns.gatherSpots then for _, l in ipairs(ns.gatherSpots.Lines()) do print(l) end end end },   -- (0.35.616)
        { "speed", function() if ns.fightSpeed then for _, l in ipairs(ns.fightSpeed.Lines()) do print(l) end end end },   -- (0.35.756: Fight/Speed.lua)
        { "look", function() if ns.look then for _, l in ipairs(ns.look.Lines()) do print(l) end end end },   -- (0.35.741: Look.lua)
        { "cultivation", function() if ns.cultivation then for _, l in ipairs(ns.cultivation.Lines()) do print(l) end end end },   -- (0.35.739: Cultivation.lua)
        { "heal targets", function()   -- (0.35.622: who each button's heals go on, and the game's auto self cast)
            local J = ns.buttons
            if not J then return end
            local parts = {}
            for b = 1, J.Count() do parts[#parts + 1] = string.format("button %d: %s", b, tostring(J.HealUnit(b))) end
            print("Flow: heals go on (auto: your friendly target, else you): " .. table.concat(parts, ", ") .. "; the game's auto self cast: " .. tostring(J.AutoSelfCast()))
        end },
        { "gathering", function()   -- (0.35.606: does the game name the herb or vein in front of you?)
            local X = ns.actions
            local o = X and X.SoftObject and X.SoftObject()
            print(string.format("Flow: gathering: the game has named a node in front of you: %s; in front now: %s; Gather on the key: %s", tostring(ns.db.actions and ns.db.actions.softSeen == true),
                o and string.format("%s (%s)", tostring(o.name), o.object and "an object" or tostring(o.guid and "a unit" or "kind not said")) or "nothing",
                (ns.db.actions and ns.db.actions.softSeen) and "only with a node in front" or "at the step (not known yet)"))
        end },
        { "hide to eat", function() if c.hideeat then c.hideeat("") end end },
        { "experiments", function() if c.exp then c.exp("") end end },
        { "facts", function() if c.facts then c.facts("") end end },
        { "leftovers", function() if c.leftovers then c.leftovers("") end end },
        { "auctions", function() if c.auctions then c.auctions("") end end },
        { "auction visit", function() if ns.auction and ns.auction.VisitLines then for _, l in ipairs(ns.auction.VisitLines()) do print(l) end end end },   -- (0.35.1053: each search of the last visits and what came of it, Auction.lua AH.Note)
        { "auction house actions", function() if ns.buyLog then for _, l in ipairs(ns.buyLog.Lines()) do print(l) end end end },   -- (26.51.41: each buy press, search, quote and payment with its time, the scans' times, the game's errors: BuyLog.lua)
        { "quests to learn something", function() for _, l in ipairs(ns.learnQuest.Lines()) do print(l) end end },   -- (26.53.17: LearnQuest.lua)
        { "money mode", function() if ns.moneyMode then for _, l in ipairs(ns.moneyMode.Lines()) do print(l) end end end },   -- (0.35.657: MoneyMode.lua)
        { "clean map", function() if ns.cleanMap then for _, l in ipairs(ns.cleanMap.Lines()) do print(l) end end end },   -- (0.35.682: CleanMap.lua)
        { "health fade", function() if c.healthfade then c.healthfade("") end end },
        { "trader", function() if c.trader then c.trader("") end end },
        { "trades", function() if c.trades then c.trades("") end end },
        { "posts", function() if ns.postLog then for _, l in ipairs(ns.postLog.Lines()) do print(l) end end end },   -- (0.35.919: each post, its book and what became of it, PostLog.lua)
        { "learned prices", function() if ns.priceLearn then for _, l in ipairs(ns.priceLearn.Lines()) do print(l) end end end },   -- (26.52.69: PriceLearn.lua)
        { "market", function() if ns.market then for _, l in ipairs(ns.market.Lines()) do print(l) end end end },   -- (0.35.923: what sells, who sells it, how soon we were undercut: Market.lua)
        { "farming", function()   -- (0.35.932: loot and time by zone, priced today: FarmLog.lua; 26.53.16: what makes the most gold an hour: GoldHour.lua)
            if ns.farmLog then for _, l in ipairs(ns.farmLog.Lines()) do print(l) end end
            if ns.goldHour then for _, l in ipairs(ns.goldHour.Lines()) do print(l) end end
        end },
        { "gold plan", function()   -- (26.53.53: what Flow Auctions' Gold view tells you to do, and the farm it chose; by what the sections before it worked out: GoldPlan.lua)
            for _, l in ipairs(ns.goldPlan.Lines(ns.goldHour.lined, ns.moneyMode and ns.moneyMode.listed)) do print(l) end
            ns.goldHour.lined = nil
            if ns.moneyMode then ns.moneyMode.listed = nil end
        end },
        { "mailbox", function() if c.mail then c.mail("") end end },   -- (0.35.666: Ledger.lua L.MailLines)
        { "deaths", function() if ns.deaths then for _, l in ipairs(ns.deaths.Lines()) do print(l) end end end },
        { "pull", function() if ns.pullRecord then for _, l in ipairs(ns.pullRecord.Lines()) do print(l) end end end },   -- (0.35.866: what each button held at each pull, PullRecord.lua)
        { "no fight", function() if ns.noFight then for _, l in ipairs(ns.noFight.Lines()) do print(l) end end end },   -- (0.35.880: spells kept off a fight's presses, NoFight.lua)
        { "forms without a list", function() if ns.formsNoList then for _, l in ipairs(ns.formsNoList.Lines()) do print(l) end end end },   -- (0.35.881: FormsNoList.lua)
        { "after a fight", function() if ns.afterFight then print(ns.afterFight.Line()) end end },   -- (0.35.877: the buttons kept up after a fight, AfterFight.lua)
        { "fallen back", function() for _, l in ipairs(ns.fallBack.Lines()) do print(l) end end },   -- (26.53.171: what errors of Flow's gave back to the game, FallBack.lua)
        { "after this fight", function() if ns.afterCombat then print(ns.afterCombat.Line()); for _, l in ipairs(ns.gearWait.Lines()) do print(l) end end end },   -- (26.51.47: key and button changes asked for in a fight, AfterCombat.lua)
        { "places: the quest data", function() for _, l in ipairs(ns.services.Lines()) do print(l) end end },   -- (26.53.159: how far the one pass over its people came, Nav/Services.lua)
        { "places with two services", function() if ns.serviceSwap then for _, l in ipairs(ns.serviceSwap.Lines()) do print(l) end end end },   -- (0.35.1012: a bank that's sometimes an auctioneer, Nav/ServiceSwap.lua)
        { "rest after a fight", function() if ns.restWhy then for _, l in ipairs(ns.restWhy.Lines()) do print(l) end end end },   -- (0.35.948: was food offered, where, or why not: RestWhy.lua)
        { "your buffs", function() if ns.buffButton and ns.buffButton.BuffLines then for _, l in ipairs(ns.buffButton.BuffLines()) do print(l) end end end },   -- (0.35.956: each buff of yours, on or off, due or why not; what was read of your group's)
        { "second key", function() if c.carekeys then c.carekeys("") end end },
        { "power bars", function() if c.powerbar then c.powerbar("") end end },
        { "stops", function() if c.stops then c.stops("") end end },
        { "meters", function() if c.meters then c.meters("") end end },
        { "threat", function() if c.threat then c.threat("") end end },
        { "nameplates", function()
            for _, l in ipairs(ns.plateOwn.Lines()) do print(l) end
            for _, l in ipairs(ns.numbers.Lines()) do print(l) end
            for _, l in ipairs(ns.bars.Lines()) do print(l) end
        end },
        { "combo points", function() if c.combo then c.combo("") end end },
        { "zones", function() if c.zones then c.zones("") end end },
        { "forms", function() if c.forms then c.forms() end end },
        { "class quests", function() if c.classquests then c.classquests() end end },
        { "auto", function() for _, l in ipairs(ns.focusMode.Lines()) do print(l) end end },   -- (26.52.85, "focus" until 26.53.228)
        { "only this quest", function()
            for _, l in ipairs(ns.onlyQuest.Lines()) do print(l) end
            for _, l in ipairs(ns.gameFocus.Lines()) do print(l) end
        end },   -- (26.53.125)
        { "where next", function()
            for _, l in ipairs(ns.whereNext.Lines()) do print(l) end
            for _, l in ipairs(ns.zoneRewards.Lines()) do print(l) end   -- (26.53.197)
        end },
        { "area hop", function() if c.hop then c.hop("") end end },
        { "self button", function() if c.selfbutton then c.selfbutton("why quick") end end },
        { "coming back", function() if ns.comingBack then for _, l in ipairs(ns.comingBack.Lines()) do print(l) end end end },   -- (0.35.808: ComingBack.lua)
        -- (0.35.935: what stood in the row and for how long; why each of buttons 2-4 is up.)
        { "cooldowns row", function() if ns.cooldowns then for _, l in ipairs(ns.cooldowns.Lines()) do print(l) end end end },
        { "tooltip width", function() for _, l in ipairs(ns.tipWidth.Lines()) do print(l) end end },   -- (26.53.257: UI/TipWidth.lua)
        { "aura tooltips", function()
            if ns.auraTip then for _, l in ipairs(ns.auraTip.Lines()) do print(l) end end
            if ns.buffStrip then for _, l in ipairs(ns.buffStrip.Lines()) do print(l) end end
        end },   -- (26.52.18: AuraTip.lua)
        { "roll window", function() if ns.rollWindow then for _, l in ipairs(ns.rollWindow.Lines()) do print(l) end end end },   -- (0.35.941: Gear/RollWindow.lua)
        { "buttons up", function() if ns.extraButtons and ns.extraButtons.UpLines then for _, l in ipairs(ns.extraButtons.UpLines()) do print(l) end end end },
        { "moving buttons", function() if ns.MoveLines then for _, l in ipairs(ns.MoveLines()) do print(l) end end end },
        { "flow edit mode", function() if ns.editFrames and ns.editFrames.Lines then for _, l in ipairs(ns.editFrames.Lines()) do print(l) end end end },   -- (0.35.1037: EditFrames.lua)
        { "dungeons", function() if c.dungeons then c.dungeons("") end end },
        -- (0.35.957: each dungeon's levels as the game has them beside Flow's guess. Nav/DungeonLevels.lua)
        { "dungeon levels", function() if ns.dungeonLevels then for _, l in ipairs(ns.dungeonLevels.Lines()) do print(l) end end end },
        -- (0.35.959: does the game give a zone's levels, and where they differ from the list. Nav/MapZoneLevels.lua)
        { "zone levels", function() if ns.mapZoneLevels and ns.mapZoneLevels.LevelLines then for _, l in ipairs(ns.mapZoneLevels.LevelLines()) do print(l) end for _, l in ipairs(ns.mapZoneLevels.CityLines()) do print(l) end end end },
        -- (0.35.983: each role's icon and whether the game, the class data, a built-in or the role gave it. SpecIcons.lua)
        { "spec icons", function() if ns.specIcons then for _, l in ipairs(ns.specIcons.Lines()) do print(l) end end end },
        { "quest marks", function() if c.quest then c.quest("") end end },
        -- (Your quests, skills and the route, for tools\route-check.ps1.)
        { "export", function() if c.export then c.export("dump") end end },
        { "flow action", function() c.action("") end },
        -- (26.53.55: what's worked out a few ms a frame, and the longest piece of each. PlanJob.lua)
        { "over frames", function() for _, l in ipairs(ns.planJob.Lines()) do print(l) end end },
        { "perf", function() c.perf("quick") end },   -- (26.52.104: at logout too; /flow perf says what memory is kept)
        { "tests", function()
            -- After login: the run from 8 s after login, not a second one.
            local r = spread and ns.lastTestRun
            if r then
                print(string.format("(run at %s, %.0f ms) tests: %d passed, %d failed (%d checks)",
                    r.at, r.ms, r.passed, r.failed, r.checks))
                for _, l in ipairs(r.out) do print(l) end
            elseif ns.tests and ns.tests.Auto(spread and "login" or "logout", D:IsDev(), false, false) then
                -- (0.35.770) Once a version: this one passed already, so the last run is told, not run again.
                local last = ns.db.tests and ns.db.tests.last
                if not ns.tests.Due(last, ns.tests.Version(), ns.db.tests and ns.db.tests.forceNext, ns.db.tests and ns.db.tests.run) then
                    print(string.format("(not run again: Flow %s was tested at %s, %.0f ms) tests: %d passed, %d failed (%d checks). /flow test reload runs them at the next reload.",
                        tostring(last.version), tostring(last.at), tonumber(last.ms) or 0, last.passed or 0, last.failed or 0, last.checks or 0))
                    for _, l in ipairs(last.out or {}) do print(l) end
                    local slow = ns.tests.SlowestText and ns.tests.SlowestText(last.slowest)
                    if slow then print("  " .. slow) end
                else
                    ns.testRun.AtLogout(D.took or 0)   -- (26.52.47: a part of them, or all; TestRun.lua)
                end
            else
                -- (Not here: after login they'd stall the game for seconds, and a
                -- release never runs them by itself. Tests.lua, 0.35.373.)
                print("tests: not run " .. (spread and "after login" or "(only a developer install runs them at reload)") .. ". /flow test runs them.")
            end
        end },
        -- (26.52.104: last, so it can say what this very reload has cost so far. ReloadTime.lua.)
        { "reload", function() for _, l in ipairs(ns.reloadTime.Lines()) do print(l) end end },
    }
    local i, total, slowName, slowMs = 0, 0, nil, 0
    d.took = d.took or {}   -- { [section] = its longest piece, ms }
    local asked, reader, soFar = GetTime(), nil, 0   -- (soFar: ms of a section read over frames)
    local function step()
        if gen ~= D.gen then return end  -- a newer snapshot took over
        -- (Not in a fight, and not before your bags are decided: half the sections would decide them.)
        if spread and not reader and (ns.InFight() or not ns.disposition.Warmed(true) and GetTime() - asked < 20) then
            ns.perf.Later(1, step)
            return
        end
        if not reader then i = i + 1 end
        local chk = checks[i]
        if not chk then
            out[2] = out[2] .. string.format(", snapshot took %.0f ms", total)
            d.snapshot = out
            if total > 50 then
                ns:Log("perf", string.format("snapshot (%s) took %.0f ms, slowest %s %.0f ms%s", reason or "?",
                    total, tostring(slowName), slowMs, spread and " (one check per frame)" or ""))
            end
            return
        end
        D.took = total
        local t0 = clock and clock()
        local was = ns.loggingOut and not dev and D.heavy[chk[1]] or nil
        local known = d.took[chk[1]]
        local lines, longest
        if spread then
            if not reader and D.TooLong(known) then
                lines = { string.format("(not read while you play: it takes %.0f ms in one piece. It's read as you leave, and by /flow dump.)", known) }
            else
                reader = reader or D.Reader(chk[2])
                lines, longest = reader(ns.turns.Share(4))
                if not lines then soFar = soFar + clock() - t0; ns.perf.Later(0, step) return end
                reader, d.took[chk[1]] = nil, longest
            end
        elseif ns.loggingOut and not dev and not was and D.TooLong(known) and total > D.LEAVE_MS then
            lines = { string.format("(left out: it takes %.0f ms, and a reload shouldn't wait for it. /flow dump reads it now.)", known) }
        end
        lines = lines or short and not D.QUICK[chk[1]] and D.CutLines(short, D.heavy[chk[1]]) or was and D.KeptLines(was) or capture(chk[2])
        -- (The game stopped the self-tests in the middle of tidying up after one: again.)
        if chk[1] == "tests" and ns.testRun then
            if ns.testRun.Settle() then lines[#lines + 1] = ns.testRun.Top() end
            if dev and not half then out[3] = ns.testRun.Top() end
        end
        local ms = soFar + (t0 and (clock() - t0) or 0)
        total, soFar = total + ms, 0
        if ms > slowMs then slowName, slowMs = chk[1], ms end
        if not spread then
            ns.reloadTime.Section(chk[1], ms)
            if not short and not was and chk[1] ~= "tests" and not D.RESTS[chk[1]] then d.took[chk[1]] = D.TookNow(d.took[chk[1]], ms) end
        elseif not dev and ms >= D.HEAVY and not D.FRESH[chk[1]] then D.heavy[chk[1]] = { lines = lines, at = date("%H:%M:%S"), ms = ms } end
        out[#out + 1] = string.format("--- %s (%.1f ms)", chk[1], ms)
        for _, l in ipairs(lines) do out[#out + 1] = l end
        if spread then ns.perf.Later(0, step) end
    end
    if spread then step() return end
    while gen == D.gen and i <= #checks do step() end
end

-- Lua errors from Flow's own files go into the log (and still show as usual).
local function hookErrors()
    if not (geterrorhandler and seterrorhandler) then return end
    local previous = geterrorhandler()
    seterrorhandler(function(err, ...)
        local s = tostring(err)
        if s:find("AddOns[/\\]Flow[/\\]") or s:find("Flow\\Modules") or s:find("Flow/Modules") then
            pcall(ns.Log, ns, "lua error", s)
            -- (0.35.549: and kept, counted, in the problems list: Problems.lua.)
            local PR = ns.problems
            -- (0.35.938: with the lines of Flow's files it was called through, PR.ChainNow: the stack still stands here.)
            -- (0.35.955: PR.FromHandler, which goes by the chain kept where the error happened when a timed
            -- function raised it again from Perf.lua.)
            if PR and PR.FromHandler then pcall(PR.FromHandler, s) end
        end
        if previous then return previous(err, ...) end
    end)
end

ns:OnLoad(function(saved)
    saved.diag = saved.diag or {}
    saved.diag.log = saved.diag.log or {}
    hookErrors()
    ns:Log("session", "loaded v" .. (ns.Version and ns.Version() or "?"))
end)

-- Fresh snapshot right before the game writes the saved data (reload/logout).
ns:On("PLAYER_LOGOUT", function() D:Snapshot("reload or logout") end)
-- After a login or /reload only, not every loading screen (it ran after
-- each dungeon, boat and zone change too).
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) then return end
    ns.startUp.Queue("the diagnostics", "rest", function() D:Snapshot("after login", true) end, 10)
end)
-- The rotation check, read once a minute while you're playing (out of
-- combat, alive) for the snapshot taken at logout.
ns.perf.NewTicker(60, function()
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or not ns.commands.rot then return end
    D.lastRot = { at = date("%H:%M:%S"), lines = capture(function() ns.commands.rot("why") end) }
end)

ns.commands.dump = function()
    D:Snapshot("/flow dump")
    ns:Print("diagnostics captured. /reload (or log out) to write them to disk for Claude.")
end

ns:Register("help", "diag", { order = 90, title = "Diagnostics", lines = {
    "/flow dump - capture Flow's checks for Claude to read (then /reload). Also automatic on every /reload.",
} })

-------------------------------------------------------------------------------
-- Blocked actions ("Flow has been blocked from an action only available to
-- the Blizzard UI"). The game fires ADDON_ACTION_BLOCKED / _FORBIDDEN with
-- the add-on it blames and the protected function. Flow logs every one,
-- whichever add-on is blamed, so tools\read-diag.ps1 shows them under
-- "Blocked actions", with what you were doing at the time.
--
-- The blamed add-on is the one whose code *tainted* the path, which can be
-- long before the error. To find where, developer installs (Flow.toc has
-- "## X-Flow-Dev: 1"; tools\package.ps1 removes it from releases) turn on
-- the game's taint log (Logs\taint.log), which read-diag.ps1 also reads.
-------------------------------------------------------------------------------

D.blocked = {}

-- (26.53.45: seen, not shown: Flow Settings' page counts as shown inside the game's Options when those are closed, so
-- every line said it was open once it had been looked at.)
local function context()
    local bits = {}
    if InCombatLockdown() then bits[#bits + 1] = "in combat" end
    for _, name in ipairs({ "GameMenuFrame", "SettingsPanel", "WorldMapFrame", "QuestLogFrame",
                            "FlowStopCard", "FlowNavPanel", "FlowSetup", "FlowSettings", "FlowSettingsWindow" }) do
        local f = _G[name]
        if f and f.IsVisible and f:IsVisible() then bits[#bits + 1] = name .. " open" end
    end
    return #bits > 0 and table.concat(bits, ", ") or "nothing special open"
end

local function onBlocked(kind)
    return function(addon, func)
        local line = string.format("%s: %s blamed for %s (%s) [v%s]", kind, tostring(addon), tostring(func), context(),
            ns.Version and ns.Version() or "?")
        ns:Log("blocked", line)
        if ns.problems then pcall(ns.problems.Note, "blocked", tostring(func), string.format("%s: %s blamed (%s)", kind, tostring(addon), context())) end   -- (0.35.549)
        local d = db()
        if d then
            d.blocked = d.blocked or {}
            table.insert(d.blocked, { at = date("%Y-%m-%d %H:%M:%S"), kind = kind, addon = tostring(addon),
                func = tostring(func), context = context(), version = ns.Version and ns.Version() or "?" })
            while #d.blocked > 50 do table.remove(d.blocked, 1) end
        end
    end
end
ns:On("ADDON_ACTION_BLOCKED", onBlocked("BLOCKED"))
ns:On("ADDON_ACTION_FORBIDDEN", onBlocked("FORBIDDEN"))
D._onBlocked = onBlocked  -- (tests)
D._context = context

-- (0.35.771) Pure: how long this session's loading took. c: ns.loadClock ({ start, files, saved, setup, world },
-- milliseconds); prices: how many items have a price (the largest part of the saved data). "Reloading
-- feels like it's taking a very long time": so the next change is judged by numbers, not by feel.
function D.LoadLine(c, prices)
    if type(c) ~= "table" or not c.start then return "Flow: loading: not measured (this client has no debugprofilestop)" end
    local function ms(a, b) return (a and b) and string.format("%.0f ms", b - a) or "?" end
    return string.format("Flow: loading: Flow's files %s; the game reading Flow's saved data %s; Flow setting up %s; then to the world %s%s",
        ms(c.start, c.files), ms(c.files, c.saved), ms(c.saved, c.setup), ms(c.setup, c.world),
        prices and string.format(" (prices kept for %d items)", prices) or "")
end
function D:IsDev()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(meta, "Flow", "X-Flow-Dev")
    return ok and v == "1"
end

ns:On("PLAYER_LOGIN", function()
    if D:IsDev() and GetCVar and SetCVar then
        local ok, v = pcall(GetCVar, "taintLog")
        if ok and v ~= "1" and v ~= "2" then pcall(SetCVar, "taintLog", "1") end
    end
end)
