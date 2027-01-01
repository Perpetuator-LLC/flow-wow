-------------------------------------------------------------------------------
-- Tab in the chat line completes a /flow command (0.35.494), and every word after it (26.53.163).
--
-- "If I type /flow and then DUN tab, it just clears the submenu item right
-- now. I'd like it to autocomplete the submenu item or show me suggestions."
-- And: "When I type /flow plates space and hit tab, it should autocomplete."
--
-- One word fits: it is written out, with a space when more can follow. Several fit: as far as they agree, and the list
-- is printed. Nothing more to type, or something of your own (a name, a number): one short line says so.
--
-- What can follow a command is registered (today's are in CommandWords.lua; a new command's stand beside it):
--
--   ns:Register("commandWords", "plates", {
--       { "on", "Flow's nameplates" },                     -- a word, and a few words on what it does (may be left out)
--       { "numbers", "what the numbers show", next = { { "none" }, { "target" }, { "all" } } },   -- what comes after it
--       { "sample", quiet = true },                        -- works, but isn't listed (an old name)
--       list = fn() -> { more words },                     -- words only known in the game: zones, your group. Strings or entries.
--       free = "<a number>",                               -- something of your own goes here...
--       after = { ... },                                   -- ... and what comes after that
--       again = true,                                      -- after a word the same words can follow (show gold xp mail)
--   })
--
-- {} is a command that takes nothing more. A self-test fails for a command with no registration.
--
-- The game's own Tab handling runs first. Read in its source (Blizzard_ChatFrameBase, ChatFrameEditBox.lua, SecureTabPressed,
-- branch forever): it looks for a chat type or an emote whose name begins with the line's first word, "/flow", and puts that
-- in the line's place; with none, it writes the line back as it was. How many words the line has, and a space at its end, make
-- no difference to it. So Flow remembers what you typed (not what the game made of it) and works from that.
-------------------------------------------------------------------------------

local _, ns = ...
local TC = {}
ns.tabComplete = TC

TC.SLASH = "/flow"
TC.MAX_LISTED = 40
TC.FEW = 6                                      -- so many words or fewer: what each does is said too
TC.last = setmetatable({}, { __mode = "k" })   -- [edit box] = the line as you typed it
TC.hooked = setmetatable({}, { __mode = "k" })
TC.seen = 0                                     -- Tabs Flow answered this session
local NOTHING = {}                              -- what follows a word that takes no more

-- The words that can stand at a place, in the order they were registered: { { word, tip, next, quiet }, ... }.
function TC.WordsAt(node)
    local out = {}
    for _, e in ipairs(node) do out[#out + 1] = e end
    if node.list then
        local ok, more = pcall(node.list)
        for _, e in ipairs(ok and type(more) == "table" and more or {}) do
            out[#out + 1] = type(e) == "table" and e or { tostring(e) }
        end
    end
    return out
end
local function nextOf(node, e) return e.next or (node.again and node) or NOTHING end
-- Can anything be typed here?
local function takes(node) return node[1] ~= nil or node.list ~= nil or node.free ~= nil end

-- Pure: from a command's registration and what's typed after it -> the place you're at, and where in `rest` the word
-- you're in the middle of begins. A word may have spaces in it (First Aid, The Barrens): the longest one that fits.
function TC.Walk(node, rest)
    local at = 1
    while at <= #rest do
        local left = rest:sub(at):lower()
        local best, starts
        for _, e in ipairs(TC.WordsAt(node)) do
            local w = e[1]:lower()
            if left:sub(1, #w) == w and left:sub(#w + 1, #w + 1):find("^%s") and not (best and #best[1] >= #w) then best = e end
            if w:sub(1, #left) == left then starts = true end
        end
        local size
        if best then
            size, node = #best[1], nextOf(node, best)
        elseif not starts and node.free and node.after then
            size = #left:match("^%S+")
            if size == #left then break end   -- (still typing it)
            node = node.after
        else break end
        at = at + size + #left:sub(size + 1):match("^%s*")
    end
    return node, at
end

-- Pure: as far as all these words agree.
local function agree(hits)
    local common = hits[1]
    for i = 2, #hits do
        local h, n = hits[i], 0
        while n < #common and n < #h and common:sub(n + 1, n + 1):lower() == h:sub(n + 1, n + 1):lower() do n = n + 1 end
        common = common:sub(1, n)
    end
    return common
end

-- Pure. text: the chat line; names: every /flow command; wordsOf(command) -> its registration, or nil.
--   -> nil                      not a /flow line with a word begun
--   -> newText, hits, place     newText nil when nothing more can be written; place (only after the command itself):
--                               { at = the line so far, words, part = the word begun, free, done = it's all typed }
function TC.Complete(text, names, wordsOf)
    text = tostring(text or "")
    local slash, word = text:match("^(/%a+)%s+(%S*)$")
    local cmd, rest
    if not slash then slash, cmd, rest = text:match("^(/%a+)%s+(%S+)%s+(.*)$") end
    if not slash or slash:lower() ~= TC.SLASH then return nil end
    wordsOf = wordsOf or function() end
    local hits = {}
    if word then
        local want = word:lower()
        for _, n in ipairs(names or {}) do
            if n:sub(1, #want) == want then hits[#hits + 1] = n end
        end
        table.sort(hits)
        if #hits == 0 then return nil, hits end
        if #hits == 1 then
            local node = wordsOf(hits[1])
            if node and not takes(node) then
                local new = slash .. " " .. hits[1]
                return new ~= text and new or nil, hits, { at = new, words = {}, part = "", done = new == text }
            end
            return slash .. " " .. hits[1] .. " ", hits
        end
        local common = agree(hits)
        if #common > #want then return slash .. " " .. common, hits end
        return nil, hits
    end
    local node = wordsOf(cmd:lower())
    if not node then return nil, hits, { at = slash .. " " .. cmd, unknown = true } end
    local lead = text:sub(1, #text - #rest)
    local here, from = TC.Walk(node, rest)
    lead = lead .. rest:sub(1, from - 1)
    local part = rest:sub(from)
    local want, entry = part:lower(), nil
    local place = { at = (lead:gsub("%s+$", "")), words = {}, part = part, free = here.free }
    for _, e in ipairs(TC.WordsAt(here)) do
        local w = e[1]:lower()
        if not e.quiet then place.words[#place.words + 1] = e end
        if w:sub(1, #want) == want and (not e.quiet or w == want) then hits[#hits + 1] = e[1]; entry = e end
    end
    place.done = #place.words == 0 and not here.free   -- (also: words only the game knows, and it has none now)
    if #hits == 0 or here.free and part == "" then return nil, hits, place end
    if #hits == 1 then
        local more = takes(nextOf(here, entry))
        local new = lead .. hits[1] .. (more and " " or "")
        if new == text then place.at, place.done = new, true return nil, hits, place end
        return new, hits, place
    end
    local common = agree(hits)
    if #common > #part then return lead .. common, hits, place end
    return nil, hits, place
end

-- Pure: is the line now (after the game's own Tab) still the one you typed, or what the game cut it down to or put in its
-- place (one word that begins as the command does)? An emptied line or other text: no.
function TC.StillYours(now, typed)
    now, typed = tostring(now or ""):lower(), tostring(typed or ""):lower()
    if typed == "" or now == "" then return false end
    if now == typed then return true end
    if typed:sub(1, #now) == now then return now:match("^/%a+") ~= nil end
    local first = typed:match("^(/%a+)%s")
    return first ~= nil and not now:find("%s") and now:sub(1, #first) == first
end
-- Pure: the line to work from: what you typed, or the line itself when you didn't type it (an earlier one, brought back
-- with the up arrow). nil: not Flow's.
function TC.Typed(now, typed)
    if TC.StillYours(now, typed) then return typed end
    return tostring(now or ""):lower():match("^(/%a+)%s") == TC.SLASH and now or nil
end

-- Pure: the suggestions, as one line.
function TC.ListLine(hits, more)
    local shown = {}
    for i, h in ipairs(hits) do
        if i > TC.MAX_LISTED then break end
        shown[#shown + 1] = h
    end
    local left = #hits - #shown
    return table.concat(shown, ", ") .. (left > 0 and string.format(" ... and %d more%s", left, more or " (/flow help)") or "")
end
-- Pure: what to say after the command itself, from what TC.Complete gave; nil: nothing, the word was written out.
function TC.Say(new, hits, place)
    if place.unknown then return "no /flow command is called that. /flow help lists them." end
    if place.done then return place.at .. ": nothing more to type." end
    if #hits == 1 and new then return nil end
    if place.free and (#hits == 0 or #place.words == 0) then return place.at .. " " .. place.free end
    local fits = {}
    for _, h in ipairs(hits) do fits[h] = true end
    local list = {}
    for _, e in ipairs(place.words) do if #hits == 0 or fits[e[1]] then list[#list + 1] = e end end
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = #list <= TC.FEW and e[2] and string.format("%s (%s)", e[1], e[2]) or e[1] end
    return (#hits == 0 and string.format("no \"%s\" here. ", place.part) or "")
        .. place.at .. " ... " .. TC.ListLine(out, "") .. (place.free and place.part == "" and (", or " .. place.free) or "")
end

function TC.Names()
    local out = {}
    for name, fn in pairs(ns.commands or {}) do
        if type(name) == "string" and type(fn) == "function" then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end
function TC.WordsOf(cmd) return ns.commands[cmd] and ns:Get("commandWords", cmd) or nil end

-- Tab was pressed in this edit box. true: Flow answered it.
function TC.Tab(box)
    local typed = TC.Typed(box:GetText(), TC.last[box])
    if not typed then return false end
    local new, hits, place = TC.Complete(typed, TC.Names(), TC.WordsOf)
    if not hits then return false end
    TC.seen = TC.seen + 1
    local text = new or typed
    box:SetText(text)
    if box.SetCursorPosition then box:SetCursorPosition(#text) end
    TC.last[box] = text
    if place then
        local say = TC.Say(new, hits, place)
        if say then ns:Print(say) end
    elseif #hits == 0 then
        ns:Print("no /flow command starts with that. /flow help lists them.")
    elseif #hits > 1 then
        ns:Print("/flow ... " .. TC.ListLine(hits))
    end
    return true
end

function TC.Hook(box)
    if not (box and box.HookScript) or TC.hooked[box] then return false end
    TC.hooked[box] = true
    box:HookScript("OnTextChanged", function(self, user)
        if user then TC.last[self] = self:GetText()
        elseif self:GetText() == "" then TC.last[self] = nil end   -- (sent or closed: the next line is another)
    end)
    box:HookScript("OnTabPressed", function(self) pcall(TC.Tab, self) end)
    return true
end

function TC.HookAll()
    for i = 1, _G.NUM_CHAT_WINDOWS or 10 do
        pcall(TC.Hook, _G["ChatFrame" .. i .. "EditBox"])
    end
end
ns:On("PLAYER_LOGIN", TC.HookAll)
ns:On("PLAYER_ENTERING_WORLD", TC.HookAll)

function TC.Lines()
    local n, known, bare = 0, TC.Names(), {}
    for _ in pairs(TC.hooked) do n = n + 1 end
    for _, name in ipairs(known) do if not TC.WordsOf(name) then bare[#bare + 1] = name end end
    return { string.format("Tab completes /flow commands: watching %d chat line(s); answered %d Tab(s) this session; %d command(s) known%s",
        n, TC.seen, #known, #bare > 0 and "; no words registered for " .. table.concat(bare, ", ") or ", each with its words") }
end
