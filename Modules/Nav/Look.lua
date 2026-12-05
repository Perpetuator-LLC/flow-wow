-------------------------------------------------------------------------------
-- Flow - Nav/Look.lua
-- Flow Look: watch for a rare, a boss or a quest NPC by name; one press targets it (0.35.741).
--
-- "I used to have a macro and I'd just smash a button and it would try to target a mob ... a rare
-- spawn ... a boss to spawn ... a quest guy to spawn, where we can type in the name and then we smash
-- that button and it will auto target, mark, and tag that mob."
--
--   /flow look Name[, Other Name]   watch for them (a part of the name is enough)
--   /flow look off                  stop
--   /flow look key <KEY>            the key that presses Flow Look's button (none until you set one)
--
-- While watching:
--   * Flow looks at every nameplate that appears and at the game's own rare marks on the minimap
--     (vignettes). A match: a raid-warning sound, the game's icon flashes in your taskbar, a line in
--     chat, and the arrow points at it when the game says where (your own waypoint, as "Point the
--     arrow here" sets);
--   * a small button (Flow Look, under the arrow) targets the name. Flow's buttons can't run macros on
--     Forever, so it's the game's own "target" action with the name: that it targets by name is still
--     to be seen in the game (the diagnostics say after the first press). Once that mob is your target,
--     out of a fight, the same button casts your pull spell on it, so a second press tags it;
--   * when it becomes your target, Flow puts a skull on it if it has no mark (if the game lets an
--     add-on do it: the diagnostics say).
-- It stops when you type /flow look off. Per character; only names you typed, nothing about anyone.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = {}
ns.look = L

L.ALERT_AGAIN = 30   -- seconds before the same name is announced again
L.SKULL = 8
L.SIZE = 36

ns:OnLoad(function(saved) saved.look = saved.look or { names = {} } end)
ns:PerCharacter("look")
local function db() return ns.db and ns.db.look end

-- What the game has shown so far (the diagnostics).
L.seen = { plates = 0, vignettes = 0, presses = 0, targeted = 0, marked = 0, markFailed = 0 }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- The names from what you typed ("Rak'shiri, Echeyakee" -> two), trimmed, empties dropped.
function L.Parse(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^,;]+") do
        local name = part:gsub("^%s+", ""):gsub("%s+$", "")
        if name ~= "" then out[#out + 1] = name end
    end
    return out
end
-- The watched name a unit's name matches (a part of it, ignoring case), or nil.
function L.Match(unitName, names)
    if type(unitName) ~= "string" or unitName == "" then return nil end
    local low = unitName:lower()
    for _, n in ipairs(names or {}) do
        if low:find(n:lower(), 1, true) then return n end
    end
    return nil
end
-- Announce it now? Not more than once in L.ALERT_AGAIN seconds for the same name.
function L.ShouldAlert(last, now)
    return not last or (now - last) >= L.ALERT_AGAIN
end
-- What the button does: "pull" (that mob is your target and can be attacked, out of a fight), else
-- "target" (the first watched name).
function L.Mode(targetName, names, canAttack, inCombat)
    if not inCombat and canAttack and L.Match(targetName, names) then return "pull" end
    return "target"
end

-------------------------------------------------------------------------------
-- Alerts
-------------------------------------------------------------------------------
local lastAlert = {}
local function alert(name, where, map, x, y)
    local now = GetTime()
    if not L.ShouldAlert(lastAlert[name], now) then return false end
    lastAlert[name] = now
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959)
    if FlashClientIcon then pcall(FlashClientIcon) end
    ns:Print(string.format("Flow Look: %s is here%s. Press Flow Look's button to target it.", name, where and (" (" .. where .. ")") or ""))
    ns:Log("look", "seen: " .. tostring(name) .. " by " .. tostring(where))
    if map and x and ns.waypoint and ns.waypoint.Set then pcall(ns.waypoint.Set, ns.waypoint, map, x, y, name) end
    return true
end

-- A nameplate came into view.
ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
    local d = db()
    if not (d and #(d.names or {}) > 0 and unit) then return end
    local okN, name = pcall(UnitName, unit)
    name = okN and A.Safe(name) or nil
    local hit = L.Match(name, d.names)
    if hit then
        L.seen.plates = L.seen.plates + 1
        alert(name, "its nameplate")
    end
end)

-- The game's own marks on the minimap (rares, treasures): their names and where they are.
local function vignettes()
    local d = db()
    if not (d and #(d.names or {}) > 0 and C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
    local okL, list = pcall(C_VignetteInfo.GetVignettes)
    if not (okL and type(list) == "table") then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    for _, guid in ipairs(list) do
        local okI, info = pcall(C_VignetteInfo.GetVignetteInfo, guid)
        local name = okI and type(info) == "table" and A.Safe(info.name) or nil
        local hit = L.Match(name, d.names)
        if hit then
            L.seen.vignettes = L.seen.vignettes + 1
            local x, y
            if map and C_VignetteInfo.GetVignettePosition then
                local okP, pos = pcall(C_VignetteInfo.GetVignettePosition, guid, map)
                if okP and pos and pos.GetXY then x, y = pos:GetXY() end
            end
            alert(name, "on your minimap", x and map or nil, x, y)
        end
    end
end
L._Vignettes = vignettes
ns:On("VIGNETTE_MINIMAP_UPDATED", function() pcall(vignettes) end)
ns:On("VIGNETTES_UPDATED", function() pcall(vignettes) end)

-------------------------------------------------------------------------------
-- The button: targets the name, then pulls it
-------------------------------------------------------------------------------
local btn, build   -- (build: below; declared here, L.Apply calls it)
-- Pure: the key as the buttons show one ("F12", "S-F12"), or "" for none.
function L.KeyText(key)
    if type(key) ~= "string" or key == "" then return "" end
    if ns.cast and ns.cast.ShortKey then
        local ok, s = pcall(ns.cast.ShortKey, key)
        if ok and type(s) == "string" then return s end
    end
    return key
end
-- Pure: the tooltip's rows. names; key; mode ("target" | "pull"); full: Ctrl held. -> { text }
function L.TipRows(names, key, mode, full)
    local rows = { "Flow Look" .. ((key and key ~= "") and (" · " .. key) or "") }
    rows[#rows + 1] = mode == "pull" and "Press: your pull spell on your target." or ("Press: target " .. tostring(names and names[1] or "?") .. ".")
    if not full then
        rows[#rows + 1] = "Hold Ctrl for more"
        return rows
    end
    rows[#rows + 1] = "Watching for: " .. table.concat(names or {}, ", ")
    rows[#rows + 1] = "Spam it: the first press targets it, and once it's your target (out of a fight) the next casts your pull spell on it."
    rows[#rows + 1] = "Flow can't put a skull on it (the game keeps raid marks to its own UI): /tm 8 in a macro of yours does."
    rows[#rows + 1] = "/flow look key <KEY> for a key; /flow look off to stop."
    return rows
end
-- The tooltip (again when Ctrl goes down or up over it).
function L.Tip(owner)
    local d = db() or {}
    ns.Tip(owner, "ANCHOR_BOTTOM")
    local mode = (btn and btn.sig and btn.sig:find("^pull:")) and "pull" or "target"
    for i, r in ipairs(L.TipRows(d.names, d.key, mode, IsControlKeyDown and IsControlKeyDown() or false)) do
        if i == 1 then GameTooltip:AddLine(r, 1, 0.82, 0) else GameTooltip:AddLine(r, i == 2 and 1 or 0.75, i == 2 and 1 or 0.75, i == 2 and 1 or 0.75, true) end
    end
    GameTooltip:Show()
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if (key == "LCTRL" or key == "RCTRL") and btn and GameTooltip:IsShown() and GameTooltip:IsOwned(btn) then pcall(L.Tip, btn) end
end)
-- Where the button goes, in UIParent's own units from its bottom left: under the arrow's middle, or
-- near the top middle of the screen when there's no arrow. -> x, y (the button's top)
function L.Below(arrow, parent)
    local pw, ph = parent:GetWidth(), parent:GetHeight()
    local ok, cx, bottom = false, nil, nil
    if arrow and arrow.GetCenter then
        ok = pcall(function()
            cx = arrow:GetCenter()
            bottom = arrow:GetBottom()
            local s = (arrow:GetEffectiveScale() or 1) / (parent:GetEffectiveScale() or 1)
            cx, bottom = cx and cx * s, bottom and bottom * s
        end)
    end
    if ok and cx and bottom then return cx, bottom - 24 end
    return pw / 2, ph - 140
end
local function pullSpell()
    local E = ns.rotation
    local def = E and E.Definition and E:Definition()
    local ok, spell = pcall(function() return def and def.pullLock and def.pullLock(nil, E) end)
    return ok and spell or nil
end
-- Sets what the button does (out of a fight only: it's a secure button).
function L.Apply()
    if InCombatLockdown() then return end
    if not btn then build() end
    if not btn then return end
    local d = db()
    local names = d and d.names or {}
    if #names == 0 then
        if btn:IsShown() then btn:Hide() end
        ClearOverrideBindings(btn)
        return
    end
    local okT, tname = pcall(UnitName, "target")
    tname = okT and A.Safe(tname) or nil
    local canAttack = ns.rotation and ns.rotation.Yes and ns.rotation.Yes(UnitCanAttack("player", "target"), false) or false
    local mode = L.Mode(tname, names, canAttack, false)
    local spell = mode == "pull" and pullSpell() or nil
    local sig = (spell and ("pull:" .. spell)) or ("target:" .. names[1])
    if sig ~= btn.sig then
        btn.sig = sig
        for _, a in ipairs({ "type", "spell", "unit" }) do btn:SetAttribute(a, nil) end
        if spell then
            btn:SetAttribute("type", "spell")
            btn:SetAttribute("spell", spell)
            btn:SetAttribute("unit", "target")
            btn.icon:SetTexture(select(2, A.SpellInfo(spell)) or "Interface\\Icons\\Ability_Hunter_SniperShot")
            btn.text:SetText("Pull " .. tostring(tname))
        else
            btn:SetAttribute("type", "target")
            btn:SetAttribute("unit", names[1])
            btn.icon:SetTexture("Interface\\Icons\\Ability_Hunter_SniperShot")
            btn.text:SetText("Target " .. names[1] .. (#names > 1 and string.format(" (+%d)", #names - 1) or ""))
        end
    end
    local key = d.key
    if key ~= btn.key then
        btn.key = key
        ClearOverrideBindings(btn)
        if key and key ~= "" then SetOverrideBindingClick(btn, true, key, btn:GetName(), "LeftButton") end
        if btn.keyText then btn.keyText:SetText(L.KeyText(key)) end
    end
    if not btn:IsShown() then btn:Show() end
end

build = function()
    if btn then return btn end
    -- (A secure button is placed and sized once, out of a fight: never in one.)
    if InCombatLockdown() then return nil end
    btn = CreateFrame("Button", "FlowLookButton", UIParent, "SecureActionButtonTemplate")
    btn:SetSize(L.SIZE, L.SIZE)
    btn:SetFrameStrata("MEDIUM")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    -- (0.35.743) Placed on the screen under where the arrow is, never anchored to it: a secure button
    -- anchored to the arrow makes the arrow protected too, and in a fight the game blocked its Show()
    -- ("An action was blocked in combat because of taint from Flow - FlowNavArrow:Show()").
    local x, y = L.Below(_G.FlowNavArrow, UIParent)
    btn:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, y)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
    btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local edge = btn:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -2, 2); edge:SetPoint("BOTTOMRIGHT", 2, -2)
    local c = ns.theme and ns.theme.arrow or { 1, 0.5, 0.1 }
    edge:SetColorTexture(c[1], c[2], c[3], 1)
    btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.text:SetPoint("TOP", btn, "BOTTOM", 0, -3)
    -- (0.35.743) Its key beside it, as Flow's other buttons show theirs: "I bound F12 to my look key,
    -- but it doesn't show it."
    btn.keyText = btn:CreateFontString(nil, "OVERLAY")
    btn.keyText:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    btn.keyText:SetPoint("LEFT", btn, "RIGHT", 6, 0)
    btn.keyText:SetText(L.KeyText(db() and db().key))
    btn:SetScript("OnEnter", function(self) L.Tip(self) end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (Before the click: the target changes during it, and PLAYER_TARGET_CHANGED comes before PostClick.)
    btn:HookScript("PreClick", function()
        L.seen.presses = L.seen.presses + 1
        L.pressedAt = GetTime()
    end)
    btn:Hide()
    return btn
end

-- Your target changed: is it the name? Then the skull, and the button turns to the pull.
ns:On("PLAYER_TARGET_CHANGED", function()
    local d = db()
    if not (d and #(d.names or {}) > 0) then return end
    local okT, tname = pcall(UnitName, "target")
    tname = okT and A.Safe(tname) or nil
    if L.Match(tname, d.names) then
        if L.pressedAt and GetTime() - L.pressedAt < 1 then L.seen.targeted = L.seen.targeted + 1 end
        -- (0.35.743) No skull from Flow: on Forever a raid mark set from add-on code is blocked ("has been
        -- blocked from an action only available to the Blizzard UI": the player's own /run SetRaidTarget
        -- macro got it), and a blocked call brings up the game's warning even inside a pcall. The game's
        -- own /tm 8 in a macro of yours is the way; Flow only counts whether it's marked.
        local okI, idx = pcall(GetRaidTargetIndex, "target")
        if okI and A.Safe(idx) == L.SKULL then L.seen.marked = L.seen.marked + 1 end
    end
    pcall(L.Apply)
end)
ns:On("PLAYER_REGEN_ENABLED", function() pcall(L.Apply) end)

-------------------------------------------------------------------------------
-- /flow look
-------------------------------------------------------------------------------
-- Pure: what a /flow look line asks for. -> "off" | "key", key | "list" | "watch", names
function L.Command(arg)
    local a = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local low = a:lower()
    if low == "" then return "list" end
    if low == "off" or low == "stop" then return "off" end
    local key = a:match("^[Kk][Ee][Yy]%s+(%S+)$")
    if key then return "key", key:upper() end
    return "watch", L.Parse(a)
end
ns.commands.look = function(arg)
    local d = db()
    if not d then return end
    local what, v = L.Command(arg)
    if what == "off" then
        d.names = {}
        ns:Print("Flow Look: stopped.")
    elseif what == "key" then
        d.key = v
        ns:Print("Flow Look: " .. v .. " presses its button while you watch for a name.")
    elseif what == "watch" then
        d.names = v
        ns:Print("Flow Look: watching for " .. table.concat(v, ", ") .. ". A sound when one shows; its button (under the arrow) targets it" .. (d.key and (", or press " .. d.key) or "") .. ".")
        pcall(vignettes)
    else
        ns:Print("Flow Look: " .. (#(d.names or {}) > 0 and ("watching for " .. table.concat(d.names, ", ")) or "watching for nothing")
            .. ". /flow look Name[, Name], /flow look off, /flow look key <KEY>")
    end
    if InCombatLockdown() then ns:Print("Flow Look: its button changes after this fight.") end
    build()
    pcall(L.Apply)
end

function L.Lines()
    local d = db() or { names = {} }
    local s = L.seen
    local out = { string.format("Flow Look: watching for %s; key %s", #(d.names or {}) > 0 and table.concat(d.names, ", ") or "nothing", tostring(d.key or "none")) }
    out[#out + 1] = string.format("  seen this session: %d by nameplate, %d on the minimap; the game's rare marks readable: %s",
        s.plates, s.vignettes, tostring(C_VignetteInfo ~= nil and C_VignetteInfo.GetVignettes ~= nil))
    out[#out + 1] = string.format("  button presses %d; targeted by name after a press %d; had a skull (yours: Flow can't set one) %d",
        s.presses, s.targeted, s.marked)
    return out
end

ns:Register("help", "look", { order = 58, title = "Flow Look (watch for a name)", lines = {
    "/flow look Name[, Name]: a sound and a line when it shows (its nameplate, or the game's rare mark), the arrow points at it.",
    "Its button under the arrow targets it, then casts your pull spell on it; a skull goes on it.",
    "/flow look key <KEY>: a key for the button. /flow look off: stop.",
} })

ns:OnLoad(function()
    build()
    if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(L.Apply) end) end
end)
