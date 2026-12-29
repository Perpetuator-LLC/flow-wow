-------------------------------------------------------------------------------
-- Flow - Quests/Visit.lua
-- One visit to an NPC, from the click to the last of their windows, and whether you do it by hand (26.53.35).
--
-- "I held control, talked to him, and it showed that I needed to accept the quest. And so then I clicked accept, and then
-- it immediately went through and auto completed that ... it should somehow be retained for that current target ... until
-- the user de-targets or unselects and the dialog closes. And then if the user right clicks again, then sure, let it auto rip."
-- Belnistrasz in Razorfen Downs, 28 Dec: Ctrl held as his window came up, Accept pressed three seconds later with the key
-- let go, and half a second after that the quest was handed in and the next one's page was up. The key was asked again at
-- each window, so it only counted while it was down.
--
-- Now it's asked once. Ctrl or Shift held as you talk to an NPC makes the visit yours: nothing is accepted, handed in or
-- picked from their list for you, through every window that follows (V.ByHand, which AutoTurnIn.lua's AT.Paused asks, and
-- through it everything that acts at an NPC: quests, a vendor's shop line, an NPC's only line). Ctrl pressed later, while a
-- window is up, makes the rest of the visit yours (not Shift: it's down for every capital you type in chat; held as the
-- next window comes up, it counts too). A quest a party member shares is a window of theirs: a visit of its own, by the same key.
--
-- A visit ends when its windows have been closed for V.GAP seconds, sooner when you let the target go or right-click the
-- NPC again, and when someone else's window comes up. The next one is automatic unless the key is held again.
--
-- The same visit says which quests' pages Flow has opened already (StartsNow.lua). There is no second notion of one.
-------------------------------------------------------------------------------

local _, ns = ...
local V = {}
ns.visit = V

V.GAP = 1.5         -- seconds without a window that end a visit (the next window comes within the server's answer)
V.JUST = 0.4        -- let go this long before the window came up still counts: the window takes the server's answer to open

V.now = nil         -- { who, shown = { [quest id or title] = true }, said, at, closedAt, list, hand = { key, at, later }, left = {}, target }
V.keyUp = nil       -- { key, at }: the last time Ctrl or Shift was let go
V.past = {}         -- the last visits you did by hand, for the diagnostics
V.KEEP = 6
V.acted = {}        -- [npc id] = "shop" or "one": Flow picked a line of theirs for you this session (VendorTalk.lua), so it would again

local function barNow() if ns.acceptBar then pcall(ns.acceptBar.Refresh) end end
local function trail(text) if ns.autoTurnIn then ns.autoTurnIn._trail(text) end end

-- The key that's down: "Ctrl", "Shift" or nil.
function V.Key()
    if IsControlKeyDown and IsControlKeyDown() then return "Ctrl" end
    if IsShiftKeyDown and IsShiftKeyDown() then return "Shift" end
    return nil
end
-- Pure: the key that counts for a window coming up at `now`: down, or (a visit's first window) let go a moment before.
function V.KeyFor(down, up, now)
    if down then return down end
    if type(up) == "table" and now >= up.at and now - up.at <= V.JUST then return up.key end
    return nil
end

-------------------------------------------------------------------------------
-- Who you're talking to
-------------------------------------------------------------------------------
-- { there, guid, name, player }: name and GUID may each be hidden (nil).
function V.Who(unit)
    unit = unit or "npc"
    if not UnitExists(unit) then return { there = false } end
    return { there = true, guid = ns.api.Safe(UnitGUID(unit)), name = ns.api.Safe((UnitName(unit))), player = ns.api.Safe(UnitIsPlayer(unit)) and true or false }
end
-- Pure: the same one? By number where both have one, else by name. Neither can be told: the same, for a visit of yours
-- ended by mistake is quests done for you that you wanted to do yourself.
function V.Same(a, b)
    if a.there ~= b.there then return false end
    if a.guid and b.guid then return a.guid == b.guid end
    if a.name and b.name then return a.name == b.name end
    return true
end
-- Is one of the game's NPC windows on screen?
function V.WindowUp()
    for _, f in ipairs({ GossipFrame or false, QuestFrame or false }) do
        if f and f.IsShown and f:IsShown() then return true end
    end
    return false
end

-------------------------------------------------------------------------------
-- The visit
-------------------------------------------------------------------------------
local function hand(v, key, now, later)
    if v.hand then return end
    v.hand = { key = key, at = now, later = later or nil, clock = date("%H:%M:%S") }
    trail(string.format("by hand from here: %s %s", key, later and "pressed with the window up" or "held at the click"))
    barNow()
end
-- why: what ended it, for the diagnostics.
function V.End(why, now)
    local v = V.now
    if not v then return end
    V.now = nil
    if v.hand then
        v.hand.till, v.hand.why = date("%H:%M:%S"), why
        trail(string.format("by hand until here (%s, %.1f s)", why, (now or GetTime()) - v.hand.at))
        V.past[#V.past + 1] = v
        while #V.past > V.KEEP do table.remove(V.past, 1) end
        barNow()
    end
end
-- Pure: one visit by hand in a line.
function V.Says(v)
    local h = v.hand
    return string.format("by hand, %s to %s, %s (%s %s%s); left to you: %s", h.clock, h.till or "now",
        v.who.player and "a party member's quest" or v.who.name or "no NPC", h.key, h.later and "pressed with the window up" or "held at the click",
        h.why and ("; over: " .. h.why) or "", #v.left > 0 and table.concat(v.left, "; ") or "nothing, Flow had nothing to do")
end
function V.Lines()
    local out = {}
    for _, v in ipairs(V.past) do out[#out + 1] = V.Says(v) end
    if V.now and V.now.hand then out[#out + 1] = V.Says(V.now) end
    return out
end
local function gone(v, now) return v.closedAt ~= nil and now - v.closedAt > V.GAP end

-- One of the NPC's windows came up. list: the gossip list (which closes by its own event). who (tests): V.Who's.
function V.Window(list, now, who)
    now, who = now or GetTime(), who or V.Who()
    local v = V.now
    if v and (gone(v, now) or not V.Same(v.who, who)) then
        V.End(gone(v, now) and "the windows were closed" or "someone else's window", now)
        v = nil
    end
    local new = v == nil
    if new then
        v = { who = who, shown = {}, left = {}, at = now }
        V.now = v
    end
    v.closedAt, v.list = nil, list and true or false
    if not v.target then v.target = V.IsTarget(who) end
    local key = V.KeyFor(V.Key(), new and V.keyUp or nil, now)
    if key then hand(v, key, now) end
    return v
end
-- A window closed. list: the gossip list; it also closes as a quest's page opens, which closes nothing of the visit.
function V.Closed(list, now)
    local v = V.now
    if not v or (list and not v.list) then return end
    v.closedAt = now or GetTime()
    C_Timer.After(V.GAP + 0.1, function() V.Check(v) end)
end
-- A while after a window closed: is the visit over? up (tests): V.WindowUp's answer.
function V.Check(v, now, up)
    now = now or GetTime()
    if V.now ~= v or not gone(v, now) then return end
    if up == nil then up = V.WindowUp() end
    if up then v.closedAt = nil return end   -- (the game said closed once more than it closed)
    V.End("the windows were closed", now)
end

function V.IsTarget(who)
    if not who.there or not UnitExists("target") then return false end
    return V.Same(who, V.Who("target"))
end
-- With the windows closed: the target let go, or the NPC right-clicked again, is the end of the visit.
function V.TargetChanged(is, now)
    local v = V.now
    if not (v and v.closedAt and v.target) then return end
    if is == nil then is = V.IsTarget(v.who) end
    if not is then V.End("you let the target go", now) end
end
function V.Clicked(button, who, now)
    local v = V.now
    if not (v and v.closedAt and button == "RightButton") then return end
    who = who or V.Who("mouseover")
    if who.there and v.who.there and V.Same(v.who, who) then V.End("you clicked them again", now) end
end

-- Ctrl or Shift went down (or up).
function V.Pressed(key, down, now, up)
    now = now or GetTime()
    if not down then V.keyUp = { key = key, at = now } return end
    local v = V.now
    if not v or key ~= "Ctrl" then return end
    if up == nil then up = v.closedAt == nil or V.WindowUp() end
    if up then hand(v, key, now, true) end
end

-- Is the visit you're on yours to do? -> { key, at, later } or nil
function V.ByHand(now)
    local v = V.now
    if not (v and v.hand) then return nil end
    if gone(v, now or GetTime()) and not V.WindowUp() then return nil end
    return v.hand
end
-- What Flow would have done here (for the diagnostics).
function V.Left(what)
    local v = V.now
    if not (v and v.hand) then return end
    for _, w in ipairs(v.left) do if w == what then return end end
    v.left[#v.left + 1] = what
end

-- The line over Flow's bar on the quest window, while a visit is by hand and Flow would otherwise do something.
V.LINE = "By hand: Flow does nothing here for you. Close the window and click again without %s to have it back."
function V.Line()
    local h = V.ByHand()
    return h and V.LINE:format(h.key) or nil
end
-- Are you talking with a player (a quest they share)?
function V.With(what)
    local v = V.now
    return what == "player" and v ~= nil and v.who.player == true and not gone(v, GetTime())
end
-- Is `unit` the one whose visit you're doing by hand? (Their tooltip says so.)
function V.HandAt(unit)
    if not V.ByHand() then return false end
    local a, b = V.now.who, V.Who(unit)
    return a.there and b.there and V.Same(a, b) and ((a.guid and b.guid) or (a.name and b.name)) and true or false
end

-------------------------------------------------------------------------------
-- The quests shown in it (StartsNow.lua)
-------------------------------------------------------------------------------
function V.WasShown(id, title)
    local s = V.now and V.now.shown
    return s ~= nil and ((id ~= nil and s[id]) or (title ~= nil and s[title])) and true or false
end
function V.MarkShown(id, title)
    local v = V.now or { who = V.Who(), shown = {}, left = {}, at = GetTime() }
    V.now = v
    if id ~= nil then v.shown[id] = true end
    if title ~= nil then v.shown[title] = true end
end

-------------------------------------------------------------------------------
-- From the game (this file comes before everything that acts at an NPC, so the visit is known when they ask)
-------------------------------------------------------------------------------
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
    ns:On(ev, function() V.Window(ev == "GOSSIP_SHOW") end)
end
ns:On("GOSSIP_CLOSED", function() V.Closed(true) end)
ns:On("QUEST_FINISHED", function() V.Closed(false) end)
ns:On("PLAYER_TARGET_CHANGED", function() V.TargetChanged() end)
local KEYS = { LCTRL = "Ctrl", RCTRL = "Ctrl", LSHIFT = "Shift", RSHIFT = "Shift" }
ns:On("MODIFIER_STATE_CHANGED", function(key, down)
    if KEYS[key] then V.Pressed(KEYS[key], down == 1 or down == true) end
end)
if WorldFrame and WorldFrame.HookScript then
    WorldFrame:HookScript("OnMouseDown", function(_, button) V.Clicked(button) end)
end

ns:Register("testAside", "visit to an NPC", { of = function() return V end, none = { "now", "keyUp" }, empty = { "past", "acted" } })
