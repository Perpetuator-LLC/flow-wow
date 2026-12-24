-- Self-tests for the links at the bottom of the step card (26.52.22, Nav.lua N.LayoutLinks, N.FollowCtrl;
-- MapOpen.lua, the "log" kind; TextFit.lua F.CheckLinks). Same harness as Modules/Tests.lua.
--
-- "The text is running off of the background ... it would be nice to have the same on Open in Flow Quest
-- Log: hold Ctrl and it opens WoW's quest log."
-- Only Flow's own functions are stood in for (N.CtrlHeld, O.LogShown, QR.Select ...), never the game's; the
-- secure button's own click is never made here, only Flow's part before and after it.

local _, ns = ...
local with = ns.tests.With

local QUEST = 6464
local function goal(key) return { key = key or (QUEST .. ":1"), title = "The Den", text = "The Den: 0 -> 1 Sleepers' Key", points = {} } end

-- The card open on goal g with Ctrl as held.ctrl says (a quest's step: its quest link shown whether or not the
-- quest is in your log), and no chat or notes; fn(card, links). Closed after.
local function onCard(t, held, g, fn)
    local N, O = ns.nav, ns.mapOpen
    local wasLog, wasUsed, wasTurn, wasAt = O.lastLog, O.used, O.lastTurn, O.navAt
    local ok, err = pcall(with, N, "CtrlHeld", function() return held.ctrl == true end, function()
        with(ns, "Print", function(_, text) held.said = text; held.lines = (held.lines or 0) + 1 end, function()
        with(ns, "Log", function() end, function()
        with(ns.problems, "Note", function(kind, where, text) held.notes[#held.notes + 1] = kind .. " " .. tostring(where) .. ": " .. tostring(text) end, function()
            local card = _G.FlowStopCard
            if card and card:IsShown() then card:Hide() end
            N:ShowStop(g, UIParent)
            card = _G.FlowStopCard
            t:ok(card and card:IsShown(), "the card opens")
            local l = card.links
            if g.key:find("^%d+:") then
                l.quest:Show()
                N.LayoutLinks(card, { l.quest, l.map, l.first })
            end
            fn(card, l)
        end) end) end) end)
    O.Disarm()
    local card = _G.FlowStopCard
    if card then card:SetWidth(340); card:SetScale(1); card:Hide() end
    if GameTooltip:IsShown() and card and GameTooltip:IsOwned(card.links.quest) then GameTooltip:Hide() end
    O.lastLog, O.used, O.lastTurn, O.navAt = wasLog, wasUsed, wasTurn, wasAt
    t:ok(ok, "ran: " .. tostring(err or ""))
end
local function box(l) return string.format("%.1f %.1f %.1f %.1f", l:GetLeft() or -1, l:GetBottom() or -1, l:GetWidth() or -1, l:GetHeight() or -1) end

ns:Register("test", "step card: its links go on as many rows as they need", function(t)
    local N, F = ns.nav, ns.textFit
    local at, rows = N.LinkRows({ 130, 75, 215 }, 316)
    t:eq(rows, 2, "three that don't fit on one row: two rows")
    t:ok(at[1][1] == 1 and at[1][2] == 0 and at[2][1] == 1 and at[2][2] == 144, "the first two side by side")
    t:ok(at[3][1] == 2 and at[3][2] == 0, "the long one under them, from the left")
    at, rows = N.LinkRows({ 75, 215 }, 316)
    t:ok(rows == 1 and at[2][2] == 89, "no quest link: the other two fit on one")
    at, rows = N.LinkRows({ 300, 300, 300 }, 316)
    t:ok(rows == 3 and at[3][1] == 3, "none beside another: a row each")
    at, rows = N.LinkRows({ 400, 50 }, 316)
    t:ok(rows == 2 and at[1][1] == 1, "one wider than the room still starts the first row")
    _, rows = N.LinkRows({}, 316)
    t:eq(rows, 0, "no links: no row")
    t:eq(F.Past({ l = 10, r = 360 }, { l = 0, r = 340 }), 20, "20 past the right edge")
    t:eq(F.Past({ l = -5, r = 100 }, { l = 0, r = 340 }), 5, "5 past the left")
    t:eq(F.Past({ l = 10, r = 100 }, { l = 0, r = 340 }), 0, "inside")
    t:eq(F.Past(nil, { l = 0, r = 340 }), 0, "not measured: nothing")
end)

ns:Register("test", "step card: no link passes the card's edge or moves, Ctrl up or down, at any width or scale", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local N, F = ns.nav, ns.textFit
    local held = { ctrl = false, notes = {} }
    onCard(t, held, goal(), function(card, l)
        local function check(what, links)
            N.LayoutLinks(card, links)
            local size, before = card:GetHeight(), {}
            for i, k in ipairs(links) do before[i] = box(k) end
            for _, ctrl in ipairs({ false, true, false }) do
                held.ctrl = ctrl
                N.CtrlChanged()
                local found = F.CheckLinks(card, "a test")
                t:eq(found.links, #links, what .. ": every link looked at")
                t:ok(found.past == 0 and found.into == 0, what .. (ctrl and ", Ctrl held" or ", Ctrl up") .. ": inside the card and clear of each other")
                for i, k in ipairs(links) do t:eq(box(k), before[i], what .. ": link " .. i .. " stays where it was") end
                t:eq(card:GetHeight(), size, what .. ": the card stays its size")
            end
        end
        local all = { l.quest, l.map, l.first }
        check("the card", all)
        t:ok(l.quest:GetTop() <= card.hero:GetBottom(), "under the title band")
        card:SetScale(1.5)
        check("a larger scale", all)
        card:SetScale(0.7)
        check("a smaller one", all)
        card:SetScale(1)
        card:SetWidth(230)
        check("a narrow card", all)
        card:SetWidth(150)
        check("a card narrower than a link", all)
        card:SetWidth(340)
        l.quest:Hide()
        check("a step with no quest in your log", { l.map, l.first })
        t:eq(#held.notes, 0, "nothing for Flow Problems: " .. tostring(held.notes[1]))
        -- The fault itself is caught.
        l.first:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 250, 10)
        t:ok(F.CheckLinks(card, "a test").past == 1 and tostring(held.notes[1]):find("^overlap a test: a link runs past") ~= nil,
            "a link past the edge goes on Flow Problems: " .. tostring(held.notes[1]))
    end)
end)

ns:Register("test", "step card: a card opened on a long text keeps room for its links and stays on the screen", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local held = { ctrl = false, notes = {} }
    local g = goal("flowtest:cardlinks")
    g.details = { "Quest: x", "Objective: x" }
    for i = 1, 150 do g.details[#g.details + 1] = "Line " .. i .. " of a very long step, one under the other." end
    onCard(t, held, g, function(card, l)
        t:ok(card:GetHeight() <= UIParent:GetHeight(), "no taller than the screen: " .. math.floor(card:GetHeight()))
        t:ok(card.text:GetBottom() >= l.map:GetTop() - 0.5, "the text ends above the links")
    end)
    g = goal("flowtest:cardlinks2")
    onCard(t, held, g, function(card, l)
        t:ok(card.text:GetHeight() < 400 and card:GetHeight() < 500, "a short one after it is short again: " .. math.floor(card:GetHeight()))
        t:ok(card.text:GetBottom() >= l.first:GetTop() - 0.5, "its text above the links too")
    end)
end)

ns:Register("test", "click: the step card's quest link, plain: Flow Quest Log; Ctrl: WoW's own", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local N, O, QR = ns.nav, ns.mapOpen, ns.questReview
    t:eq(N.QuestLinkLabel(false), "Open in Flow Quest Log", "Ctrl up")
    t:eq(N.QuestLinkLabel(true), "Open in WoW's quest log", "Ctrl held")
    local tip = N.QuestLinkTip(false)
    t:ok(tip:find("Click: Flow Quest Log", 1, true) and tip:find("Ctrl+click: WoW's own quest log", 1, true), "the tooltip names both: " .. tip)
    t:ok(N.QuestLinkTip(true):find("which key", 1, true), "in a fight: that it names the key")
    t:eq(N.LogWords("The Den", "L", false), "press L for WoW's quest log, then click \"The Den\".", "your key")
    t:eq(N.LogWords("The Den", nil, false), "click the Quest Log button on WoW's menu bar, then \"The Den\".", "no key bound")
    t:eq(N.LogWords(nil, "L", true), "click the quest in WoW's quest log to read it.", "open already")
    local held = { ctrl = false, notes = {} }
    local asked, opened
    onCard(t, held, goal(), function(card, l)
        with(QR, "Select", function(id) asked = id end, function()
        with(N, "OpenInGame", function(_, g) opened = g.key end, function()
            local link = l.quest
            t:eq(link.text:GetText(), N.QUEST_LINK, "Ctrl up: Open in Flow Quest Log")
            held.ctrl = true
            N.CtrlChanged()
            t:eq(link.text:GetText(), N.QUEST_GAME, "Ctrl down: Open in WoW's quest log")
            t:ok(not O.ArmedOn(link), "the mouse isn't on it: no secure button")
            -- Ctrl+click with no secure button over it, as in a fight.
            t:ok(pcall(link:GetScript("OnClick"), link), "a Ctrl+click runs")
            t:ok(opened == QUEST .. ":1" and asked == nil, "the quest selected in WoW's log, Flow Quest Log left closed")
            t:ok(held.lines == 1 and held.said:find("The Den", 1, true), "and how to read it, said once: " .. tostring(held.said))
            t:ok(card:IsShown(), "the card stays")
            t:ok(O.lastLog.armed == false and O.LogText(O.lastLog):find("not armed", 1, true), "the diagnostics say so")
            opened, held.ctrl = nil, false
            N.CtrlChanged()
            t:eq(link.text:GetText(), N.QUEST_LINK, "Ctrl up again: its first words")
            t:ok(pcall(link:GetScript("OnClick"), link), "a click runs")
            t:ok(asked == QUEST and opened == nil, "Flow Quest Log on the quest, WoW's log left alone")
            t:ok(not card:IsShown(), "and the card steps aside")
        end) end)
    end)
end)

ns:Register("test", "click: a Ctrl+click on the quest link: the press opens WoW's log, the release the quest's text", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local N, O, QR = ns.nav, ns.mapOpen, ns.questReview
    -- What each half goes to.
    t:eq(O.LogStep("press", false, false, "none"), "open", "the log closed: the press opens it")
    t:eq((O.LogStep("press", true, false, "there")), nil, "open already: the press does nothing (its button would close it)")
    t:eq(O.LogStep("release", true, false, "there"), "line", "the release: the quest's line")
    t:eq(O.LogStep("release", true, true, "there"), "line", "with the log open from the start too")
    t:eq((O.LogStep("release", true, false, "none")), nil, "no line yet: nothing, the log stays on its list")
    t:eq((O.LogStep("release", true, false, "touched")), nil, "a line an add-on touched is never clicked")
    t:eq(O.LogStep("release", false, false, "none"), "open", "the press didn't open it: the release does")
    t:eq((O.LogStep("release", false, true, "there")), nil, "closed in between: left closed")
    t:ok(O.LogText(nil):find("no Ctrl+click", 1, true), "none yet: said so")
    if not O.LogButton() then t:ok(true, "(no Quest Log button here)") return end

    local held = { ctrl = false, notes = {} }
    local shown, text, asked, before = false, nil, nil, 0
    onCard(t, held, goal(), function(card, l)
        local link, line = l.quest, l.map   -- (l.map stands in for the quest's line: it's never clicked)
        with(QR, "Select", function(id) asked = id end, function()
        with(N, "OpenInGame", function() before = before + 1 end, function()
        with(O, "LogShown", function() return shown end, function()
        with(O, "TextShown", function() return text end, function()
        with(O, "LineOf", function() if shown then return line, "there" end return nil, "none" end, function()
            pcall(link:GetScript("OnEnter"), link)
            t:ok(not O.ArmedOn(link), "the mouse on it, Ctrl up: no secure button, a plain click is Flow's")
            held.ctrl = true
            N.CtrlChanged()
            t:ok(O.ArmedOn(link), "Ctrl goes down with the mouse on it: the secure button is over it")
            local b = O._Overlay()
            if not (b and O.ArmedOn(link)) then return end
            t:ok(b:GetAttribute("ctrl-type1") == "click" and b:GetAttribute("type") == nil and b:GetAttribute("type1") == nil,
                "it answers to Ctrl + left click only")
            held.ctrl = false
            N.CtrlChanged()
            t:ok(not b:IsShown(), "Ctrl up: gone")
            held.ctrl = true
            pcall(link:GetScript("OnEnter"), link)
            t:ok(O.ArmedOn(link), "Ctrl held as the mouse comes on it: there too")
            local pre, post = b:GetScript("PreClick"), b:GetScript("PostClick")
            pre(b, "LeftButton", true)
            t:ok(before == 1 and b:GetAttribute("clickbutton") == O.LogButton() and b:GetAttribute("useOnKeyDown") == true,
                "the press: the quest selected, the click passed to WoW's Quest Log button")
            shown = true
            post(b, "LeftButton", true)
            -- Ctrl let go, and the card closed by the log opening, before the mouse button comes up.
            held.ctrl = false
            N.CtrlChanged()
            card:Hide()
            t:ok(O.ArmedOn(link), "Ctrl up or the card closed half way: the click is still finished")
            pre(b, "LeftButton", false)
            t:ok(b:GetAttribute("clickbutton") == line and b:GetAttribute("useOnKeyDown") == false and b:GetAttribute("type1") == "click",
                "the release: the quest's own line")
            text = QUEST
            post(b, "LeftButton", false)
            t:ok(not b:IsShown() and not card:IsShown(), "done: the secure button and the card are gone")
            local said = O.LogText(O.lastLog)
            t:ok(said:find("on the press, then the quest's line in the log on the release", 1, true) and said:find("open on quest " .. QUEST .. "'s text", 1, true),
                "the diagnostics: " .. said)
            t:ok(table.concat(O.Lines(), "\n"):find(said, 1, true), "in /flow buttons")
            t:eq(asked, nil, "Flow Quest Log never opened")
            -- The news that Ctrl came up missed: a plain click on the secure button is the link's own.
            shown, text = false, nil
            N:ShowStop(goal(), UIParent)
            link:Show()
            held.ctrl = true
            pcall(link:GetScript("OnEnter"), link)
            t:ok(O.ArmedOn(link), "ready again")
            held.ctrl = false
            pre(b, "LeftButton", true)
            t:ok(asked == QUEST and not b:IsShown() and before == 1, "a plain click there opens Flow Quest Log, never WoW's")
        end) end) end) end) end)
    end)
end)
