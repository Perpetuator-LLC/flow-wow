-------------------------------------------------------------------------------
-- Flow - HelpTips.lua
-- The game's yellow help tips ("Got it"): which are up, what they hang from, and what one of Questie's does to your bars.
--
-- The game's action and stance bars were blocked in fights for three days in December, Questie blamed, 6,580 times for the
-- stance buttons alone. What did it (Questie 12.23.0, and the game's own code: Gethe/wow-ui-source, branch `forever`):
--   * Questie says "The Journey has been rebuilt!" with the game's shared help tip, a child of its minimap button. The game
--     keeps every tip that's up in one list, and Questie's mark is on that one.
--   * At each change of form the game goes over its buttons, and those of its override bar close their own tips: that reads
--     the whole list (OverrideActionBar.lua, EvaluateTutorials: HelpTip:HideAll). From there on the game's run carries
--     Questie's mark, it leaves it on the bars, and in a fight the game refuses its own changes to them.
--   * Flow Top Bar had the minimap button see-through, so the tip on it was too: up for good, and never seen.
--
-- So Fade.lua leaves in sight what a tip hangs from (HT.Held), whoever's tip it is, and this file says once how to be rid of
-- Questie's. Only reading: a tip, its list and Questie's things are never written to, and none of their functions is called
-- (a tip closed or hidden from here would leave Flow's own mark on the game's list instead). Questie's saved choices are
-- read with rawget: its database makes a part of itself when an ordinary read finds none.
-------------------------------------------------------------------------------

local _, ns = ...
local HT = {}
ns.helpTips = HT

HT.EVERY = 2       -- seconds between looks for a tip of Questie's
HT.LEVELS = 20     -- how far up from a tip its frames are followed
HT.SEEN = 0.01     -- drawn fainter than this, nobody sees it
HT.TELL = "Your action bars were blocked in a fight, most likely by Questie's hint about its new Journey. To put it right: "
    .. "out of a fight type /questie journey, close that window, then /reload."
-- The game's bars, as a blocked action names them ("StanceButton1:SetShown()").
HT.BARS = { "^StanceB", "^ActionButton%d", "^ActionBar", "^MultiBar", "^MultiCastA", "^MainActionBar", "^OverrideActionBar",
    "^PetActionB", "^PossessB", "^PossessActionB", "^ExtraActionB", "^Gamepad%a*ActionBar" }

-------------------------------------------------------------------------------
-- Reading the tips
-------------------------------------------------------------------------------

local function one(tip, ask)
    if type(tip) ~= "table" or (tip.IsForbidden and tip:IsForbidden()) then return nil end
    -- (One that's closing counts until the game takes it off its list: it's a child of what it hung from until then.)
    local parent, who = tip:GetParent(), nil
    if ask then who = select(2, ask(tip, "info")) end
    return { tip = tip, parent = parent, on = tip.relativeRegion or parent, who = who }
end
-- The tips that are up: { { tip, parent, on = what it points at, who = the add-on that put it up, nil: the game } }.
-- nil: this client keeps them some other way, so it can't be told. root: the game's HelpTip; ask: issecurevariable.
local NONE = {}
function HT.Read(root, ask)
    local pool = type(root) == "table" and root.framePool
    local active = type(pool) == "table" and pool.activeObjects
    if type(active) ~= "table" then return nil end
    if next(active) == nil then return NONE end
    local out = {}
    for tip in pairs(active) do
        local ok, e = pcall(one, tip, ask)
        if ok and e then out[#out + 1] = e end
    end
    return out
end
function HT.Now() return HT.Read(_G.HelpTip, issecurevariable) end

-- Every frame a tip hangs from, as a set: what it's a child of and what it points at, and all those are in. stays: frames
-- that stay in sight though what they're in is see-through (Fade.lua's `keep`): a tip there needs nothing above them.
function HT.Held(tips, stays)
    local held = {}
    local function up(fr)
        for _ = 1, HT.LEVELS do
            if type(fr) ~= "table" or held[fr] or (stays and stays[fr]) then return end
            held[fr] = true
            local ok, above = pcall(function() return fr:GetParent() end)
            if not ok then return end
            fr = above
        end
    end
    for _, e in ipairs(tips or NONE) do up(e.parent) up(e.on) end
    return held
end

-- A frame's name, or the nearest named one it's in.
function HT.NameOf(fr)
    local part = ""
    for _ = 1, HT.LEVELS do
        if type(fr) ~= "table" then break end
        local ok, name, above = pcall(function() return fr:GetName(), fr:GetParent() end)
        if not ok then break end
        if type(name) == "string" then return part .. name end
        part, fr = "a part of ", above
    end
    return "a frame with no name"
end

-------------------------------------------------------------------------------
-- Questie's hint
-------------------------------------------------------------------------------

-- Pure: is a blocked action one of the game's bars?
function HT.IsBar(func)
    for _, p in ipairs(HT.BARS) do if tostring(func):find(p) then return true end end
    return false
end
-- Has Questie's hint been put away ("Got it", or its Journey opened)? nil: not known (no Questie, or one without such hints).
function HT.HintSeen(questie)
    local at = questie
    for _, key in ipairs({ "db", "global", "journeyHintsSeen" }) do
        if type(at) ~= "table" then return nil end
        at = rawget(at, key)
    end
    if type(at) ~= "table" then return nil end
    return rawget(at, "entry") == true
end
function HT.Questies(e)
    return e.who == "Questie" or HT.NameOf(e.on):find("Questie", 1, true) ~= nil
end

-- One of these for the game, and one for each test. o: { tips, hint, fight, saved, say, now }
function HT.New(o)
    local W = { blocked = false, readable = nil, seen = false }
    -- Has a tip of Questie's been up this session? (It goes when the map it's on closes; its mark stays.)
    function W.Look()
        if W.seen then return end
        local tips = o.tips()
        W.readable = tips ~= nil
        for _, e in ipairs(tips or NONE) do if HT.Questies(e) then W.seen = true end end
    end
    -- Says what to do, once a character: bars were blocked, Questie blamed, and its hint was up and never put away.
    function W.Tell()
        if not W.blocked or o.fight() then return false end
        local s = o.saved()
        if s.told or o.hint() ~= false then return false end
        W.Look()
        if W.readable and not W.seen then return false end
        s.told = o.now()
        o.say(HT.TELL)
        return true
    end
    function W.Blocked(addon, func)
        if W.blocked or addon ~= "Questie" or not HT.IsBar(func) then return end
        W.blocked = true
        W.Tell()
    end
    return W
end

ns:PerCharacter("helpTips")
local function saved()
    if type(ns.db.helpTips) ~= "table" then ns.db.helpTips = {} end
    return ns.db.helpTips
end
local W = HT.New({
    tips = HT.Now, saved = saved, now = time,
    hint = function() return HT.HintSeen(_G.Questie) end,
    fight = function() return InCombatLockdown() and true or false end,
    say = function(msg) ns:Print(msg) end,
})
HT.watch = W
ns.perf.NewTicker(HT.EVERY, W.Look)
ns:On("ADDON_ACTION_BLOCKED", W.Blocked)
ns:On("ADDON_ACTION_FORBIDDEN", W.Blocked)
ns:On("PLAYER_REGEN_ENABLED", W.Tell)

-------------------------------------------------------------------------------
-- The diagnostics' lines (Problems.lua puts them under "action buttons")
-------------------------------------------------------------------------------

-- How a tip is drawn, in words.
function HT.Drawn(tip)
    local ok, up, alpha = pcall(function() return ns.api.Safe(tip:IsVisible()), ns.api.Safe(tip:GetEffectiveAlpha()) end)
    if not ok or type(alpha) ~= "number" then return "can't tell how it's drawn" end
    if not up then return "not on the screen" end
    return string.format("drawn at %.2f%s", alpha, alpha <= HT.SEEN and ": NOBODY CAN SEE IT" or "")
end
-- tips: HT.Read's; seen: HT.HintSeen's; spared: names Flow leaves in sight for a tip; told: when the player was told, or nil.
function HT.LinesOf(tips, seen, spared, told)
    local out = {}
    if not tips then out[1] = "  help tips: this client keeps them some other way, so Flow can't tell"
    elseif #tips == 0 then out[1] = "  help tips: none up" end
    for _, e in ipairs(tips or NONE) do
        out[#out + 1] = string.format("  help tip up: on %s, a child of %s, put up by %s, %s", HT.NameOf(e.on), HT.NameOf(e.parent),
            e.who or "the game", HT.Drawn(e.tip))
    end
    out[#out + 1] = string.format("    Questie's hint about its Journey: %s; left in sight for a tip: %s; the player told what to do: %s",
        seen == nil and "not known" or seen and "put away" or "never put away", #spared > 0 and table.concat(spared, ", ") or "nothing",
        told and date("%d %b %H:%M", told) or "no")
    return out
end
function HT.Lines()
    return HT.LinesOf(HT.Now(), HT.HintSeen(_G.Questie), ns.fade and ns.fade.Spared() or {}, saved().told)
end
