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
--     four kinds above are picked;
--   * the line's words say it could cost or undo something (unlearn, reset,
--     forget, bind, home), whatever its icon says.
-- A shop's single line is Flow's other helper's (VendorTalk.lua). That file
-- also owns the one handler of the greeting, which asks its own pick first and
-- then OC.Pick here (VT.Decide), and the kinds of line (VT.IsOther): this file
-- only says which of those kinds it picks, and when.
-- OFF unless you turn it on (nobody has run it in the game yet): "Pick the
-- only line when an NPC offers just one" (Flow Settings, Loot and selling,
-- beside the shop's tick), or /flow onechoice on.

local _, ns = ...
local OC = {}
ns.oneChoice = OC

-- The kinds of line (VendorTalk's VT.IsOther names) Flow picks when it is the only one.
OC.PICKS = { bank = true, trainer = true, flight = true, auction = true }
-- Words that mean the line could cost or undo something: never picked.
OC.NEVER = { "unlearn", "reset", "forget", "bind", "home" }

function OC.On() return (ns.db and ns.db.sell and ns.db.sell.oneChoice == true) or false end

ns:OnLoad(function()
    ns.db.sell = ns.db.sell or {}
    if ns.db.sell.oneChoice == nil then ns.db.sell.oneChoice = false end
end)

-- Pure: do a line's words say it could cost or undo something?
function OC.Risky(o)
    local words = type(o) == "table" and type(o.name) == "string" and o.name:lower() or ""
    for _, w in ipairs(OC.NEVER) do
        if words:find(w, 1, true) then return w end
    end
    return nil
end

-- Pure: what kind of line is this, if it is one Flow picks? nil otherwise.
-- o: { icon = fileID, type = "banker", name = its words }
function OC.Kind(o)
    local VT = ns.vendorTalk
    local kind = VT and VT.IsOther and VT.IsOther(o) or nil
    return kind and OC.PICKS[kind] and kind or nil
end

-- Pure: the line to pick and its kind, or nil and why not.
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
    local word = OC.Risky(only)
    if word then return nil, "the one line says \"" .. word .. "\": yours to choose" end
    return only, kind
end

-- What Flow did at the last greeting, kept in memory only (for /flow onechoice): the kind
-- and the line's own words. VendorTalk's handler calls this. pick: the line, or nil with
-- `kind` the reason it was left.
OC.last = nil
function OC.Note(pick, kind)
    if pick then
        OC.last = "picked the only line (" .. tostring(kind) .. "): " .. tostring(pick.name)
    else
        OC.last = "left alone: " .. tostring(kind)
    end
    return OC.last
end

ns.commands.onechoice = function(arg)
    arg = (arg or ""):lower():match("^%s*(%S*)") or ""
    if (arg == "on" or arg == "off") and ns.db then
        ns.db.sell = ns.db.sell or {}
        ns.db.sell.oneChoice = (arg == "on")
    end
    ns:Print(string.format("pick the only line when an NPC offers just one (bank, trainer, flight, auction; not checked in game yet): %s (hold Ctrl as you click the NPC to see the list instead). Last greeting: %s",
        OC.On() and "on" or "off", tostring(OC.last or "none this session")))
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "bags",
        label = "Pick the only line when an NPC offers just one (not checked in game yet)",
        note = "(bank, trainer, flight master, auction house; hold Ctrl to see the list)",
        tip = "A banker, trainer, flight master or auctioneer whose window holds a single line: Flow picks it, so the bank, the trainer's list, the flight map or the auction house opens at once. Not when there is more than one line, when the NPC has a quest for you, when the one line is anything else (an inn, a battlemaster, a petition), or when its words say unlearn, reset, forget, bind or home. Hold Ctrl or Shift as you click the NPC and Flow leaves the window alone. Off unless you tick it: nobody has run it in the game yet.",
        synonyms = { "gossip", "single option", "only option", "bank", "trainer", "auto select", "talk" },
        get = function() return OC.On() end,
        set = function(on)
            if not ns.db then return end
            ns.db.sell = ns.db.sell or {}
            ns.db.sell.oneChoice = on and true or false
        end,
    })
end
