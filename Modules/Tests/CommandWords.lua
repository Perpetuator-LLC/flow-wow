-- Self-tests for Tab at every word of a /flow command (26.53.163): TabComplete.lua and the words in CommandWords.lua.
-- No command that changes a setting or opens a window is run here, but /flow plates, frames and threat config, put back after.

local _, ns = ...
local TC = ns.tabComplete

local with = ns.tests.With

local WORDS = {
    plates = { { "on", "Flow's" }, { "off", "the game's" }, { "config" }, { "numbers", next = { { "none" }, { "target" }, { "all" } } }, { "sample", quiet = true } },
    scale = { free = "<a number>" },
    help = {},
    way = { { "clear" }, { "repair" }, free = "<x> <y>" },
    job = { { "heal", next = { free = "<button>", after = { { "on" }, { "off" } } } }, { "swap", next = { free = "<a>", after = { free = "<b>" } } } },
    zones = { { "on", next = { list = function() return { "The Barrens", "Thunder Bluff", "Durotar" } end } } },
    key = { { "off" }, free = "<a key>" },
}
WORDS.show = { again = true, list = function() return { "gold", "mail", "first aid" } end }
WORDS.broken = { { "on" }, list = function() error("no data") end }
local NAMES = {}
for n in pairs(WORDS) do NAMES[#NAMES + 1] = n end
local function tab(text)
    local new, hits, place = TC.Complete(text, NAMES, function(c) return WORDS[c] end)
    return new, hits, place and TC.Say(new, hits, place)
end

ns:Register("test", "chat: Tab completes every word after a /flow command (26.53.163)", function(t)
    local new, hits, say = tab("/flow plates ")
    t:ok(new == nil and #hits == 4, "a space and Tab: what can follow, without its old name")
    t:eq(say, "/flow plates ... on (Flow's), off (the game's), config, numbers", "said, with what each does")
    t:eq((tab("/flow plates c")), "/flow plates config", "one fits: written out, no space when nothing more can follow")
    t:eq((tab("/flow plates n")), "/flow plates numbers ", "and a space when more can")
    t:eq((tab("/FLOW Plates  NUM")), "/FLOW Plates  numbers ", "capitals and a second space are fine")
    new, hits, say = tab("/flow plates o")
    t:ok(new == nil and #hits == 2 and say == "/flow plates ... on (Flow's), off (the game's)", "several fit: those")
    new, hits, say = tab("/flow plates numbers ")
    t:ok(new == nil and #hits == 3 and say == "/flow plates numbers ... none, target, all", "the third word too")
    t:eq((tab("/flow plates numbers t")), "/flow plates numbers target", "and written out")
    t:eq(select(3, tab("/flow plates on")), "/flow plates on: nothing more to type.", "all typed: it says so")
    t:eq(select(3, tab("/flow plates on ")), "/flow plates on: nothing more to type.", "with a space after it too")
    t:eq(select(3, tab("/flow plates sample")), "/flow plates sample: nothing more to type.", "the old name still counts")
    t:eq(select(3, tab("/flow plates x")), "no \"x\" here. /flow plates ... on (Flow's), off (the game's), config, numbers", "none fits: what does")
    t:eq((tab("/flow he")), "/flow help", "a command that takes nothing: no space")
    t:eq(select(3, tab("/flow help")), "/flow help: nothing more to type.", "and it says so")
    t:eq((tab("/flow pl")), "/flow plates ", "one that takes words: a space")
    t:eq(select(3, tab("/flow nosuch ")), "no /flow command is called that. /flow help lists them.", "a command Flow doesn't have")
    t:eq(tab("hello plates "), nil, "plain chat: left alone")
end)

ns:Register("test", "chat: Tab says where a name or a number of your own goes (26.53.163)", function(t)
    t:eq(select(3, tab("/flow scale ")), "/flow scale <a number>", "only that")
    t:eq(select(3, tab("/flow scale 1.5")), "/flow scale <a number>", "and while you type it")
    local new, hits, say = tab("/flow way ")
    t:ok(new == nil and #hits == 2 and say == "/flow way ... clear, repair, or <x> <y>", "words or something of your own: both")
    new, _, say = tab("/flow key ")
    t:ok(new == nil and say == "/flow key ... off, or <a key>", "one word and something of your own: nothing is written for you")
    t:eq((tab("/flow key o")), "/flow key off", "until you begin it")
    t:eq(select(3, tab("/flow key off")), "/flow key off: nothing more to type.", "and then it's done")
    t:eq(select(3, tab("/flow job heal ")), "/flow job heal <button>", "after a word")
    t:eq(select(3, tab("/flow job heal 2 ")), "/flow job heal 2 ... on, off", "and the words after it")
    t:eq((tab("/flow job heal 2 of")), "/flow job heal 2 off", "written out")
    t:eq(select(3, tab("/flow job swap 1 ")), "/flow job swap 1 <b>", "two of them")
    t:eq((tab("/flow zones on the b")), "/flow zones on The Barrens", "a name with a space in it")
    t:eq((tab("/flow zones on t")), "/flow zones on Th", "as far as two names agree")
    t:eq((tab("/flow show gold f")), "/flow show gold first aid ", "several words of one list")
    t:eq((tab("/flow show first aid ma")), "/flow show first aid mail ", "after one with a space too")
    t:eq((tab("/flow broken ")), "/flow broken on", "a list that can't be read: the rest still works")
end)

ns:Register("test", "chat: the line Tab works from, after the game's own Tab (26.53.163)", function(t)
    t:ok(TC.StillYours("/flow plates numbers ", "/flow plates numbers "), "as the game leaves it, a space at its end")
    t:ok(TC.StillYours("/flow", "/FLOW plates c"), "cut down to its first word, in small letters")
    t:ok(TC.StillYours("/flowers", "/flow plates c"), "or another word of the game's put there")
    t:ok(not TC.StillYours("/flow plates on", "/flow plates c"), "another line: no")
    t:eq(TC.Typed("/flow plates on", "/flow plates c"), "/flow plates on", "a line brought back with the up arrow is worked from itself")
    t:eq(TC.Typed("/flow plates ", nil), "/flow plates ", "so is one Flow never saw typed")
    t:ok(TC.Typed("/say hello", nil) == nil and TC.Typed("", "/flow plates c") == nil, "others are left alone")
    -- An edit box of our own, with what the game may make of the line first.
    TC.box2 = TC.box2 or CreateFrame("EditBox", nil, UIParent)
    local box, seen, said = TC.box2, TC.seen, nil
    box:SetAutoFocus(false)
    box:Hide()
    with(ns, "Print", function(_, s) said = s end, function()
        for _, left in ipairs({ "/flow plates numbers ", "/flow" }) do
            TC.last[box], said = "/flow plates numbers ", nil
            box:SetText(left)
            t:ok(TC.Tab(box) == true and box:GetText() == "/flow plates numbers ", "what you typed is there again")
            t:eq(said, "/flow plates numbers ... none, target (your target's), all (every enemy's)", "and what can follow")
        end
        TC.last[box], said = "/flow plates c", nil
        box:SetText("/flow plates c")
        t:ok(TC.Tab(box) == true and box:GetText() == "/flow plates config" and said == nil, "/flow plates c, Tab: config, nothing said")
    end)
    TC.last[box], TC.seen = nil, seen
    box:SetText("")
end)

-- Every place a registration leads to, each once. (Only the written words: asking for every zone and dungeon takes too long for a test.)
local function walk(node, at, fn, done)
    done = done or {}
    if done[node] then return end
    done[node] = true
    fn(node, at)
    for _, e in ipairs(node) do if e.next then walk(e.next, at .. " " .. e[1], fn, done) end end
    if node.after then walk(node.after, at .. " " .. tostring(node.free), fn, done) end
end

ns:Register("test", "chat: every /flow command has its words for Tab, and only commands do (26.53.163)", function(t)
    local none, gone = {}, {}
    for _, n in ipairs(TC.Names()) do if not TC.WordsOf(n) then none[#none + 1] = n end end
    for n in ns:Each("commandWords") do if type(ns.commands[n]) ~= "function" then gone[#gone + 1] = n end end
    t:eq(table.concat(none, ", "), "", "commands with no commandWords registration ({} when nothing follows): see CommandWords.lua")
    t:eq(table.concat(gone, ", "), "", "registrations for a command Flow doesn't have")
    local bad = {}
    for n, spec in ns:Each("commandWords") do
        walk(spec, n, function(node, at)
            local seen = {}
            for _, e in ipairs(node) do
                local w = type(e[1]) == "string" and e[1]:lower() or ""
                if w == "" or seen[w] or (e[2] and ns.HelpGarbled(e[2])) then bad[#bad + 1] = at .. " " .. w end
                seen[w] = true
            end
            if node.after and not node.free then bad[#bad + 1] = at .. ": after without free" end
            if node.free and (not node.free:find("^<") or ns.HelpGarbled(node.free)) then bad[#bad + 1] = at .. " " .. node.free end
        end)
    end
    t:eq(table.concat(bad, "; "), "", "each word once at its place, and nothing the chat window would garble")
end)

-- The words after these, as a list.
local function at(line)
    local cmd, rest = line:match("^(%S+)%s*(.*)$")
    local out = {}
    for _, e in ipairs(TC.WordsAt((TC.Walk(TC.WordsOf(cmd), rest ~= "" and rest .. " " or "")))) do out[#out + 1] = e[1] end
    return out
end

ns:Register("test", "chat: the words Tab offers are ones the command knows (26.53.163)", function(t)
    local function all(line, knows)
        local list, bad = at(line), {}
        for _, w in ipairs(list) do
            local ok, yes = pcall(knows, w)
            if not (ok and yes) then bad[#bad + 1] = w end
        end
        t:ok(#list > 0 and #bad == 0, "/flow " .. line .. " knows " .. (#bad > 0 and "no " .. table.concat(bad, ", ") or #list .. " word(s)"))
    end
    local IB, L, PF, PC, N = ns.infoBar, ns.look, ns.profFocus, ns.profChoice, ns.nav
    all("infobar show", function(w) return IB.Id(w) end)
    all("infobar minimap", function(w) for _, m in ipairs(IB.MINIMAP_MODES) do if m[1] == w then return true end end end)
    for _, d in ipairs({ "top", "bottom", "free" }) do t:ok(IB.DOCKS[d], "/flow infobar " .. d) end
    t:ok(L.Command("off") == "off" and L.Command("stop") == "stop" and L.Command("key F6") == "key", "/flow look off, stop, key")
    all("prof focus", function(w) return PF.Parse("focus " .. w, ns.api.PROFESSION_NAMES) end)
    all("profchoice tailoring", function(w) return w == "plan" or PC.Word(w) ~= nil or select(2, PC.Word(w)) ~= nil end)
    all("profchoice mining", function(w) return w == "plan" or PC.Word(w) == PC.NOTNOW or select(2, PC.Word(w)) == false end)
    all("nav include", function(w)
        if w == "all" or w == "none" then return true end
        for _, k in ipairs(N.Kinds()) do if k.key:lower() == w then return true end end
    end)
    all("nav sort", function(w) return ns:Get("routeObjective", w) ~= nil end)
    all("frames text", function(w) return ns.unitFrames.TEXT_NAMES[w] end)
    all("settings", function(w) for _, p in ipairs(ns.settings.SUBPAGES) do if p.id == w then return true end end end)
    for _, w in ipairs({ "repair", "vendor", "flight", "inn", "bank", "auction", "mail" }) do t:ok(ns.services.LABEL[w], "/flow way " .. w) end
    all("plates numbers", function(w)
        for _, e in ipairs(ns.plateSlim.NUMBERS) do if e.key == (w == "target" and "mine" or w) then return true end end
    end)
end)

ns:Register("test", "click: /flow plates, frames and threat config open the one window to choose in (26.53.163)", function(t)
    local n = 0   -- (the window really opening: "click: Flow Unit Frames shows every sample", ThreatBar.lua)
    with(ns.plateThreat.sample, "Toggle", function() n = n + 1 end, function()
        for _, cmd in ipairs({ "plates", "frames", "threat" }) do
            for _, word in ipairs({ "config", "sample" }) do
                local was = n
                t:runs("/flow " .. cmd .. " " .. word, ns.commands[cmd], word)
                t:eq(n, was + 1, "/flow " .. cmd .. " " .. word .. " asks for the window, once")
            end
        end
    end)
end)
