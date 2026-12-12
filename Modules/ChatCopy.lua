-------------------------------------------------------------------------------
-- Flow - ChatCopy.lua
-- Copy chat text, and copy a web address someone typed in chat.
--
-- The game's chat can't be selected, so a line or a web address in it can't be copied. Two things, both
-- look-only (nothing is sent, no browser is opened, no chat line is hidden):
--   * a small "Copy" button on the main chat window, and /flow chat copy [n]: the window's last n lines
--     (100 when n is left out, 500 at most) in the Flow copy window, as plain text (colours and pictures
--     taken out, a link as the text it shows);
--   * a web address in a chat line (http://, https://, www., or a name with a well-known ending such as
--     wowhead.com) becomes a link: a click puts the address in the Flow copy window, ready for Ctrl+C.
-- What is already inside a link (an item, a player, another add-on's link) is never looked into, so those stay
-- the same bytes. Chat text is data: it is never run and never used as a pattern.
--
-- Two switches in Flow Settings (On your screen), both off at first (0.35.898). Off means not there: the filter does
-- nothing and the button is hidden.
--
-- The link is "|Hflowurl:<address>|h[<address>]|h", read by a hook that runs after the game's own click
-- handler (hooksecurefunc), so nothing of the game's is replaced. (0.35.898: not tried in the game; whether the game's own
-- handler takes a link type it doesn't know quietly is the first thing to check when it is.) Adapted from Z-Flow's Chat part 1 (Flow
-- has no client layer, so the game calls are made here, guarded).
-------------------------------------------------------------------------------

local _, ns = ...
local CC = {}
ns.chatCopy = CC

CC.LINES, CC.LINES_MAX = 100, 500
CC.URL_MAX = 400
CC.KIND = "flowurl"
CC.EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
}

-- The endings a bare name must have to count as an address ("wowhead.com"). Kept short on purpose:
-- "notes.txt" and "ok.so" are not links.
CC.TLDS = {
    com = true, net = true, org = true, gg = true, io = true, tv = true, edu = true, gov = true,
    info = true, de = true, fr = true, eu = true, ru = true, uk = true, ca = true, app = true,
    dev = true, xyz = true,
}

-- (0.35.898, review of pull request 61) Both off until you turn them on: neither has been tried in the game,
-- and one changes every chat line and the other puts a button on the chat window. /flow chat copy works
-- either way: it only opens Flow Copy when you ask.
local function setting(key)
    return ns.db and ns.db.chatCopy and ns.db.chatCopy[key] == true or false
end
function CC.CopyOn() return setting("copy") end
function CC.UrlsOn() return setting("urls") end

-------------------------------------------------------------------------------
-- Pure: addresses and plain text.
-------------------------------------------------------------------------------

local function octet(s)
    local n = tonumber(s)
    return n ~= nil and #s <= 3 and n <= 255
end

-- What may follow the host of an address: nothing, a path, a query, a fragment, or a port and then one of those.
local function tailOk(rest)
    if rest == "" then return true end
    local first = rest:sub(1, 1)
    if first == "/" or first == "?" or first == "#" then return true end
    if first == ":" then
        return rest:find("^:%d+$") ~= nil or rest:find("^:%d+[/%?#]") ~= nil
    end
    return false
end

-- True when the word, with nothing before or after it, is an address: http:// or https:// and something after
-- it; www.name.ending; name.ending where the ending is one of CC.TLDS; four numbers of 0 to 255 and a port.
-- Not: a version ("1.2.3"), a file name, a mail address, a bare ip, two words with a full stop between them.
function CC.IsUrl(word)
    if type(word) ~= "string" or #word < 4 or #word > CC.URL_MAX then return false end
    if word:find("|", 1, true) or word:find("%s") then return false end
    local low = word:lower()
    if low:find("^https?://[%w%[]") then return true end
    local host, rest = low:match("^([%w][%w%-%.]*)(.*)$")
    if not host or not tailOk(rest) then return false end
    if host:find("..", 1, true) or host:sub(-1) == "." or host:sub(-1) == "-" then return false end
    local o1, o2, o3, o4 = host:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    if o1 then
        local port = rest:match("^:(%d+)")
        if not port or #port > 5 then return false end
        local n = tonumber(port)
        return octet(o1) and octet(o2) and octet(o3) and octet(o4) and n >= 1 and n <= 65535
    end
    local ending = host:match("%.(%a+)$")
    if not ending or #ending < 2 then return false end
    if CC.TLDS[ending] then return true end
    return host:find("^www%.[%w%-]+%.") ~= nil
end

function CC.Link(url)
    return "|cff71d5ff|H" .. CC.KIND .. ":" .. url .. "|h[" .. url .. "]|h|r"
end

-- A typed word as what stands before the address, the address, and what stands after it.
local SPLIT = "^([%(%[<\"']*)(.-)([%.,;:!%?%)%]>\"']*)$"

-- A closing bracket belongs to the address when the address opened it.
local function balance(core, trail)
    if trail:sub(1, 1) ~= ")" then return core, trail end
    local _, opens = core:gsub("%(", "")
    local _, closes = core:gsub("%)", "")
    if opens > closes then return core .. ")", trail:sub(2) end
    return core, trail
end

local function wrapPlain(chunk)
    local found = 0
    local out = chunk:gsub("%S+", function(word)
        local lead, core, trail = word:match(SPLIT)
        if not core or core == "" then return nil end
        core, trail = balance(core, trail)
        if not CC.IsUrl(core) then return nil end
        found = found + 1
        return lead .. CC.Link(core) .. trail
    end)
    return out, found
end

-- The line with each address wrapped in Flow's link, and how many were. A link already there (|H...|h...|h)
-- is passed over whole. With no address, the very text given comes back.
function CC.Wrap(text)
    if type(text) ~= "string" or text == "" or not text:find(".", 1, true) then return text, 0 end
    local out, n, pos = {}, 0, 1
    while true do
        local a, b = text:find("|H.-|h.-|h", pos)
        local piece, found = wrapPlain(text:sub(pos, (a or #text + 1) - 1))
        out[#out + 1] = piece
        n = n + found
        if not a then break end
        out[#out + 1] = text:sub(a, b)
        pos = b + 1
    end
    if n == 0 then return text, 0 end
    return table.concat(out), n
end

-- The line as a player wants to paste it: Flow's own link as the bare address, then the copy window's rules
-- (colours and pictures out, any other link as the text it shows).
function CC.Plain(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x|H" .. CC.KIND .. ":([^|]*)|h%[.-%]|h|r", "%1")
    text = text:gsub("|H" .. CC.KIND .. ":([^|]*)|h%[.-%]|h", "%1")
    if ns.copyBox and ns.copyBox.Plain then return ns.copyBox.Plain(text) end
    return text
end

-- The last n lines of the main chat window as one plain text, or nil and why.
function CC.Text(n)
    n = tonumber(n)
    if not n or n ~= n then n = CC.LINES end
    n = math.max(1, math.min(CC.LINES_MAX, math.floor(n)))
    local f = _G.ChatFrame1
    if not (f and f.GetNumMessages and f.GetMessageInfo) then return nil, "this game version doesn't give the chat window's lines" end
    local okN, total = pcall(f.GetNumMessages, f)
    if not okN or type(total) ~= "number" then return nil, "the chat window's lines could not be read" end
    local out = {}
    for i = math.max(1, total - n + 1), total do
        local ok, line = pcall(f.GetMessageInfo, f, i)
        if ok and type(line) == "string" then
            local okS, safe = pcall(function() return ns.api and ns.api.Safe and ns.api.Safe(line) or line end)
            if okS and type(safe) == "string" then out[#out + 1] = CC.Plain(safe) end
        end
    end
    if #out == 0 then return nil, "no chat lines to copy yet" end
    return table.concat(out, "\n")
end

-------------------------------------------------------------------------------
-- In the game.
-------------------------------------------------------------------------------

function CC.Copy(n)
    local text, why = CC.Text(n)
    if not text then ns:Print(why .. ".") return false end
    if ns.copyBox then ns.copyBox:Show("chat", text) end
    return true
end

local function filter(_, _, msg, ...)
    if not CC.UrlsOn() or type(msg) ~= "string" then return false, msg, ... end
    local ok, new, n = pcall(CC.Wrap, msg)
    if ok and n and n > 0 then return false, new, ... end
    return false, msg, ...
end

local button
local function syncButton()
    local f = _G.ChatFrame1
    if not f then return end
    if not button then
        if not CC.CopyOn() then return end
        button = CreateFrame("Button", "FlowChatCopyButton", f, "UIPanelButtonTemplate")
        button:SetSize(40, 18)
        button:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
        button:SetFrameStrata("MEDIUM")
        button:SetText("Copy")
        button:SetScript("OnClick", function() CC.Copy(CC.LINES) end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); if ns.TipOwn then ns.TipOwn(GameTooltip, self) end
            GameTooltip:AddLine("Copy chat text")
            GameTooltip:AddLine("This window's last " .. CC.LINES .. " lines, in a box you can select. Or /flow chat copy 30.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    button:SetShown(CC.CopyOn())
end
-- The Copy button, once made (the click tests), and making or hiding it as the setting says.
function CC.Button() return button end
function CC.SyncButton() return pcall(syncButton) end

ns:OnLoad(function(saved) saved.chatCopy = saved.chatCopy or {} end)

ns:On("PLAYER_LOGIN", function()
    if ChatFrame_AddMessageEventFilter then
        for _, event in ipairs(CC.EVENTS) do pcall(ChatFrame_AddMessageEventFilter, event, filter) end
    end
    -- A click on one of our links, after the game's own handler has had it.
    if hooksecurefunc then
        pcall(hooksecurefunc, "SetItemRef", function(link)
            if type(link) ~= "string" then return end
            local okS, safe = pcall(function() return ns.api and ns.api.Safe and ns.api.Safe(link) or link end)
            if not okS or type(safe) ~= "string" then return end
            local url = safe:match("^" .. CC.KIND .. ":(.+)$")
            if url and CC.IsUrl(url) and ns.copyBox then ns.copyBox:Show("web address", url) end
        end)
    end
    C_Timer.After(1, function() pcall(syncButton) end)
end)

-- Chat commands: /flow chat copy [n] (the stamps word is in Modules/Chat.lua).
local baseChat = ns.commands.chat
ns.commands.chat = function(arg)
    local what, rest = (arg or ""):lower():match("^(%S*)%s*(.-)%s*$")
    if what == "copy" then
        CC.Copy(tonumber(rest))
    elseif baseChat then
        baseChat(arg)
    end
end

ns:Register("help", "chatcopy", { order = 16, title = "Copy chat text", lines = {
    "/flow chat copy [n] - the last n lines of the main chat window (100 if left out) in a box you can copy from",
    "A web address in chat is a link: click it, then Ctrl+C. The Copy button on the chat window does the same as /flow chat copy.",
} })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "screen", topic = "general.chat", label = "A Copy button on the chat window (not checked in game yet)",
        tip = "A small Copy button on the main chat window: its last lines in a box you can select (Flow Copy). /flow chat copy does the same with this off.",
        get = CC.CopyOn,
        set = function(on) ns.db.chatCopy = ns.db.chatCopy or {}; ns.db.chatCopy.copy = on and true or nil; pcall(syncButton) end }
    ns.settings:AddCheck{ group = "screen", topic = "general.chat", label = "Clickable web addresses in chat (not checked in game yet)",
        tip = "A web address someone types in chat becomes a link. Click it and the address is put in a box, ready to copy. Nothing is opened for you.",
        get = CC.UrlsOn,
        set = function(on) ns.db.chatCopy = ns.db.chatCopy or {}; ns.db.chatCopy.urls = on and true or nil end }
end
