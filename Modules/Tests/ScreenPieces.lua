-------------------------------------------------------------------------------
-- Flow - Tests/ScreenPieces.lua
-- (26.53.293) Everything Flow puts on the screen by name, and how you move it. "Are there any other features like this we are missing?": the bar
-- of a batch had no handle, and seven cards had none. A new one is in this list with its handle, or with the reason it needs none; lint asks for
-- the line (tools\lint.ps1), and the self-test here looks whether those with a handle have it. docs/proposals/HUD-GAPS.md says more of each.
-- One that begins with a name here and goes on (FlowButton2, FlowUnitFrame_pet) is meant too.
-------------------------------------------------------------------------------

local _, ns = ...
local HANDLE = "handle"   -- it stands in Flow Edit Mode
local PIECES = {
    FlowArrowBand = "follows the arrow",
    FlowBossFight = "handle",
    FlowBuffButton = "handle",
    FlowBuffStrip = "handle",
    FlowButton = "handle",
    FlowCastBar = "handle",
    FlowCastButton = "handle",
    FlowCooldowns = "handle",
    FlowCraftBar = "handle",
    FlowDungeonReminder = "handle",
    FlowHelpPrompt = "handle",
    FlowInfoBar = "handle",
    FlowInsideView = "handle",
    FlowLookButton = "handle",
    FlowMeters = "handle",
    FlowNavArrow = "handle",
    FlowNewSpell = "handle",
    FlowPartyPrompt = "handle",
    FlowProfReminder = "handle",
    FlowTracker = "handle",
    FlowUnitFrame_ = "handle",
    FlowUnitFrame_Raid = "handle",
    FlowZoneNotice = "handle",
    -- Stands by something else.
    FlowBetterRoute = "under the Flow Tracker or the arrow",
    FlowDungeonBadge = "by the Flow Tracker or the arrow",
    FlowInfoBarHearth = "in Flow Top Bar",
    FlowNotePlace_ = "the place of a card: it has the card's handle",
    FlowQuestItem = "on its row of the Flow Tracker",
    FlowRotationIcon = "behind button 1",
    -- On one of the game's windows, or the minimap.
    FlowAdviceButton = "on the minimap's rim, Ctrl + drag",
    FlowAuctionReadBar = "on the auction window",
    FlowBagFind = "on the bags",
    FlowCraftFormButton = "on the crafting window",
    FlowCraftGoal = "on the crafting window",
    FlowCraftHint = "on the crafting window",
    FlowDungeonMiniButton = "on the minimap's rim, Ctrl + drag",
    FlowLootRoom = "on the loot window",
    FlowTaxiMark = "on the flight map",
    FlowVendorPanel = "beside the vendor's window",
    -- At the mouse.
    FlowAreaTip = "at the mouse",
    FlowClickHint = "at the mouse",
    FlowClickOpener = "at the mouse",
    FlowLootNote = "at the mouse",
    FlowMapOpener = "at the mouse",
    FlowMenu = "at the mouse",
    FlowQuestTip = "at the mouse",
    FlowThing = "at the mouse",
    -- Gone in a moment.
    FlowErrorBand = "a moment, where the game's own messages are",
    FlowLookFar = "a moment",
    -- Nothing to see.
    FlowBuffPoleDriver = "not seen",
    FlowDungeonMapKey = "not seen",
    FlowEmptyPress = "not seen",
    FlowFormFollow = "not seen",
    FlowFormKey = "not seen",
    FlowMoney = "not seen",
    FlowMoveGuides = "only while you drag",
    FlowIconTimeFont = "not seen",
    FlowScanTooltip = "not seen",
    -- Asked once, and answered.
    FlowShareAsk = "asked once",
    -- Windows you open.
    FlowAdvicePanel = "window",
    FlowAskClaude = "window",
    FlowAuctionHub = "window",
    FlowBanker = "window",
    FlowBatch = "window",
    FlowBindCapture = "window",
    FlowBindConfirm = "window",
    FlowBindPanel = "window",
    FlowClickCasting = "window",
    FlowCopyBox = "window",
    FlowCraftingPlan = "window",
    FlowDeaths = "window",
    FlowDropForNow = "window",
    FlowDungeonMap = "window",
    FlowEditMode = "window",
    FlowFeedbackFrame = "window",
    FlowHUD = "window",
    FlowLookAsk = "window",
    FlowNavPanel = "window",
    FlowPlan = "window",
    FlowPriceExperiments = "window",
    FlowPriceLadder = "window",
    FlowPrices = "window",
    FlowProfessions = "window",
    FlowQuestLine = "window",
    FlowQuestLog = "window",
    FlowRollWindowSample = "window",
    FlowSelfTests = "window",
    FlowSettings = "window",
    FlowSettingsImport = "window",
    FlowSettingsWindow = "window",
    FlowSetup = "window",
    FlowStopCard = "window",
    FlowTalents = "window",
    FlowWhispers = "window",
}

-- Pure: what the list says of a name: of itself, else of the longest beginning of it. -> how, or nil
local function how(name)
    local best
    for k in pairs(PIECES) do
        if name:sub(1, #k) == k and (not best or #k > #best) then best = k end
    end
    return best and PIECES[best]
end

ns:Register("test", "screen pieces: everything Flow has on the screen has a handle, or the list says why not", function(t)
    t:ok(how("FlowButton3") == HANDLE and how("FlowDungeonMapKey") == "not seen" and how("FlowSomethingNew") == nil, "the longest beginning counts")
    local moves = {}
    for _, f in ipairs(ns.MovePieces()) do moves[f] = true end
    for key in pairs(ns.notePlaces.list) do
        local s = ns.notePlaces.Strip(key)
        if s and moves[s] and s.FlowCard then moves[s.FlowCard] = true end
    end
    for _, def in ns:Each("editFrame") do
        local f = ns.editFrames.FrameOf(def)
        if f then moves[f] = true end
    end
    for _, f in ipairs({ UIParent:GetChildren() }) do
        local name = not (f.IsForbidden and f:IsForbidden()) and ns.api.Safe(f:GetName())
        if type(name) == "string" and name:find("^Flow%u") and not name:find("^FlowTest") then
            local says = how(name)
            t:ok(says ~= nil, name .. " is in no list: a handle in Flow Edit Mode (or ns.notePlaces), and its line in Tests/ScreenPieces.lua")
            if says == HANDLE then t:ok(moves[f] == true, name .. " has its handle") end
        end
    end
end)

-- Flow Edit Mode on, or not, while fn runs; with nothing of the player's places changed after it.
local function editing(on, fn)
    local BE = ns.buttonEdit
    local was = BE.active
    BE.active = on
    local ok, err = pcall(fn)
    BE.active = was
    return ok, err
end
-- A card of the test's own, as the others are made.
local function card(t, high, save, fn)
    local NP = ns.notePlaces
    local on = true
    local tick = { label = "A test card's switch (not a setting)", get = function() return on end, set = function(v) on = v end }
    local checks = ns.settings.extraChecks
    checks[#checks + 1] = tick
    local d = { name = "A test card", says = "for the test", w = 200, high = high, at = { "TOP", 0, -400 }, tick = "A test card's switch", save = function() return save end }
    NP.list.test = d
    local f = CreateFrame("Frame", "FlowTestCard", UIParent)
    f:SetSize(200, high or 80)
    f:Hide()
    local ok, err = pcall(fn, NP, d, f, tick)
    f:Hide()
    if d.strip then
        ns.DropMoveHandle(d.strip.handle)
        ns.Placed(d.strip, function() end)
        d.strip:Hide()
    end
    NP.list.test = nil
    for i = #checks, 1, -1 do if checks[i] == tick then table.remove(checks, i) end end
    if not ok then t:ok(false, tostring(err)) end
end

ns:Register("test", "screen pieces: a card's strip stands in Flow Edit Mode, its switch and the card itself put it away", function(t)
    card(t, nil, {}, function(NP, d, f, tick)
        editing(false, function() NP.Sample("test") end)
        t:ok(d.strip == nil, "nothing is made for it outside Flow Edit Mode")
        editing(true, function() NP.Sample("test") end)
        t:ok(d.strip and d.strip:IsShown() and d.strip.look:IsShown(), "in it, a strip with its name")
        NP.Put("test", f)
        editing(true, function()
            f:Show()
            t:ok(not d.strip.look:IsShown() and ns.BoxOf(d.strip) == f, "the card is there: the handle is its, and no strip")
            f:Hide()
            t:ok(d.strip.look:IsShown(), "gone again: the strip")
            local rows = NP.MenuRows("test")
            t:eq(#rows, 3, "its menu: its name, its switch, its first place")
            t:runs("a click on the switch", rows[2].func)
            t:ok(not tick.get() and not d.strip:IsShown(), "off: no strip for it")
            t:runs("and on again", rows[2].func)
            t:ok(d.strip:IsShown(), "on: it stands")
        end)
        editing(false, function()
            NP.Sample("test")
            t:ok(not d.strip:IsShown(), "Flow Edit Mode ends: gone")
            f:Show()
            t:ok(d.strip:IsShown() and not d.strip.look:IsShown(), "with the card up it's there for Ctrl, and not seen")
        end)
    end)
end)

ns:Register("test", "screen pieces: a place kept for a card before is the card's still, and back to its first place forgets it", function(t)
    local NP = ns.notePlaces
    t:eq(NP.Moved({ "CENTER", "CENTER", 5, 100 }, "TOP", 64)[4], 120, "kept by its middle, hung by its top: 40 higher is half of that up")
    t:eq(NP.Moved({ "TOPLEFT", "TOP", 5, -100 }, "TOP", 64)[4], -100, "kept by its top: as it was")
    t:eq(NP.Moved({ "TOP", "TOP", 5, -100 }, "CENTER", 64)[4], -120, "kept by its top, hung by its middle")
    local save = { point = { "CENTER", "CENTER", 5, 100 }, scale = 1.2 }
    card(t, 64, save, function(_, d, f)
        NP.Put("test", f)
        t:eq(save.point[4], 120, "moved once")
        t:near(f:GetScale(), 1.2, 0.01, "at its size")
        NP.Sample("test"); NP.Put("test", f)
        t:eq(save.point[4], 120, "and not again")
        NP.Home("test")
        local a, _, b, x, y = d.strip:GetPoint()
        t:ok(save.point == nil and a == "TOP" and b == "TOP" and x == 0, "back: where it was at first")
        t:near(y, -400, 0.5, "as high as at first")
    end)
end)

ns:Register("test", "screen pieces: every card has a switch Flow Settings knows, or none at all", function(t)
    local NP, n = ns.notePlaces, 0
    for key, d in pairs(NP.list) do
        n = n + 1
        local found = d.tick == nil
        for _, def in ipairs(ns.settings.extraChecks) do if d.tick and def.label:sub(1, #d.tick) == d.tick then found = true end end
        t:ok(found, key .. ": its switch is there")
        t:ok(type(d.save()) == "table" and ns:Get("editFrame", key) ~= nil, key .. ": its place is kept, and it stands in Flow Edit Mode")
    end
    t:eq(n, 7, "all seven")
end)

ns:Register("test", "click: Back to its first place, on the page of what has no tab, asks the one you picked", function(t)
    local P = ns.editPanes
    local said, was = 0, P.selected
    P.Window()
    local home = P.Page(P.PLAIN).home
    local def = ns:Get("editFrame", "meters")
    local real = def.home
    def.home = function() said = said + 1 end
    P.selected = "meters"
    t:runs("the click", home:GetScript("OnClick"), home)
    P.selected = "topbar"
    t:runs("one with no first place of its own", home:GetScript("OnClick"), home)
    def.home, P.selected = real, was
    t:eq(said, 1, "the meters, once")
    for _, key in ipairs({ "tracker", "arrow", "meters", "newspell" }) do t:ok(type(ns:Get("editFrame", key).home) == "function", key .. " has a way back") end
end)

ns:Register("test", "screen pieces: the arrow's and the meters' first places are where they are made", function(t)
    local nav, meters = ns.db.nav, ns.db.meters
    local was, mwas = nav.point, meters.point
    local f = _G.FlowNavArrow
    local at = f and { f:GetPoint() }
    nav.point, meters.point = { "CENTER", "CENTER", 1, 2 }, { "CENTER", "CENTER", 1, 2 }
    t:runs("the arrow", ns.nav.ArrowHome)
    t:ok(nav.point == nil, "its place is forgotten")
    if f then
        local a, _, _, x, y = f:GetPoint()
        t:ok(a == "TOP", "at the top")
        t:near(x, 0, 0.5, "in the middle"); t:near(y, -120, 0.5, "under the edge")
        f:ClearAllPoints(); f:SetPoint(unpack(at))
        f.stackSig = nil
    end
    local m = _G.FlowMeters
    local mat = m and { m:GetPoint() }
    t:runs("the meters", ns.meters.Home)
    t:ok(meters.point == nil, "theirs too")
    if m then m:ClearAllPoints(); m:SetPoint(unpack(mat)) end
    nav.point, meters.point = was, mwas
end)

ns:Register("test", "screen pieces: the meters stand in Flow Edit Mode when you're alone, and only while they're on", function(t)
    local M = ns.meters
    local on = M.On
    M.On = function() return true end
    editing(true, function() t:ok(M.Wanted() == true, "there to be moved") end)
    M.On = function() return false end
    editing(true, function() t:ok(not M.Wanted(), "off: not") end)
    M.On = on
end)

ns:Register("test", "screen pieces: the Flow Tracker dragged by its handle is where you let it go", function(t)
    local f, db = _G.FlowTracker, ns.db.tracker
    if not f or InCombatLockdown() then t:ok(true, "(no tracker, or a fight)") return end
    local point, dock, docked = db.point, db.dock, f.docked
    local Refresh = ns.routeTracker.Refresh
    ns.routeTracker.Refresh = function() end
    local a = { f:GetPoint() }
    db.point, f.docked = nil, true
    t:runs("let go", f:GetScript("OnDragStop"), f)
    t:ok(f.docked == false or db.dock == true, "it hangs from Questie's no more, unless it was dropped there")
    t:ok(db.point ~= nil or not f:GetRect(), "and its place is kept")
    ns.routeTracker.Refresh = Refresh
    db.point, db.dock, f.docked = point, dock, docked
    f:ClearAllPoints()
    f:SetPoint(unpack(a))
end)
