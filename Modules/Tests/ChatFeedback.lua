-- Self-tests for copying chat text and web addresses (Modules/ChatCopy.lua) and the feedback text
-- (Modules/Feedback.lua). Same harness as Modules/Tests.lua (ns:Register("test", ...)). Only the pure
-- helpers are run: no chat frame is read or changed, no window is opened.

local _, ns = ...

ns:Register("test", "chat copy: what counts as a web address", function(t)
    local CC = ns.chatCopy
    t:ok(CC.IsUrl("https://www.wowhead.com/classic"), "https with a path")
    t:ok(CC.IsUrl("http://example.org"), "http")
    t:ok(CC.IsUrl("www.example.net"), "www.")
    t:ok(CC.IsUrl("wowhead.com"), "a bare name with a known ending")
    t:ok(CC.IsUrl("github.com/Perpetuator-LLC/flow-wow/issues"), "a bare name with a path")
    t:ok(CC.IsUrl("127.0.0.1:8080"), "four numbers and a port")
    t:ok(not CC.IsUrl("127.0.0.1"), "four numbers without a port")
    t:ok(not CC.IsUrl("300.1.1.1:80"), "a number over 255")
    t:ok(not CC.IsUrl("notes.txt"), "a file name")
    t:ok(not CC.IsUrl("1.2.3"), "a version")
    t:ok(not CC.IsUrl("ok.so"), "an ending that isn't on the list")
    t:ok(not CC.IsUrl("a..com"), "two full stops in a row")
    t:ok(not CC.IsUrl("hello"), "a word")
    t:ok(not CC.IsUrl("|Hitem:1:0|h[x.com]|h"), "a game link")
    t:ok(not CC.IsUrl(string.rep("a", 500) .. ".com"), "too long")
end)

ns:Register("test", "chat copy: addresses in a line become links, other links stay the same bytes", function(t)
    local CC = ns.chatCopy
    local same = "no address here, just words."
    local out, n = CC.Wrap(same)
    t:eq(out, same, "no address: the very text comes back")
    t:eq(n, 0, "none counted")
    out, n = CC.Wrap("see wowhead.com, thanks")
    t:eq(n, 1, "one address")
    t:ok(out:find("|Hflowurl:wowhead.com|h", 1, true) ~= nil, "wrapped in Flow's link")
    t:ok(out:find(", thanks", 1, true) ~= nil, "the comma after it stays outside the link")
    local item = "|cff1eff00|Hitem:2589::::::::1:::::::|h[Linen Cloth.com]|h|r"
    out, n = CC.Wrap("got " .. item .. " from www.example.net")
    t:eq(n, 1, "only the typed address, not the one inside an item link")
    t:ok(out:find(item, 1, true) ~= nil, "the item link is the same bytes")
    out = CC.Wrap("(see https://example.org/a_(b))")
    t:ok(out:find("example.org/a_(b)", 1, true) ~= nil, "a bracket the address opened is part of it")
end)

ns:Register("test", "chat copy: plain text has the bare address, no codes", function(t)
    local CC = ns.chatCopy
    local line = "|cffffff00[Trade]|r hi " .. CC.Link("wowhead.com") .. " |Hplayer:Bob|h[Bob]|h"
    local plain = CC.Plain(line)
    t:eq(plain, "[Trade] hi wowhead.com [Bob]", "colours out, our link as the address, another link as its text")
    local _, n = CC.Wrap(line)
    t:eq(n, 0, "a line already wrapped isn't wrapped again")
end)

ns:Register("test", "feedback: names, emails and paths are taken out and the length is held", function(t)
    local FB = ns.feedback
    local text = FB.Clean("Sooth said mail me at a.b@c.com, file C:\\Users\\Sooth\\x.txt |cffff0000red|r", { "Sooth" })
    t:ok(not text:find("Sooth", 1, true), "the character name is gone")
    t:ok(not text:find("@", 1, true), "the email is gone")
    t:ok(not text:find("Users", 1, true), "the path is gone")
    t:ok(not text:find("|", 1, true), "no colour codes")
    local long = FB.Clean(string.rep("word ", 2000), {}, 100)
    t:ok(#long <= 100 + 6, "cut near the limit")
    t:ok(long:find("(cut)", 1, true) ~= nil, "and says it was cut")
end)

ns:Register("test", "feedback: the block says what it is, and nothing typed makes nothing", function(t)
    local FB = ns.feedback
    local info = { version = "9.9.9", build = "1.2.3 (16001)", class = "DRUID", level = 33 }
    local lines, why = FB.Build("problem", "   ", info, {})
    t:eq(lines, nil, "nothing typed: no block")
    t:ok(type(why) == "string", "and a reason")
    lines = FB.Build("suggest", "make it bigger", info, {})
    t:eq(lines[1], "Flow feedback: SUGGESTION", "the kind heads it")
    t:ok(lines[2]:find("9.9.9", 1, true) ~= nil and lines[2]:find("DRUID", 1, true) ~= nil, "version and class")
    local checks = { { key = "a", title = "a thing must hold", problems = { "it doesn't" } } }
    lines = FB.Build("problem", "it broke", info, {}, checks)
    local all = table.concat(lines, "\n")
    t:ok(all:find("WRONG  a thing must hold", 1, true) ~= nil, "a problem carries Flow's checks on itself")
    lines = FB.Build("idea", "a thing", info, {}, checks)
    t:ok(table.concat(lines, "\n"):find("WRONG", 1, true) == nil, "an idea doesn't")
    t:ok(#table.concat(lines, "\n") <= FB.MAX_BYTES + 8, "within the size limit")
end)

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- (0.35.898, review of pull request 61) A Mac or Linux path goes too; a slash command stays.
ns:Register("test", "feedback: a Mac or Linux path is taken out, a slash command stays", function(t)
    local FB = ns.feedback
    local text = FB.Clean("logs in /Users/someone/Library/x.txt and ~/wow/x, typed /flow chat copy", {})
    t:ok(not text:find("someone", 1, true), "a /Users path is gone")
    t:ok(not text:find("~/wow", 1, true), "a ~/ path is gone")
    t:ok(text:find("/flow chat copy", 1, true) ~= nil, "a slash command stays")
end)

-- The chat window's button and the clickable addresses start off (not checked in game); /flow chat copy works anyway.
ns:Register("test", "click: chat copy's settings start off, the button copies, /flow chat copy works with it off", function(t)
    local CC = ns.chatCopy
    local saved = ns.db.chatCopy
    ns.db.chatCopy = {}
    t:ok(not CC.CopyOn() and not CC.UrlsOn(), "both off at first")
    local out, n = CC.Wrap("see wowhead.com")
    t:ok(n == 1 and out ~= nil, "(the words still know an address)")
    local shown
    with(CC, "Text", function() return "line one" end, function()
        with(ns.copyBox, "Show", function(_, what, text) shown = { what, text } end, function()
            t:ok(CC.Copy(30) == true, "/flow chat copy works with the button off")
        end)
    end)
    t:ok(shown and shown[2] == "line one", "the lines go to Flow Copy")
    local rows = {}
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.get == CC.CopyOn then rows.copy = d elseif d.get == CC.UrlsOn then rows.urls = d end
    end
    t:ok(rows.copy and rows.urls, "two settings")
    for key, d in pairs(rows) do
        t:eq(d.group, "screen", key .. ": in On your screen")
        t:eq(d.topic, "general.chat", key .. ": filed under Chat")
        t:ok(d.label:find("not checked in game", 1, true) ~= nil, key .. ": says it isn't checked in game")
    end
    if rows.copy and _G.ChatFrame1 then
        pcall(rows.copy.set, true)
        local b = CC.Button()
        t:ok(b and b:IsShown(), "ticked: the Copy button is on the chat window")
        local copied
        with(CC, "Copy", function(lines) copied = lines end, function()
            local ok = pcall(b:GetScript("OnClick"), b)
            t:ok(ok and copied == CC.LINES, "a click copies the last lines")
        end)
        pcall(rows.copy.set, false)
        t:ok(not b:IsShown(), "unticked: the button is gone")
    end
    ns.db.chatCopy = saved
    CC.SyncButton()
end)

ns:Register("test", "click: Flow Feedback's kind buttons, Make the text, Clear and close", function(t)
    local FB = ns.feedback
    local had = FB.Window()
    FB.Open()
    local f = FB.Window()
    t:ok(f and f:IsShown(), "/flow feedback opens it")
    if not f then return end
    f.edit:ClearFocus()
    t:ok(f.head and f.head.flowTitleBar and f.head.text:GetText() == "Flow Feedback", "a Flow window named Flow Feedback")
    pcall(f.kindBtns.idea:GetScript("OnClick"), f.kindBtns.idea)
    t:eq(f.kind, "idea", "a kind button picks the kind")
    t:ok(not f.kindBtns.idea:IsEnabled() and f.kindBtns.problem:IsEnabled(), "the picked one is pressed in")
    local before = f.edit:GetText()
    f.edit:SetText("a better map")
    local shown
    with(ns, "Print", function() end, function()
        with(ns.copyBox, "Show", function(_, what, lines) shown = { what, lines } end, function()
            local ok = pcall(f.make:GetScript("OnClick"), f.make)
            t:ok(ok, "Make the text runs")
        end)
    end)
    t:ok(shown and type(shown[2]) == "table" and shown[2][1] == "Flow feedback: IDEA", "the block goes to Flow Copy, nowhere else")
    pcall(f.clear:GetScript("OnClick"), f.clear)
    t:eq(f.edit:GetText(), "", "Clear empties it")
    f.edit:SetText(before or "")
    pcall(f.kindBtns.problem:GetScript("OnClick"), f.kindBtns.problem)
    pcall(f.close:GetScript("OnClick"), f.close)
    t:ok(not f:IsShown(), "the X closes it")
    if had then f:Hide() end
end)

-- 26.51.4: "drive people who have issues ... to file tickets at a place where we'll actually get them." Every
-- place in game that tells a player where to send a problem names the same one: GitHub's issue forms.
ns:Register("test", "report: every in-game pointer names GitHub's issue forms", function(t)
    local R, FB, S = ns.report, ns.feedback, ns.settings
    t:eq(R.ISSUES, "https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose", "the forms' page, not a blank issue")
    t:ok(R.ISSUES:find(R.PLACE, 1, true) ~= nil, "the short name is the same place")
    t:ok(R.WhereLine():find(R.ISSUES, 1, true) ~= nil and R.WhereLine("this"):find("^Paste this "), "the line says what to paste and where")
    local lines = R.Lines({ version = "1" }, {}, nil, {})
    t:ok(lines[#lines]:find(R.ISSUES, 1, true) ~= nil, "/flow report ends with where to paste it")
    local block = FB.Build("idea", "a better map", { version = "1" }, {}, nil)
    t:ok(block and block[#block]:find(R.ISSUES, 1, true) ~= nil, "Flow Feedback's text ends with where to paste it")
    t:ok(S.IssuesText():find(R.PLACE, 1, true) ~= nil and S.IssuesText():find("/flow feedback", 1, true) ~= nil,
        "Flow Settings' page names the place and /flow feedback")
    local named = {}
    for _, key in ipairs({ "more", "report" }) do
        local topic = ns:Get("help", key)
        for _, l in ipairs(topic and topic.lines or {}) do if l:find(R.PLACE, 1, true) then named[key] = true end end
    end
    t:ok(named.more and named.report, "/flow help names it, under More commands and Report a problem")
    -- The window says it too, under the text box.
    local had = FB.Window() and FB.Window():IsShown()
    FB.Open()
    local f = FB.Window()
    if f then f.edit:ClearFocus() end
    t:ok(f and f.where and (f.where:GetText() or ""):find(R.PLACE, 1, true) ~= nil, "Flow Feedback says where to paste it")
    if f and not had then f:Hide() end
    -- Flow Settings' main page, when it has been built.
    local page = _G.FlowSettings
    if page and page.issuesLine then
        t:ok((page.issuesLine:GetText() or ""):find(R.PLACE, 1, true) ~= nil, "the line is at the end of the page")
    end
end)
