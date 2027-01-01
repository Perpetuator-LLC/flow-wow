-- Two ticks on the quest window (0.35.791): which quests Flow accepts for you.
--
-- "What if we only auto accept the quests that are part of the Flow route? And then we just put a check
-- mark, like we have auto sell. I think we should have 2 check marks at the top of quest givers. One says
-- auto accept Flow route, and the other one says ... auto accept all ... we need to make it clear to the
-- user what they're doing. ... Control always overrides ... And if the other one is clicked, then it just
-- auto accepts everything."
--
-- A Flow bar stands on the top edge of the game's quest windows (the gossip window and the quest window),
-- with Flow's title bar look: [x] Accept Flow's route  [ ] Accept everything.
--   * Flow's route (on to start with): the quests your route has you pick up, and a quest an item of
--     yours starts. The others are yours to take (AutoTurnIn.lua, AT.Allows).
--   * Everything: every quest anyone offers, grey ones too (not repeatable hand-ins: they spend things).
--     Flow's route greys out under it, since everything includes it.
--   * Neither: nothing is accepted for you; finished quests are still handed in (its own setting).
--   * Holding Ctrl (or Shift) as you click the NPC leaves the whole visit to you, whatever is ticked (Visit.lua): a
--     line over the bar says so, and how to have Flow back (26.53.35).
-- The bar is a child of the game's window, so the game shows and hides it with the window; Flow never
-- moves, shows, hides or calls anything on the game's window (the same as GameButtons.lua). While the quest's
-- page has one that starts an escort or a fight at once, a line over the bar says it's yours to accept (26.53.31,
-- StartsNow.lua). "Flow buttons
-- on WoW's windows" (Flow Settings, On your screen) turns it off with the rest. The same two choices, turning in and the
-- rest of what Flow does at an NPC are in the bar's menu (right-click it, or its cog), and /flow accept route | all | off.

local _, ns = ...
local B = {}
ns.acceptBar = B

B.FRAMES = { "GossipFrame", "QuestFrame" }
B.X = 58                     -- from the window's top left: clear of its portrait
B.ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
B.bars = {}

B.ROUTE_TIP = { "Accept Flow's route",
    "Flow takes the quests that belong on your route: in the zones you picked and near your level, and in a city your class quests and the ones that lead into your zones.",
    "Any other quest is left to you, and a line up here says why.",
    ns.autoTurnIn.HOLD .. "." }
B.ALL_TIP = { "Accept everything",
    "Flow takes every quest an NPC offers you, grey ones too. Repeatable hand-ins are left to you, for they use up what you carry.",
    ns.autoTurnIn.HOLD .. "." }

function B.On()
    local GB = ns.gameButtons
    return not (GB and GB.On) or GB.On()
end

-- (26.53.69: a quest left on the window that's up is judged by the new tick at once.)
function B.SetRoute(on)
    ns.db.quests.autoAccept = on and true or false
    ns.autoTurnIn.LookAgain()
    B.Refresh()
end
function B.SetAll(on)
    ns.db.quests.acceptAll = on and true or false
    ns.autoTurnIn.LookAgain()
    B.Refresh()
end
local function say()
    local AT = ns.autoTurnIn
    if AT and AT.AcceptWords then ns:Print(AT.AcceptWords(AT.RouteOn(), AT.AllOn())) end
end

-- (26.53.210) The bar's ticks as settings too: its menu, the search, and what you share.
ns.settings:AddCheck{ group = "quests", topic = "travel", label = "Turn in finished quests for you", synonyms = { "hand in", "auto turn in", "turnin" },
    tip = "Talk to the NPC and Flow picks the finished quest, completes it and takes the reward. With several rewards to choose from, you pick (the green arrow is Flow's pick: its tooltip says why). Quests that take gold are left to you. Hold Ctrl as you click an NPC: that visit is yours.",
    get = function() return ns.autoTurnIn.TurnInOn() end, set = function(on) ns.db.quests.autoTurnIn = on and true or false end }
ns.settings:AddCheck{ group = "quests", topic = "travel", label = "Accept Flow's route quests for you", synonyms = { "auto accept", "pick up" },
    tip = "Talk to a quest giver and Flow opens and accepts the quests your route has you pick up (after turning in any finished ones): in the zones you picked and near your level, and in a city your class quests and the ones that lead into your zones. Any other quest is left to you, and a line over this bar says why. The same as the bar's own tick.",
    get = function() return ns.autoTurnIn.RouteOn() end, set = B.SetRoute }
ns.settings:AddCheck{ group = "quests", topic = "travel", label = "Accept every quest for you", synonyms = { "auto accept", "pick up", "all quests" },
    tip = "Flow takes every quest an NPC offers you, grey ones too, whether or not it's on your route. Repeatable hand-ins are left to you, for they use up what you carry. The same as the bar's own tick.",
    get = function() return ns.autoTurnIn.AllOn() end, set = B.SetAll }

local function tip(self)
    ns.Tip(self, "ANCHOR_TOP")
    for i, line in ipairs(self.tipLines or {}) do
        if i == 1 then GameTooltip:AddLine(line, 1, 1, 1) else GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
    end
    GameTooltip:Show()
end
local function hideTip() GameTooltip:Hide() end

local function check(bar, label, tipLines, set)
    local c = CreateFrame("CheckButton", nil, bar, "UICheckButtonTemplate")
    c:SetSize(20, 20)
    c.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", 0, 0)
    c.label:SetText(label)
    c.tipLines = tipLines
    c:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        pcall(B.Show, bar)   -- (its own bar too, wherever it stands)
        say()
    end)
    c:SetScript("OnEnter", tip)
    c:SetScript("OnLeave", hideTip)
    return c
end

-- The bar on one window (or any frame: the tests pass their own).
function B.Build(frame)
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetHeight(ns.theme.TITLE_H)
    bar.head = ns.theme:TitleBar(bar, "Flow", B.ICON)
    bar:EnableMouse(true)   -- (for the right-click)
    bar.route = check(bar, "Accept Flow's route", B.ROUTE_TIP, B.SetRoute)
    -- (26.53.210) What Flow does for you at an NPC is set here: a right-click on the bar, or its cog (S.HOMES.questwindow).
    local cog = bar.head.settingsCog
    bar.route:SetPoint("LEFT", cog or bar.head.text, "RIGHT", 8, 0)
    bar.all = check(bar, "Accept everything", B.ALL_TIP, B.SetAll)
    bar.all:SetPoint("LEFT", bar.route.label, "RIGHT", 8, 0)
    local w = 9 + 16 + 6 + (bar.head.text:GetStringWidth() or 30) + 8 + 20 + (bar.route.label:GetStringWidth() or 110)
        + 8 + 20 + (bar.all.label:GetStringWidth() or 100) + 10 + (cog and 6 + 14 or 0)
    bar:SetWidth(w)
    -- Its bottom on the window's top edge, as every Flow tab (GB.PlaceTab, 0.35.834): nothing to stack.
    local GB = ns.gameButtons
    if GB and GB.PlaceTab then GB.PlaceTab(bar, GB.Window(frame), { side = "LEFT", x = B.X })
    else bar:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", B.X, 0) end
    -- The line over it, as wide as the bar: a visit you do by hand, a quest's page that waits for you, why a quest is left
    -- to you (its tooltip says more, and a click changes it where one tick is enough).
    local line = CreateFrame("Frame", nil, bar)
    line:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 0)
    line:SetWidth(w)
    line.bg = line:CreateTexture(nil, "BACKGROUND")
    line.bg:SetAllPoints()
    ns.theme:PaintGround(line.bg, 0.95)
    line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.text:SetPoint("LEFT", 9, 0)
    line.text:SetWidth(w - 18)
    line.text:SetJustifyH("LEFT")
    ns.TipOnHover(line, function()
        local out = ns.autoTurnIn.LeftTip(ns.autoTurnIn.left) or {}
        for _, l in ipairs(ns.questTip.OfferTip()) do out[#out + 1] = l end   -- (26.53.140: the quest's steps, start to hand-in)
        return out
    end)
    line:HookScript("OnEnter", function(self) ns.stepTip.Keep(self) end)
    line:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and ns.autoTurnIn.LeftClick() then hideTip() end
    end)
    line:Hide()
    bar.line = line
    B.Show(bar)
    return bar
end

-- The line for what's up (nil: none): that you're doing this visit by hand, when Flow would do something otherwise,
-- a page whose quest starts something at once, and why a quest is left to you. Last, where the quest on the page is handed
-- in (26.53.140: a writ taken at the Crossroads was for someone in Ashenvale, and nothing said so until it was taken).
function B.Line()
    local AT = ns.autoTurnIn
    local hand = (AT.AcceptOn() or AT.TurnInOn()) and ns.visit.Line() or nil
    local page = ns.startsNow.PageLine(hand ~= nil) or AT.LeftWords(AT.left) or ns.leanLog.PageLine()
    local out = {}
    for _, l in ipairs({ hand or false, page or false, ns.questTip.OfferLine() or false }) do if l then out[#out + 1] = l end end
    return #out > 0 and table.concat(out, "\n") or nil
end
function B.SetLine(bar, text)
    if text then
        bar.line.text:SetText(text)
        bar.line:SetHeight((bar.line.text:GetStringHeight() or 12) + 10)
    end
    bar.line:EnableMouse(ns.autoTurnIn.left ~= nil or ns.questTip.env.offered() ~= nil)   -- (nothing to point at otherwise: the click is the world's)
    bar.line:SetShown(text ~= nil)
end

-- Pure: how the two ticks look. -> route ticked, all ticked, route dimmed (everything includes it)
function B.Looks(route, all)
    return route and true or false, all and true or false, all and true or false
end
function B.Show(bar)
    local AT = ns.autoTurnIn
    local r, a, dim = B.Looks(AT and AT.RouteOn(), AT and AT.AllOn())
    bar.route:SetChecked(r)
    bar.all:SetChecked(a)
    bar.route:SetAlpha(dim and 0.45 or 1)
    bar.route.label:SetAlpha(dim and 0.45 or 1)
    B.SetLine(bar, B.Line())
    bar:SetShown(B.On())
end
function B.Refresh()
    for _, bar in pairs(B.bars) do pcall(B.Show, bar) end
end

-- Onto the game's windows, the first time one opens (and the ticks brought up to date each time).
function B.Attach()
    for _, name in ipairs(B.FRAMES) do
        local f = _G[name]
        if f and not B.bars[name] and type(f.IsShown) == "function" then
            local ok, bar = pcall(B.Build, f)
            if ok and bar then B.bars[name] = bar end
        end
    end
    B.Refresh()
end
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
    -- (Again in a moment: the game may turn its window's page after Flow heard of it.)
    ns:On(ev, function() pcall(B.Attach); ns.perf.Soon("quest window's line", B.Refresh) end)
end
