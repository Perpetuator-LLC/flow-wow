-- Developer mode (0.35.1008): the chat lines and checks that help people building Flow, and nobody else.
-- "I see a lot of messages coming out in chat ... useful for me and Z while we're building the mod, but
-- not for other people. Have that off by default, and he and I can have dev mode on."
--
-- ns.Dev() (Core.lua) reads it: the player's choice once made, otherwise on only on a developer install
-- ("## X-Flow-Dev: 1" in Flow.toc). Chat lines for developers go through ns:Debug(msg). This file is the
-- tick in Flow Settings (More, the last row) and /flow dev on|off. Another view meant only for developers
-- reads ns.Dev() too.

local _, ns = ...

local DM = {}
ns.devMode = DM

DM.LABEL = "Developer mode: chat lines and checks for people building Flow"

-- Sets it (true/false), or nil: back to what this install does by itself.
function DM.Set(on)
    ns.db.dev = ns.db.dev or {}
    if on == nil then ns.db.dev.on = nil else ns.db.dev.on = on and true or false end
    return ns.Dev()
end

-- Pure: the answer to /flow dev, from whether it's on, whether this is a developer install, and whether
-- the player chose.
function DM.Words(on, install, chosen)
    return "developer mode " .. (on and "on" or "off")
        .. (chosen and " (your choice; /flow dev auto: back to this install's own)"
            or (install and " (a developer install)" or " (a release)"))
        .. ". /flow dev on|off|auto"
end

function DM.Command(arg)
    arg = (arg or ""):lower()
    if arg == "on" then DM.Set(true) elseif arg == "off" then DM.Set(false) elseif arg == "auto" then DM.Set(nil) end
    local chosen = ns.db.dev and ns.db.dev.on ~= nil
    ns:Print(DM.Words(ns.Dev(), ns.DevInstall(), chosen))
end
ns.commands.dev = DM.Command

-------------------------------------------------------------------------------
-- (0.35.1013) "At the very bottom of Flow Settings, a button you hit 5 times; it counts down, and at 5 it
-- says developer mode's enabled." Not a tick among the players' settings: a button at the very bottom.
-- Tapped while on, it asks once more ("Tap again to turn it off") and the next tap turns it off.
-------------------------------------------------------------------------------
DM.TAPS = 5
DM.GAP = 3          -- seconds: a slower tap starts the count again
DM.START = "Tap 5 times for developer mode"

-- Pure: one tap. st: { n = taps so far, at = time of the last, asked = the turn-off was offered }; on: whether
-- developer mode is on now. -> the new st, the button's words, and "on" / "off" when this tap changes it.
function DM.Tap(st, on, now)
    st = st or {}
    local fresh = not st.at or (now - st.at) > DM.GAP
    if on then
        if st.asked and not fresh then return { at = now }, DM.START, "off" end
        return { asked = true, at = now }, "Developer mode on. Tap again to turn it off", nil
    end
    local n = (fresh and 0 or (st.n or 0)) + 1
    if n >= DM.TAPS then return { at = now }, "Developer mode on", "on" end
    return { n = n, at = now }, string.format("%d more", DM.TAPS - n), nil
end

-- What the button says when the page shows (no tap yet).
function DM.Resting(on) return on and "Developer mode on (tap to turn it off)" or DM.START end

DM.tap = {}
function DM.Click(b)
    local st, words, change = DM.Tap(DM.tap, ns.Dev(), GetTime())
    DM.tap = st
    if change == "on" then DM.Set(true); ns:Print("developer mode is on: the Dev section is in the Flow menu.") end
    if change == "off" then DM.Set(false); ns:Print("developer mode is off.") end
    if b and b.SetText then b:SetText(change == "off" and DM.Resting(false) or words) end
    return change
end

if ns.settings then
    ns.settings.PageEnd = function(f, y)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(300, 22)
        b:SetPoint("TOPLEFT", 16, y - 10)
        b:SetText(DM.Resting(ns.Dev()))
        b:SetScript("OnClick", function(self) DM.Click(self) end)
        b:SetScript("OnShow", function(self) DM.tap = {}; self:SetText(DM.Resting(ns.Dev())) end)
        f.devButton = b
        return y - 40
    end
end

-------------------------------------------------------------------------------
-- The Flow menu's Dev section, only in developer mode: every developer-only view and switch, one registration
-- each ("devItem"): ns:Register("devItem", key, { label, tip, order, get/set (a tick) or open (an opener) }).
-- "Turn the dev-only features on and see which you have."
-------------------------------------------------------------------------------
function DM.Items()
    if not ns.Dev() then return {} end
    local list = {}
    for k, d in ns:Each("devItem") do if type(d) == "table" then list[#list + 1] = { key = k, def = d } end end
    table.sort(list, function(a, b)
        local oa, ob = a.def.order or 50, b.def.order or 50
        if oa ~= ob then return oa < ob end
        return tostring(a.def.label) < tostring(b.def.label)
    end)
    local out = {}
    for _, e in ipairs(list) do
        local d = e.def
        if d.get and d.set then
            local function on() local ok, v = pcall(d.get); return ok and v and true or false end
            out[#out + 1] = { text = d.label, tip = d.tip, stay = true, checked = on(), devItem = e.key,
                refresh = function(it) it.checked = on() end,
                func = function() d.set(not on()) end }
        elseif d.open then
            out[#out + 1] = { text = d.label, tip = d.tip, func = d.open, devItem = e.key }
        end
    end
    return out
end
if ns.menu then ns.menu.DevItems = DM.Items end

local function run(cmd, arg) return function() local fn = ns.commands[cmd]; if fn then fn(arg) end end end
ns:Register("devItem", "tests", { label = "Run the self-tests", order = 10, open = run("test", ""),
    tip = "/flow test: the self-tests this version has left, now, while you play. It says how long that takes first. Whole before a release." })
ns:Register("devItem", "testsReload", { label = "Self-tests at the next /reload", order = 11, open = run("test", "reload"),
    tip = "/flow test reload: begin a new run at the next reload even if this version passed. A reload does 1.5 s of it at most." })
ns:Register("devItem", "testsLogin", { label = "Self-tests after login", order = 12,
    tip = "/flow test login on|off: also 8 s after login (they make the first seconds stutter).",
    get = function() return ns.tests and ns.tests.AtLogin() end,
    set = function(on) ns.db.tests = ns.db.tests or {}; ns.db.tests.atLogin = on and true or nil end })
ns:Register("devItem", "priceexp", { label = "Flow Price Experiments", order = 5, open = run("priceexp", ""),
    tip = "/flow priceexp: what Flow varies in its auction prices, each item's price with its source, the latest posts." })
ns:Register("devItem", "problems", { label = "Problems Flow noticed", order = 20, open = run("problems", ""),
    tip = "/flow problems: Lua errors, blocked actions, frames off the screen, each once with a count." })
ns:Register("devItem", "diagnostics", { label = "Diagnostics in the copy box", order = 30, open = run("dump", ""),
    tip = "/flow dump: the diagnostics snapshot (also saved at every /reload for tools\\read-diag.ps1)." })
ns:Register("devItem", "perf", { label = "Performance", order = 40, open = run("perf", ""),
    tip = "/flow perf: what took Flow's time." })
ns:Register("devItem", "perfDeep", { label = "Time every OnUpdate, ticker and event", order = 41,
    tip = "/flow perf deep on|off.",
    get = function() return ns.perf and ns.perf.deep and true or false end,
    set = function(on) ns.db.perf = ns.db.perf or {}; ns.db.perf.deep = on and true or false; if ns.perf then ns.perf.deep = ns.db.perf.deep end end })
ns:Register("devItem", "rotDebug", { label = "Rotation debug lines", order = 50,
    tip = "/flow rot debug: errors in the rotation and the fight records, in chat.",
    get = function() return ns.db.rotation and ns.db.rotation.debug and true or false end,
    set = function(on) ns.db.rotation.debug = on and true or false end })
ns:Register("devItem", "off", { label = "Turn developer mode off", order = 99,
    tip = "The Dev section goes; Flow's chat keeps to what players need. (The button at the bottom of Flow Settings turns it back on.)",
    open = function() DM.Set(false); ns:Print("developer mode is off.") end })

ns:Register("help", "dev", { order = 99, title = "Developer mode", lines = {
    "/flow dev on|off: Flow's chat lines and checks for people building Flow (off on a release). /flow dev auto: back to this install's own.",
} })

-------------------------------------------------------------------------------
-- (0.35.1041) Did a release say anything nobody asked for? The self-test can't fire every login handler
-- again, so the diagnostics count it as it happens: Flow's chat lines in the first minute after login,
-- not said while a typed /flow command ran (Core.lua ns.inCommand). On a release (developer mode off) any
-- such line is a problem record ("chatter"), with only its first words, so it can be moved behind ns:Debug.
-------------------------------------------------------------------------------
DM.LOGIN_SECS = 60
DM.unasked = {}
DM.loginAt = nil
-- Pure: is a line said now one nobody asked for? now/loginAt: GetTime(); inCommand: a typed command runs.
function DM.Unasked(now, loginAt, inCommand)
    if not loginAt or (inCommand or 0) > 0 then return false end
    return (now - loginAt) <= DM.LOGIN_SECS
end
-- Pure: a line's first words, without colour codes (what the record keeps).
function DM.Head(msg)
    local s = tostring(msg or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return (s:match("^(%S+%s*%S*%s*%S*)") or s):sub(1, 40)
end
-- Every line Flow says passes here (CopyBox.lua's ns:Print calls it).
function DM.Saw(msg)
    if GetTime and DM.Unasked(GetTime(), DM.loginAt, ns.inCommand) and not (ns.tests and ns.tests.running) then
        local head = DM.Head(msg)
        if #DM.unasked < 20 then DM.unasked[#DM.unasked + 1] = head end
        if not ns.Dev() and ns.problems and ns.problems.Note then pcall(ns.problems.Note, "chatter", "login", "a chat line at login nobody asked for (the diagnostics' developer mode section names it)") end
    end
end
ns:On("PLAYER_LOGIN", function() DM.loginAt = GetTime() end)

function DM.Lines()
    local chosen = ns.db and ns.db.dev and ns.db.dev.on
    local out = { string.format("developer mode: %s (%s)", ns.Dev() and "on" or "off",
        chosen ~= nil and "the player's choice" or (ns.DevInstall() and "a developer install" or "a release")) }
    out[#out + 1] = string.format("  chat lines in the first %d s after login, not typed for: %d%s", DM.LOGIN_SECS, #DM.unasked,
        #DM.unasked > 0 and (" (" .. table.concat(DM.unasked, " / ") .. ")") or "")
    return out
end
