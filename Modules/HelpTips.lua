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
-- Confirmed on 30 Dec: the player opened Questie's Journey, which puts the hint away, and reloaded; in an hour of dungeon
-- fights after it, with changes of form, not one block came. That was the cause, and /questie journey is the cure.
--
-- So Fade.lua leaves in sight what a tip hangs from (HT.Held), whoever's tip it is, and this file says once how to be rid of
-- Questie's. Only reading: a tip, its list and Questie's things are never written to, and none of the game's own functions
-- for them is called (a tip closed or hidden from here would leave Flow's own mark on the game's list instead). Questie's
-- saved choices are read with rawget: its database makes a part of itself when an ordinary read finds none.
--
-- (26.53.80) The list itself can't be read: the game keeps such lists closed to add-ons (Pools.lua: CreateFramePool gives a
-- stand-in, the list behind it), so 26.53.79 found no tip, ever. A tip is found by looking for it (HT.Finder): among the
-- parts of the frames Flow wants out of sight, and beside whatever those are in, for a frame with a tip's own fields.
-------------------------------------------------------------------------------

local _, ns = ...
local HT = {}
ns.helpTips = HT

HT.EVERY = 2       -- seconds between looks for a tip of Questie's
HT.LEVELS = 20     -- how far up from a tip its frames are followed
HT.DEEP = 12       -- how deep the parts of a frame are looked through
HT.SEEN = 0.01     -- drawn fainter than this, nobody sees it
HT.TELL = "Your action bars were blocked in a fight, most likely by Questie's hint about its new Journey. To put it right: "
    .. "out of a fight type /questie journey, close that window, then /reload."
-- What Questie's hint can hang from: its minimap button, and its buttons on the world map.
HT.QUESTIES = { "LibDBIcon10_Questie" }
for i = 1, 6 do HT.QUESTIES[i + 1] = "Krowi_WorldMapButtons" .. i end
-- The game's bars, as a blocked action names them ("StanceButton1:SetShown()").
HT.BARS = { "^StanceB", "^ActionButton%d", "^ActionBar", "^MultiBar", "^MultiCastA", "^MainActionBar", "^OverrideActionBar",
    "^PetActionB", "^PossessB", "^PossessActionB", "^ExtraActionB", "^Gamepad%a*ActionBar" }

-------------------------------------------------------------------------------
-- Reading the tips
-------------------------------------------------------------------------------

local NONE = {}
-- Is this frame one of the game's tips, up or closing? (HelpTipTemplateMixin's own: what it points at is taken off it as it goes.)
local function isTip(fr) return type(fr.AnchorAndRotate) == "function" and type(fr.relativeRegion) == "table" end
local function pack(fr) return { fr:GetChildren() } end
local function partsOf(fr)
    local ok, kids = pcall(pack, fr)
    return ok and kids or NONE
end
local function one(tip, ask)
    if not isTip(tip) then return nil end
    -- (One that's closing counts until the game takes it back: it's a child of what it hung from until then.)
    local who
    if ask then who = select(2, ask(tip, "info")) end
    return { tip = tip, parent = tip:GetParent(), on = tip.relativeRegion, who = who }
end
-- Finds tips and keeps an eye on them. The game has few and uses them again, so one seen once is only asked how it is now;
-- F.Look, which goes through frames for new ones, is for now and then. ask: issecurevariable.
function HT.Finder(ask)
    local F = { looked = 0, found = 0, last = nil }   -- (frames the last look went through; tips found so far, the last one's place)
    local known = setmetatable({}, { __mode = "k" })
    local done
    local function through(fr, level)
        for _, kid in ipairs(partsOf(fr)) do
            if not done[kid] and ns.MayRead(kid) then
                done[kid] = true
                F.looked = F.looked + 1
                if isTip(kid) then
                    if not known[kid] then F.found, F.last = F.found + 1, HT.NameOf(kid.relativeRegion) end
                    known[kid] = true
                elseif level > 1 then through(kid, level - 1) end
            end
        end
    end
    -- frames: whose tips are asked for: all their parts, and the frames beside them and beside all they're in (a tip can point
    -- at one frame and be a child of one it's in, as the game's bag tip). how: "inside": only their parts; "beside": only the rest.
    function F.Look(frames, how)
        done, F.looked = {}, 0
        if how ~= "beside" then for _, fr in ipairs(frames) do if ns.MayRead(fr) then through(fr, HT.DEEP) end end end
        if how ~= "inside" then
            local above = {}
            for _, fr in ipairs(frames) do
                for _ = 1, HT.LEVELS do
                    fr = ns.ParentOf(fr)
                    if not fr or above[fr] or not ns.MayRead(fr) then break end
                    above[fr] = true
                    through(fr, 1)
                end
            end
        end
        done = nil
    end
    -- The tips that are up: { { tip, parent, on = what it points at, who = the add-on that put it up, nil: the game } }.
    function F.Tips()
        if next(known) == nil then return NONE end
        local out = {}
        for tip in pairs(known) do
            local ok, e = pcall(one, tip, ask)
            if ok and e then out[#out + 1] = e end
        end
        return out
    end
    return F
end
HT.finder = HT.Finder(issecurevariable)

-- Are this client's tips made the way Flow knows them by? root, mixin: the game's HelpTip and HelpTipTemplateMixin
function HT.Known(root, mixin)
    return type(root) == "table" and type(mixin) == "table" and type(mixin.AnchorAndRotate) == "function"
end
-- The tips that are up, of those found so far; nil: this client's are another kind, so it can't be told.
function HT.Now()
    if not HT.Known(_G.HelpTip, _G.HelpTipTemplateMixin) then return nil end
    return HT.finder.Tips()
end
-- What a table of the game's has, by name and type, for a client whose tips are another kind: "framePool table, Show function".
function HT.Shape(name, tbl)
    if type(tbl) ~= "table" then return name .. ": " .. type(tbl) end
    local list = {}
    for k, v in pairs(tbl) do list[#list + 1] = tostring(k) .. " " .. type(v) end
    table.sort(list)
    return name .. ": " .. (#list > 0 and table.concat(list, ", ") or "empty")
end
-- The frames of these names that are there.
function HT.Frames(names)
    local out = {}
    for _, n in ipairs(names) do if type(_G[n]) == "table" then out[#out + 1] = _G[n] end end
    return out
end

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
        if W.seen or o.hint() ~= false then return end   -- (put away, or no Questie: nothing to look for)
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
    tips = function()
        HT.finder.Look(HT.Frames(HT.QUESTIES), "inside")
        return HT.Now()
    end,
    saved = saved, now = time,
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
-- tips: HT.Now's; seen: HT.HintSeen's; spared: names Flow leaves in sight for a tip; told: when the player was told, or nil; finder:
-- HT.Finder's.
function HT.LinesOf(tips, seen, spared, told, finder)
    local out = {}
    if not tips then out[1] = "  help tips: this client's are another kind, so Flow can't tell"
    elseif #tips == 0 then
        out[1] = string.format("  help tips: none up; %d found so far%s (the last look went through %d frames)", finder.found,
            finder.last and ", the last on " .. finder.last or "", finder.looked)
    end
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
    local tips = HT.Now()
    local out = HT.LinesOf(tips, HT.HintSeen(_G.Questie), ns.fade and ns.fade.Spared() or {}, saved().told, HT.finder)
    if not tips then
        out[#out + 1] = "    " .. HT.Shape("HelpTip", _G.HelpTip)
        out[#out + 1] = "    " .. HT.Shape("HelpTipTemplateMixin", _G.HelpTipTemplateMixin)
    end
    return out
end
