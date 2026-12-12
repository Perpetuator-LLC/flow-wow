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
