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

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "more", topic = "advanced", label = DM.LABEL,
        note = "(/flow dev on|off)",
        tip = "Off for players: Flow's chat keeps to answers to what you typed and things you need to do. "
            .. "On: Flow also says what it learned, what it read, errors it caught and each death's findings. "
            .. "It's on by itself only on a developer install.",
        get = function() return ns.Dev() end,
        set = function(on) DM.Set(on) end }
end

ns:Register("help", "dev", { order = 99, title = "Developer mode", lines = {
    "/flow dev on|off: Flow's chat lines and checks for people building Flow (off on a release). /flow dev auto: back to this install's own.",
} })
