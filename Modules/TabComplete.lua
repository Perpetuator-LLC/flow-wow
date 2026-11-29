-------------------------------------------------------------------------------
-- Tab in the chat line completes a /flow command (0.35.494).
--
-- "If I type /flow and then DUN tab, it just clears the submenu item right
-- now. I'd like it to autocomplete the submenu item or show me suggestions."
--
-- The game's own Tab handling runs first and may change the line, so Flow
-- remembers what you typed (not what the game made of it) and works from
-- that: one command fits -> it is written out; several fit -> as far as they
-- agree, and the list is printed.
-------------------------------------------------------------------------------

local _, ns = ...
local TC = {}
ns.tabComplete = TC

TC.SLASH = "/flow"
TC.MAX_LISTED = 40
TC.last = setmetatable({}, { __mode = "k" })   -- [edit box] = the line as you typed it
TC.hooked = setmetatable({}, { __mode = "k" })
TC.seen = 0                                     -- Tabs Flow answered this session

-- Pure. text: the chat line; names: every /flow command.
--   -> nil                 not a "/flow <start of a word>" line
--   -> newText, hits       newText nil when nothing more can be written
function TC.Complete(text, names)
    local slash, word = tostring(text or ""):match("^(/%a+)%s+(%S*)$")
    if not slash or slash:lower() ~= TC.SLASH then return nil end
    local want, hits = word:lower(), {}
    for _, n in ipairs(names or {}) do
        if n:sub(1, #want) == want then hits[#hits + 1] = n end
    end
    table.sort(hits)
    if #hits == 0 then return nil, hits end
    if #hits == 1 then return slash .. " " .. hits[1] .. " ", hits end
    local common = hits[1]
    for i = 2, #hits do
        local h, n = hits[i], 0
        while n < #common and n < #h and common:sub(n + 1, n + 1) == h:sub(n + 1, n + 1) do n = n + 1 end
        common = common:sub(1, n)
    end
    if #common > #want then return slash .. " " .. common, hits end
    return nil, hits
end

-- Pure: is the line now (after the game's own Tab) still the one you typed,
-- or what the game cut it down to? An emptied line or other text: no.
function TC.StillYours(now, typed)
    now, typed = tostring(now or ""), tostring(typed or "")
    if typed == "" or now == "" then return false end
    return now == typed or (typed:sub(1, #now) == now and now:match("^/%a+") ~= nil)
end

-- Pure: the suggestions, as one line.
function TC.ListLine(hits)
    local shown = {}
    for i, h in ipairs(hits) do
        if i > TC.MAX_LISTED then break end
        shown[#shown + 1] = h
    end
    local more = #hits - #shown
    return table.concat(shown, ", ") .. (more > 0 and string.format(" ... and %d more (/flow help)", more) or "")
end

function TC.Names()
    local out = {}
    for name, fn in pairs(ns.commands or {}) do
        if type(name) == "string" and type(fn) == "function" then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

-- Tab was pressed in this edit box. true: Flow answered it.
function TC.Tab(box)
    local typed = TC.last[box]
    if not typed or not TC.StillYours(box:GetText(), typed) then return false end
    local new, hits = TC.Complete(typed, TC.Names())
    if not hits then return false end
    TC.seen = TC.seen + 1
    local text = new or typed
    box:SetText(text)
    if box.SetCursorPosition then box:SetCursorPosition(#text) end
    TC.last[box] = text
    if #hits == 0 then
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
        if user then TC.last[self] = self:GetText() end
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
    local n = 0
    for _ in pairs(TC.hooked) do n = n + 1 end
    return { string.format("Tab completes /flow commands: watching %d chat line(s); answered %d Tab(s) this session; %d command(s) known",
        n, TC.seen, #TC.Names()) }
end
