-------------------------------------------------------------------------------
-- Flow - Share.lua
-- Share what Flow learns, if you say yes (0.35.533).
--
-- "They have an opt-in that asks me as soon as I set it up, do I want to send
-- the data? ... we need to stand up an endpoint ... and then we can start to
-- collect the data there." A WoW add-on can't send anything (no network; it
-- writes only its saved data, when the game reloads or logs out), so this is
-- the add-on's half: Flow asks you once whether to share, and when you've
-- said yes it leaves the session's records in its saved data (FlowDB.share)
-- for the uploader (Flow Hub's flowup, run on your PC) to send. Said no, or
-- not asked yet: nothing is left there, and the uploader sends nothing.
--
-- What's shared: Flow's export lines (Export.lua: your quests and their
-- steps, where things are, flight paths, the route), with your character's
-- name taken out. Never: names (yours or anyone's), chat, whispers, guild.
-- The install ID is random, made here, and /flow share reset makes a new one.
--   /flow share on | off | reset | (nothing: what's shared)
-------------------------------------------------------------------------------

local _, ns = ...
local S = {}
ns.share = S

S.ASK_AFTER = 30      -- seconds after login before asking (the first time only)

ns:OnLoad(function(saved)
    saved.share = saved.share or {}
end)
local function cfg()
    ns.db.share = ns.db.share or {}
    return ns.db.share
end
function S.On() return cfg().optIn == true end

-- Pure: a random install ID: 32 hex characters. rand(n) -> 1..n
function S.NewId(rand)
    rand = rand or math.random
    local out = {}
    for i = 1, 32 do out[i] = string.format("%x", rand(16) - 1) end
    return table.concat(out)
end

-- Pure: the records to share: Flow's export lines without anything that
-- names a player (the "you" line's name).
function S.Clean(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do
        if type(l) == "string" and l:sub(1, 2) == "E^" then
            if l:find("^E%^you%^") then
                l = l:gsub("%^name=[^%^]*", "")
            end
            out[#out + 1] = l
        end
    end
    return out
end

-- Leaves this session's records for the uploader (when you've said yes).
function S.Leave()
    local c = cfg()
    if not S.On() then c.records = nil return 0 end
    if not (c.install and c.install:match("^%x+$")) then c.install = S.NewId() end
    local X = ns.export
    local ok, lines = pcall(function() return X and X.Lines and X.Lines() or {} end)
    c.records = S.Clean(ok and lines or {})
    c.savedAt = time()
    c.version = ns.Version and ns.Version() or nil
    local okB, build, _, _, iface = pcall(GetBuildInfo)
    if okB then c.build, c.interface = build, tonumber(iface) end
    c.locale = GetLocale and GetLocale() or nil
    c.region = (GetCurrentRegionName and select(2, pcall(GetCurrentRegionName))) or nil
    c.realm = GetRealmName and GetRealmName() or nil
    c.faction = UnitFactionGroup and UnitFactionGroup("player") or nil
    return #c.records
end
ns:On("PLAYER_LOGOUT", function() pcall(S.Leave) end)

-- Your answer. -> the line to say
function S.Set(on)
    local c = cfg()
    c.optIn, c.askedAt = on and true or false, time()
    if not on then c.records = nil end
    if on and not c.install then c.install = S.NewId() end
    return on and "Flow shares what it learns from now on (no names, no chat). /flow share off stops it."
        or "Flow shares nothing. /flow share on if you change your mind."
end

-------------------------------------------------------------------------------
-- Asking, once
-------------------------------------------------------------------------------
local ask
local function buildAsk()
    local f = CreateFrame("Frame", "FlowShareAsk", UIParent)
    f:SetSize(420, 150)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 160)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Setup", "Interface\\Icons\\INV_Misc_Note_01")
    f:EnableMouse(true)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 12, -34); f.text:SetPoint("TOPRIGHT", -12, -34)
    f.text:SetJustifyH("LEFT")
    f.text:SetText("Share what Flow learns to make it better for every player? Quests and where they're done, "
        .. "trainers, flight paths, auction prices. Never your name, anyone's name, or chat. You can change it any time: /flow share.")
    f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.yes:SetSize(120, 22); f.yes:SetPoint("BOTTOMRIGHT", -12, 10); f.yes:SetText("Yes, share")
    f.yes:SetScript("OnClick", function() ns:Print(S.Set(true)); f:Hide() end)
    f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.no:SetSize(100, 22); f.no:SetPoint("RIGHT", f.yes, "LEFT", -8, 0); f.no:SetText("No thanks")
    f.no:SetScript("OnClick", function() ns:Print(S.Set(false)); f:Hide() end)
    f:Hide()
    return f
end
function S.Ask()
    ask = ask or buildAsk()
    ask:Show()
    return ask
end
S._Frame = function() return ask end
ns:On("PLAYER_LOGIN", function()
    if cfg().optIn ~= nil then return end
    C_Timer.After(S.ASK_AFTER, function()
        if cfg().optIn == nil and not InCombatLockdown() then pcall(S.Ask) end
    end)
end)

-------------------------------------------------------------------------------

function S.Lines()
    local c = cfg()
    return {
        string.format("Flow share: %s%s", c.optIn == true and "on" or (c.optIn == false and "off" or "not asked yet"),
            c.install and (", install " .. c.install:sub(1, 8) .. "...") or ""),
        string.format("  waiting for the uploader: %d record(s)%s", c.records and #c.records or 0,
            c.savedAt and (", left " .. date("%d %b %H:%M", c.savedAt)) or ""),
        "  /flow share on | off | reset (a new install ID). The uploader (Flow Hub's flowup) sends it after a /reload or logout.",
    }
end
ns.commands.share = function(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    if arg == "on" or arg == "off" then ns:Print(S.Set(arg == "on")) return end
    if arg == "reset" then cfg().install = S.NewId(); ns:Print("a new install ID: Flow's uploads start afresh.") return end
    if arg == "ask" then S.Ask() return end
    for i, l in ipairs(S.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "share", { order = 90, title = "Share what Flow learns", lines = {
    "/flow share on | off: share what Flow learns (quests and their places, trainers, flight paths, auction prices) to make it better for everyone. Never names or chat.",
    "WoW add-ons can't send anything themselves: Flow leaves it in its saved data, and the uploader (Flow Hub's flowup, on your PC) sends it after a /reload or logout.",
} })
