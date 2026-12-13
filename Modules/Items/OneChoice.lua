-- One line to choose, chosen for you.
--
-- "When you talk to an NPC and there is only one option, automatically select
-- that single option. Mainly the bank and trainers."
--
-- A banker, a trainer, a flight master or an auctioneer often greets you with
-- a window that holds a single line: the one thing they do. Flow picks it, so
-- the bank, the trainer's list, the flight map or the auction house opens at
-- once. It leaves the window alone when:
--   * you hold Ctrl or Shift as you click the NPC (the same keys that keep
--     Flow from accepting quests and from opening a shop);
--   * the NPC has a quest for you or one of yours to hand in;
--   * there is more than one line: you choose;
--   * the one line is anything else: an inn (makes it your home), a battlemaster,
--     a guild petition, a tabard, unlearning, a line of plain talk. Only the
--     four kinds above are picked.
-- A shop's single line is Flow's other helper's (VendorTalk.lua), not this one's.
-- Off: "Pick the only line when an NPC offers just one" (Flow Settings, Loot and
-- selling), or /flow onechoice off.

local _, ns = ...
local OC = {}
ns.oneChoice = OC

-- The game's icons for the lines of a greeting (file IDs), and their older type names.
OC.ICONS = { [132050] = "bank", [132058] = "trainer", [132057] = "flight", [528409] = "auction" }
OC.TYPES = { banker = "bank", trainer = "trainer", taxi = "flight", auctioneer = "auction" }

function OC.On() return not (ns.db and ns.db.oneChoice == false) end

-- Pure: what kind of line is this, if it is one Flow picks? nil otherwise.
-- o: { icon = fileID, type = "banker", name = its words }
function OC.Kind(o)
    if type(o) ~= "table" then return nil end
    return OC.TYPES[o.type or ""] or OC.ICONS[o.icon or 0]
end

-- Pure: the line to pick, or nil and why not.
--   options: the greeting's lines; quests: how many quests it offers or takes;
--   paused: Ctrl or Shift is held; on: the setting
function OC.Pick(options, quests, paused, on)
    if on == false then return nil, "off" end
    if paused then return nil, "Ctrl or Shift held" end
    if (quests or 0) > 0 then return nil, "a quest here comes first" end
    if type(options) ~= "table" or #options == 0 then return nil, "no lines" end
    if #options > 1 then return nil, "more than one line: yours to choose" end
    local only = options[1]
    local kind = OC.Kind(only)
    if not kind then return nil, "the one line isn't a bank, trainer, flight or auction" end
    return only, kind
end

-- Pure: Flow picked a line a moment ago. A window that opens again at once (a "back" line
-- after a trainer's window, say) isn't picked a second time. now, last: seconds.
OC.GAP = 2
function OC.TooSoon(now, last)
    if type(now) ~= "number" or type(last) ~= "number" then return false end
    return now - last < OC.GAP and now >= last
end

OC.last = nil      -- what Flow did at the last greeting (for /flow onechoice)
OC.lastAt = nil    -- when it last picked a line
ns:On("GOSSIP_SHOW", function()
    if not OC.On() then return end
    local VT = ns.vendorTalk
    local AT = ns.autoTurnIn
    local paused = AT and AT.Paused and AT.Paused() or false
    local options, quests
    if VT and VT.Read then options, quests = VT.Read() else return end
    local pick, kind = OC.Pick(options, quests, paused, true)
    if not pick then OC.last = "left alone: " .. tostring(kind); return end
    local now = GetTime and GetTime() or 0
    if OC.TooSoon(now, OC.lastAt) then OC.last = "left alone: it opened again just now"; return end
    OC.lastAt = now
    OC.last = "picked the only line (" .. tostring(kind) .. "): " .. tostring(pick.name)
    ns:Log("onechoice", "talk: picking the only line (\"" .. tostring(pick.name) .. "\"); hold Ctrl to see the list instead")
    local G = C_GossipInfo
    if G and G.SelectOption and pick.id then
        G.SelectOption(pick.id)
    elseif SelectGossipOption and pick.index then
        SelectGossipOption(pick.index)
    end
end)

ns.commands.onechoice = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        if ns.db then ns.db.oneChoice = (arg == "on") end
    end
    ns:Print(string.format("pick the only line when an NPC offers just one (bank, trainer, flight, auction): %s (hold Ctrl as you click the NPC to see the list instead). Last greeting: %s",
        OC.On() and "on" or "off", tostring(OC.last or "none this session")))
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "bags",
        label = "Pick the only line when an NPC offers just one",
        note = "(bank, trainer, flight master, auction house; hold Ctrl to see the list)",
        tip = "A banker, trainer, flight master or auctioneer whose window holds a single line: Flow picks it, so the bank, the trainer's list, the flight map or the auction house opens at once. Not when there is more than one line, when the NPC has a quest for you, or when the one line is anything else (an inn, a battlemaster, a petition, unlearning). Hold Ctrl or Shift as you click the NPC and Flow leaves the window alone.",
        synonyms = { "gossip", "single option", "only option", "bank", "trainer", "auto select", "talk" },
        get = function() return OC.On() end,
        set = function(on) if ns.db then ns.db.oneChoice = on and true or false end end,
    })
end
