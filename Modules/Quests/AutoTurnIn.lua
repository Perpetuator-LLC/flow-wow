-- Finished quests are turned in for you when you talk to the NPC: Flow picks
-- the finished quest from their list, presses Complete, and takes the reward.
--   * Several rewards to choose from: Flow stops and lets you pick (the big
--     green arrow marks its pick, Gear/QuestRewards.lua).
--   * A quest that takes gold from you: left to you.
--   * Hold Ctrl (or Shift) as you click the NPC and the whole visit is yours (26.53.35, Visit.lua).
-- On by default; the box in /flow settings, or /flow turnin on|off.
--
-- New quests are accepted for you too (since 0.35.106; before, only quests
-- your party shared were): after any turn-ins, Flow opens the NPC's first
-- new quest (not grey, not repeatable) and accepts it. A quest offered any
-- other way (an item that starts one) is accepted too. Not with your quest
-- log full, and not quests another player offers (QuestShare.lua does your
-- party's). /flow accept on|off.
-- 0.35.779: only in the zones you've ticked; 0.35.791: only your route's
-- quests, or everything (two ticks on the quest window, AcceptBar.lua).
-- 0.35.826: every offer goes through AT.Decide, and one the route hasn't
-- caught up with (the quest a turn-in just unlocked) waits for the route.
-- 26.53.31: one that starts an escort or a fight the moment it's accepted is
-- never accepted for you: its page stays open (StartsNow.lua).

local _, ns = ...
local AT = {}
ns.autoTurnIn = AT

-- Two ticks (0.35.791): "only auto accept the quests that are part of the Flow route ... and the other
-- one says auto accept all ... Control always overrides ... if they right click on any NPC that has a
-- quest, boom, they take it." ns.db.quests.autoAccept is the route's tick (on unless you turned it off,
-- as the one box was before); ns.db.quests.acceptAll is Everything (off until you tick it).
function AT.RouteOn() return ns.db.quests.autoAccept ~= false end
function AT.AllOn() return ns.db.quests.acceptAll == true end
function AT.AcceptOn() return AT.RouteOn() or AT.AllOn() end
function AT.AcceptEnabled()
    if not AT.AcceptOn() then return false end
    if AT.Paused() then return false end   -- (this visit is yours to do)
    return true
end

-- Which quests Flow takes for you (0.35.791). It was "any quest in your zones" (0.35.779), then "only your
-- route's in a city" (0.35.789); now one rule everywhere: with Flow's route ticked, the quests your route
-- has you pick up (in your zones, a city's class quests and those leading into your zones: Nav.lua) and a
-- quest an item of yours starts; with Everything ticked, any quest, grey ones too. A quest you take by hand
-- in a zone you haven't ticked still brings up the zone note (ZoneNotice.lua), whose Quest here puts its
-- quests on your route, and so in Flow's hands. Repeatable hand-ins are always yours (they spend things).
--   all, route: the two ticks; onRoute: a pickup step on your route; fromItem: no NPC offers it.
function AT.Allows(all, route, onRoute, fromItem)
    if all then return true end
    return (route and (onRoute == true or fromItem == true)) and true or false
end
-- Pure: is quest `id` a pickup step of `plan` ({ { goal = { key, title } } })? Lists that give no id
-- (an NPC's plain list) are matched by the quest's title.
function AT.PickupOnRoute(plan, id, title)
    local want = type(id) == "number" and ("pickup:" .. id) or nil
    if not want and type(title) ~= "string" then return false end
    for _, s in ipairs(plan or {}) do
        local g = s.goal
        if g and want and g.key == want then return true end
        if g and not want and g.title == title and type(g.key) == "string" and g.key:find("^pickup:") then return true end
    end
    return false
end
-- May Flow take quest `id` (or, with no id, the one called `title`)? why: the words when it may not.
function AT.MayTakeHere(id, title, fromItem)
    local N = ns.nav
    local onRoute = AT.PickupOnRoute(N and N.plan, id, title)
    if AT.Allows(AT.AllOn(), AT.RouteOn(), onRoute, fromItem) then return true end
    return false, "not on Flow's route"
end
-- The quests Flow accepted itself, so taking one doesn't count as yours
-- (ZoneNotice.lua asks about a zone only after you take one by hand).
AT.byFlow = {}
function AT.ByFlow(id) return id ~= nil and AT.byFlow[id] == true end
-- (0.35.828) And the ones your party shared that Flow took (QuestShare.lua). Journal.lua writes down who
-- took each quest: "did Flow put this in my log?" had no answer before.
AT.byParty = {}
-- Pure: who took quest id: "Flow", "Flow (a party member's)" or "you" (by hand, or the game itself).
function AT.Who(id, byFlow, byParty)
    if id == nil then return "you" end
    if (byFlow or AT.byFlow)[id] == true then return "Flow" end
    if (byParty or AT.byParty)[id] == true then return "Flow (a party member's)" end
    return "you"
end
local told
local function leftToYou(title, why)
    ns:Log("quests", "auto accept: left to you (" .. tostring(why) .. "): " .. tostring(title))
    if not told then   -- (once a session: it's the rule, not news each time)
        told = true
        ns:Print(AT.LEFT_WORDS)
    end
end
AT.LEFT_WORDS = "Flow accepts only its route's quests for you; the others are yours to take (turn-ins still happen). Tick Accept everything on the quest window to take them all."

-- The first new quest worth opening in an NPC's list
-- ({ { id, trivial, repeatable }, ... }): its position and id, or nil.
-- Grey (trivial) and repeatable quests are left to you (grey ones taken
-- too when `grey`: Accept everything). allow(q), when given, must say yes
-- too (AT.Decide: ok, why, verdict); the third value is the first worth
-- taking that it said no to, then why and its verdict ("wait" first, then
-- "hold": a quest that starts at once is opened after the others).
local RANK = { wait = 4, hold = 3, lean = 2, shown = 0 }   -- (any other: 1)
function AT.PickAvailable(list, allow, grey)
    local refused, why, verdict
    for i, q in ipairs(list or {}) do
        if (grey or not q.trivial) and not q.repeatable then
            local ok, w, v = true, nil, nil
            if allow then ok, w, v = allow(q) end
            if ok then return i, q.id, refused, why, verdict end   -- (0.35.784: and what was said no to before it, as its comment says)
            -- (0.35.826) The verdict too (AT.Decide): "wait" (for the route) wins over "leave", so a
            -- follow-up the route hasn't heard of yet isn't given up because a quest before it isn't Flow's.
            if not refused or (RANK[v] or 1) > (RANK[verdict] or 1) then refused, why, verdict = q, w, v end
        end
    end
    return nil, nil, refused, why, verdict
end

-- Accept the quest on screen? Only when it's on, not one another player
-- offers, and with room in your quest log (nil: can't tell, go ahead).
function AT.ShouldAccept(enabled, fromPlayer, freeSlots)
    return (enabled and not fromPlayer and (freeSlots == nil or freeSlots > 0)) and true or false
end

local function freeSlots() return ns.quests and ns.quests.FreeSlots and ns.quests:FreeSlots() end
local function canTakeMore() return AT.ShouldAccept(AT.AcceptEnabled(), false, freeSlots()) end

-------------------------------------------------------------------------------
-- One decision for every offer, and the route catches up first (0.35.826)
--
-- "I turned in Alliance Relations at Takata Steelblade ... two quests to accept ... Flow didn't accept
-- them. I pressed Escape, talked to him again, and both were accepted at once." (The same at Warug
-- Bonesplitter: The Burning of Spirits, opened straight after the reward.) Since 0.35.791 Flow's route
-- tick takes a quest when it's a pickup step of the route, and the route hears of a quest a turn-in
-- unlocks only when it next reads the game (1 s after QUEST_TURNED_IN, then a few frames). The game shows
-- the follow-up in the same moment as the turn-in, so it was refused as "not on Flow's route": the log
-- said so at 15:09:10, and the route had both quests at 15:09:12.
--
-- Now every offer (an NPC's gossip list, a plain list, the quest a turn-in opens, a quest an item starts,
-- a quest your party shares) goes through AT.Decide. A quest the route refuses while the route is behind
-- the game (a quest was turned in or accepted after the route last read your quests) waits for it, up to
-- AT.ROUTE_WAIT seconds, and is decided again, while the same window is up. Ctrl held (at the click or
-- pressed while it waits) still leaves it to you.
-------------------------------------------------------------------------------
AT.ROUTE_WAIT, AT.ROUTE_POLL = 6, 0.25
AT.changedAt = nil   -- GetTime() of the last quest turned in or accepted
AT.page = 0          -- counts the quest windows the game opened: a wait ends when another comes up
function AT.NoteChange(at) AT.changedAt = at or GetTime() end
-- When the route's plan last read the game (Nav.lua, N.planReadAt); math.huge with no route at all.
function AT.RouteReadAt()
    local N = ns.nav
    if not N then return math.huge end
    return N.planReadAt
end
-- Pure: is the route behind the game? changedAt: the last quest change; readAt: when the plan's steps
-- were read (nil: never).
function AT.RouteBehind(changedAt, readAt)
    if type(changedAt) ~= "number" then return false end
    return (type(readAt) == "number" and readAt or -math.huge) <= changedAt
end
-- Pure: a quest the route refuses: "wait" for the route (it's behind, and hasn't been waited for long
-- enough), or "leave" it to you.
function AT.OnRefuse(behind, waited, limit)
    if behind and (waited or 0) < (limit or AT.ROUTE_WAIT) then return "wait" end
    return "leave"
end
-- Pure: the one auto-accept decision. o: { held (the visit is by hand: Visit.lua), free (quest log slots, nil: can't tell),
-- fromPlayer (another player offers it), party (they're in your group), shared (accepting your party's
-- quests is on, QuestShare.lua), repeatable, route, all (the quest window's two ticks), onRoute (a pickup
-- step of the route), fromItem (an item of yours starts it), behind (AT.RouteBehind), waited (seconds),
-- rival (words: it undoes a quest you're on, Rivals.lua), sharedAll, fit, fitWhy (a shared quest: QS.Fit),
-- starts (words: it starts an escort or a fight at once, StartsNow.lua), list (offered in an NPC's list, not on its page),
-- lean (words: your log is nearly full, or its dungeon waits its turn, LeanLog.lua),
-- room (words: the slots left are for others on the route, or a hand-in comes first, LogRoom.lua) }
-- -> "accept" | "wait" | "leave" (yours: not Flow's kind of quest) | "rival" (it undoes a quest you're on:
-- Rivals.lua says so) | "hold" (it starts at once: Accept is yours to press) | "lean" (it waits: finish what you have
-- first) | "skip" (Flow isn't to act), and why.
function AT.Decide(o)
    o = o or {}
    if o.held then return "skip", "you're doing this visit by hand (Ctrl or Shift)" end
    if o.free ~= nil and o.free <= 0 then return "skip", "your quest log is full" end
    if o.fromPlayer then
        if o.party and o.shared then
            -- (0.35.950) A shared quest is chosen too (QuestShare.lua, QS.Fit): a rival of a quest you're
            -- on is never taken, and one that doesn't fit you (far from your level, nowhere Flow could
            -- lead you, your log nearly full) is left on its window for you, unless "Accept everything
            -- my party shares" is ticked (o.sharedAll). fit nil: nothing known of it, taken as before.
            if o.rival then return "rival", o.rival end
            if o.starts then return "hold", o.starts end   -- (nothing says a shared one can't start: held too)
            if o.sharedAll or o.fit == nil or o.fit == true then return "accept", "your party shared it" end
            return "leave", o.fitWhy or "a shared quest that doesn't fit you"
        end
        return "skip", "another player offers it"
    end
    if o.repeatable then return "skip", "a repeatable hand-in" end
    if not (o.route or o.all) then return "skip", "accepting quests is off" end
    -- (0.35.844) A rival of a quest you're on (Rivals.lua): never taken for you, Accept everything or not.
    if o.rival then return "rival", o.rival end
    -- Your log is nearly full, or its dungeon waits: not taken for you, Accept everything or not. (One still on the route is:
    -- you were on your way to it.)
    local lean = o.room or not o.onRoute and o.lean or nil
    if lean and not o.fromItem then
        if AT.OnRefuse(o.behind, o.waited, o.limit) == "wait" then return "wait", "the route hasn't read your quests since the last one turned in or accepted" end
        return "lean", lean
    end
    -- (26.53.31) On its page: held, on the route or not. In a list: only one Flow would have taken is opened, to be held there.
    if o.starts and not o.list then return "hold", o.starts end
    if AT.Allows(o.all, o.route, o.onRoute, o.fromItem) then
        if o.starts then return "hold", o.starts end
        return "accept", o.all and "Accept everything" or (o.onRoute and "a pickup on Flow's route" or "an item of yours starts it")
    end
    if AT.OnRefuse(o.behind, o.waited, o.limit) == "wait" then
        return "wait", "the route hasn't read your quests since the last one turned in or accepted"
    end
    return "leave", "not on Flow's route"
end
-- The facts for AT.Decide, from the game and Flow's route. at: { list = true (in an NPC's list), number (the quest's, when
-- the list gives its place there as id), page (the objectives on the quest's page), anyway (what Flow would do if the
-- visit weren't by hand) }.
function AT.Facts(id, title, fromItem, waited, at)
    local N = ns.nav
    -- (A quest that waited for its lead-in, offered now: it waits for nothing, and the route is behind: LeadIns.lua.)
    if ns.leadIns then pcall(ns.leadIns.OfferedHere, id) end
    local rival
    if type(id) == "number" and ns.rivals and ns.rivals.OfferWords then
        local ok, words = pcall(ns.rivals.OfferWords, id, title)
        rival = ok and words or nil
    end
    at = at or {}
    local kind, by = ns.startsNow.Now(id or at.number, title, at.page)
    local okL, lean = pcall(ns.leanLog.Offer, type(id) == "number" and id or nil, title, AT.AllOn())
    if not okL then ns:Log("quests", "lean log: " .. tostring(lean)); lean = nil end
    return { lean = lean, room = type(id) == "number" and ns.logRoom.Waits("pickup:" .. id) or nil, starts = kind and ns.startsNow.Why(kind, by) or nil, startsKind = kind, list = at.list, held = not at.anyway and AT.Paused(), route = AT.RouteOn(), all = AT.AllOn(), free = freeSlots(),
             onRoute = AT.PickupOnRoute(N and N.plan, id, title), fromItem = fromItem and true or false,
             behind = AT.RouteBehind(AT.changedAt, AT.RouteReadAt()), waited = waited or 0, rival = rival }
end

-- What came and what was decided, for the diagnostics ("--- auto accept"): the order the game sends its
-- quest events in, and each verdict with its reason, so a quest left to you says why.
AT.trail, AT.TRAIL = {}, 40
local function trail(text)
    local t = AT.trail
    t[#t + 1] = string.format("%s %.2f %s", date("%H:%M:%S"), GetTime(), text)
    while #t > AT.TRAIL do table.remove(t, 1) end
end
AT._trail = trail   -- (tests)
local lastPage
-- A quest window the game opened (or closed, or a quest event): counted, and in the trail. An offer
-- straight after the reward page means a turn-in just happened, whether or not QUEST_TURNED_IN came yet.
function AT.Saw(event)
    trail(event)
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" or event == "QUEST_DETAIL"
        or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
        if lastPage == "QUEST_COMPLETE" and event ~= "QUEST_COMPLETE" then AT.NoteChange() end
        AT.page = AT.page + 1
        lastPage = event
    end
end
for _, ev in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED" }) do
    ns:On(ev, function() AT.NoteChange(); trail(ev) end)
end
for _, ev in ipairs({ "QUEST_FINISHED", "GOSSIP_CLOSED" }) do
    ns:On(ev, function()
        if lastPage == "QUEST_COMPLETE" then AT.NoteChange() end   -- (the reward page closed: taken, most likely)
        trail(ev)
    end)
end
local function logAccept(what) ns:Log("quests", "auto accept: " .. what) end
local function after(since) return since and string.format("after waiting %.1f s for the route", GetTime() - since) or nil end
local function note(kind, title, verdict, why)
    trail(kind .. ": " .. tostring(verdict) .. " " .. tostring(title) .. (why and (" (" .. why .. ")") or ""))
end

-- Why a quest isn't on Flow's route, in words, when Flow can tell (0.35.828). "Felgur Twocuts offered a
-- level 35 quest and it wasn't accepted": the log said only "not on Flow's route", so whether that was
-- the Quest levels limit or a bug couldn't be read back. Pure: the quest's level against yours and the
-- limit (Flow menu, Quest levels), or nil when it's within it.
function AT.LevelWords(questLevel, level, above)
    if type(questLevel) ~= "number" or type(level) ~= "number" or type(above) ~= "number" then return nil end
    local over = questLevel - level
    if over <= above then return nil end
    return string.format("a level %d quest, %d above your level %d; Quest levels takes up to %d above you", questLevel, over, level, above)
end
-- The same from the game and the quest data: gameLevel, the level the game's list gave (else the quest
-- data's), then any other reason the quest data knows (QuestData.lua, Q:WhyNot).
function AT.WhyOff(id, gameLevel)
    local Q = ns.quests
    local raw
    if type(id) == "number" and Q and Q.QuestieGet then
        local ok, r = pcall(Q.QuestieGet, Q, "GetQuest", id)
        raw = ok and type(r) == "table" and r or nil
    end
    local level = ns.api.Safe(UnitLevel("player"))
    local qLevel = tonumber(gameLevel) or (raw and tonumber(raw.level)) or nil
    -- (26.52.43: a dungeon's quest goes by the dungeon's levels, and that's the reason to give.)
    local fit = ns.dungeons and ns.dungeons.Fit and ns.dungeons.Fit(id)
    local words
    local off = ns.dungeons and ns.dungeons.Unpicked and ns.dungeons:Unpicked(id)   -- (26.52.44: not one of your runs)
    if off then words = off.words
    elseif fit then words = fit.why
    else words = AT.LevelWords(qLevel and qLevel > 0 and qLevel or nil, level, Q and Q.Above and Q.Above() or nil) end
    if words or not raw or not (Q.WhyNot and Q.WhyText) then return words end
    local ok, code, arg = pcall(Q.WhyNot, Q, raw)
    if not ok or not code then return nil end
    return Q.WhyText(code, arg, level, function(q)
        local okN, r = pcall(Q.QuestieGet, Q, "GetQuest", q)
        return okN and type(r) == "table" and r.name or nil
    end)
end

-- Is the window an offer came in still up? kind: "gossip", "greeting", "detail"; id: the quest on a detail
-- page. (A frame this client doesn't have: yes, and the game's own lists decide.)
function AT.StillUp(kind, id)
    local f
    if kind == "gossip" then f = GossipFrame
    elseif kind == "greeting" then f = QuestFrameGreetingPanel
    elseif kind == "detail" then f = QuestFrameDetailPanel end
    if f and f.IsShown and not f:IsShown() then return false end
    if kind == "detail" and id and GetQuestID and GetQuestID() ~= id then return false end
    return true
end

-- (0.35.870) Pure: what to say in chat when a quest window offers one Flow leaves for a reason (more: its
-- words, AT.WhyOff), or nil. "As soon as I saw them I talked to them, they had the quest, but when I accepted
-- it, it was the higher level quest": Rigger Gizelton's level 38 Gizelton Caravan, where Flow's step was Cork
-- Gizelton's Bodyguard for Hire. plan: the route ({ { goal = { key, text } } }); its first step is named
-- when it's an Accept step of another quest.
function AT.WrongWords(title, id, more, plan)
    if type(more) ~= "string" or more == "" then return nil end
    local s = string.format("%s isn't on your route: %s.", tostring(title or "This quest"), more)
    local first = type(plan) == "table" and plan[1] and plan[1].goal or nil
    if type(first) == "table" and type(first.key) == "string" and first.key:find("^pickup:")
        and first.key ~= ("pickup:" .. tostring(id)) and type(first.text) == "string" then
        s = s .. " Flow's step is " .. first.text .. "."
    end
    return s
end

-- After an offer's quests were judged: "wait" asks again in a moment (the route first reads the game),
-- "leave" says it's yours. since: when the wait began (nil: this is the first look). again(since): judge
-- the same window again. id: the quest's id when the window gives one; level: the level the game's list
-- gave (both for the reason a quest is left to you, AT.WhyOff).
local function settle(kind, page, verdict, title, why, since, again, id, level)
    local waited = since and (GetTime() - since) or 0
    if verdict == "leave" then
        -- (26.52.17) The route's own reason (OffRoute.lua, which says it on the quest's page too), else what the quest data says.
        local reason = ns.offRoute and ns.offRoute.Why(id, { level = level, title = title })
        local ok, more = pcall(AT.WhyOff, id, level)
        more = reason and ns.offRoute.Words(reason) or (ok and more) or nil
        if more then why = why .. ": " .. more end
    end
    if not (since and verdict == "wait") then   -- (the first wait and the outcome, not every look between)
        note(kind, title, verdict, why .. (waited > 0 and string.format(", after %.1f s", waited) or ""))
    end
    if verdict == "wait" then
        if not since then
            logAccept("waiting for the route before deciding " .. tostring(title))
            local N = ns.nav
            if N and N.RequestCollect and not (N.Busy and N.Busy()) then pcall(N.RequestCollect, "a quest offered after a quest change") end
        end
        local start = since or GetTime()
        C_Timer.After(AT.ROUTE_POLL, function()
            if AT.page ~= page then note(kind, title, "dropped", "another window came up") return end
            if not AT.StillUp(kind, id) then note(kind, title, "dropped", "the window closed") return end
            local ok, err = pcall(again, start)
            if not ok then note(kind, title, "error", tostring(err)) end
        end)
    elseif verdict == "leave" then
        leftToYou(title, why .. (waited > 0 and string.format(" (the route was waited for %.1f s)", waited) or ""))
    elseif verdict == "rival" then   -- (0.35.844: Rivals.lua says why in chat, once a quest)
        logAccept("not taken, a rival quest: " .. tostring(why))
    elseif verdict == "lean" then   -- (the quest window says why: LeanLog.lua)
        logAccept("left to you (" .. tostring(why) .. "): " .. tostring(title))
        ns.leanLog.Page(title, why)
    elseif verdict == "hold" then   -- (26.53.31: the bar on the quest window says why, StartsNow.lua)
        logAccept("its page is yours to accept (" .. tostring(why) .. "): " .. tostring(title))
    end
end
-- Gossip lists give quest ids; older lists only titles.
local function allowFor(since, byTitle)
    local waited = since and (GetTime() - since) or 0
    return function(q)
        local v, why = AT.Decide(AT.Facts(not byTitle and q.id or nil, q and q.title, false, waited, { list = true, number = q.number }))
        if v == "hold" and ns.visit.WasShown(q.number or (not byTitle and q.id) or nil, q.title) then v, why = "shown", "its page was up already: open it when you're ready" end
        return v == "accept", why, v
    end
end

-- A list with nothing left for Flow to take but a quest that starts at once: its page is opened, once a visit, and
-- held there (detailOffer). open(): the game's own way to open it. -> true when it did.
local function openHeld(kind, q, verdict, why, since, open)
    if verdict ~= "hold" then return false end
    ns.visit.MarkShown(q.number or (kind == "gossip" and q.id) or nil, q.title)
    note(kind, q.title, "opening, not accepting", why .. (since and (", " .. after(since)) or ""))
    logAccept("opening " .. tostring(q.title) .. " last, for you to accept")
    open()
    return true
end

-- A visit you do by hand: what Flow would have done, for the diagnostics (Visit.lua, V.Left). list, byTitle: as allowFor's.
local function leftNew(list, byTitle)
    if not AT.ShouldAccept(AT.AcceptOn(), false, freeSlots()) then return end
    for _, q in ipairs(list) do
        if (AT.AllOn() or not q.trivial) and not q.repeatable then
            local v = AT.Decide(AT.Facts(not byTitle and q.id or nil, q.title, false, 0, { list = true, number = q.number, anyway = true }))
            if v == "accept" then ns.visit.Left("accept " .. tostring(q.title)) end
        end
    end
end
local function leftHandIn(title)
    if AT.TurnInOn() then ns.visit.Left("hand in " .. tostring(title)) end
end

-- Lines for the diagnostics.
function AT.Lines()
    local out = {}
    local read = AT.RouteReadAt()
    out[#out + 1] = string.format("ticks: Flow's route %s, everything %s; a quest that starts an escort or a fight %s; the route read your quests at %s, the last quest change %s: %s",
        AT.RouteOn() and "on" or "off", AT.AllOn() and "on" or "off", ns.startsNow.On() and "waits for you" or "is accepted too",
        type(read) == "number" and string.format("%.2f", read) or "never",
        AT.changedAt and string.format("%.2f", AT.changedAt) or "none",
        AT.RouteBehind(AT.changedAt, read) and "behind" or "caught up")
    for _, l in ipairs(ns.visit.Lines()) do out[#out + 1] = "  " .. l end
    if #AT.trail == 0 then out[#out + 1] = "  nothing offered since the reload" end
    for _, l in ipairs(AT.trail) do out[#out + 1] = "  " .. l end
    return out
end

function AT.TurnInOn() return ns.db.quests.autoTurnIn ~= false end
function AT.Enabled()
    if not AT.TurnInOn() then return false end
    if AT.Paused() then return false end   -- (this visit is yours to do)
    return true
end

-- Which reward to take: 0 when there's nothing to choose, 1 when there's
-- only one, nil (you choose) when there are several.
function AT.Reward(nChoices)
    nChoices = nChoices or 0
    if nChoices == 0 then return 0 end
    if nChoices == 1 then return 1 end
    return nil
end

-- The first finished quest in an NPC's list ({ { id, complete, repeatable }, ... }):
-- its position and id, or nil. A repeatable hand-in is left to you.
function AT.PickFinished(list)
    for i, q in ipairs(list or {}) do
        if q.complete and not q.repeatable then return i, q.id end
    end
end

-- Pure: is a quest a repeatable hand-in? flagged: the game's own word for it;
-- rawOf(id) -> the quest as the quest data has it; is(raw) -> repeatable.
-- (0.35.420: "on the Razorhide quests it accepted it twice in a row ... we
-- wasted 1 buff/mats". Only the list of new quests left repeatables alone,
-- and only by the game's flag. With Blood Shards in your bags Mangletooth's
-- blessings can be handed in at once, and every later page went through:
-- Complete, then the reward, then the next one when his window came back.)
function AT.IsRepeat(id, flagged, rawOf, is)
    if flagged then return true end
    if type(id) ~= "number" or not rawOf or not is then return false end
    local raw = rawOf(id)
    return raw ~= nil and is(raw) == true
end
-- The same, from the game's flag and Flow's quest data.
function AT.RepeatNow(id, flagged)
    local R = ns.repeatables
    local ok, yes = pcall(AT.IsRepeat, id, flagged,
        function(i) return ns.quests and ns.quests.QuestieGet and ns.quests:QuestieGet("GetQuest", i) end,
        R and R.Is)
    return ok and yes == true
end
-- On a quest's own page (offered, "have you finished?", the reward): is it a
-- repeatable hand-in? Then it's yours to press. say: tell the player once.
local toldRepeat
local function leftRepeat(say)
    local id = GetQuestID and GetQuestID()
    if not AT.RepeatNow(id) then return false end
    local title = tostring(GetTitleText and GetTitleText())
    ns:Log("quests", "auto turn-in: left to you (a repeatable hand-in): " .. title)
    if say and toldRepeat ~= title then
        toldRepeat = title
        ns:Print(title .. " is a repeatable hand-in: Flow leaves those to you, so nothing is spent that you didn't choose.")
    end
    return true
end

local function log(what) ns:Log("quests", "auto turn-in: " .. what) end

-- Gossip NPC (the chat window with several options): open a finished quest;
-- with none, open a new one (accepted on the next page, QUEST_DETAIL).
-- hand: you're doing this visit by hand; only note it.
local function gossipTurnIn(G, hand)
    if G and G.GetActiveQuests and G.SelectActiveQuest then
        local list = {}
        for _, q in ipairs(G.GetActiveQuests() or {}) do
            list[#list + 1] = { id = q.questID, complete = q.isComplete, title = q.title, repeatable = AT.RepeatNow(q.questID, q.repeatable) }
        end
        local i, id = AT.PickFinished(list)
        if hand then if i then leftHandIn(list[i].title) end return end
        if id then log("opening " .. tostring(list[i].title)); G.SelectActiveQuest(id); return true end
    elseif GetGossipActiveQuests and SelectGossipActiveQuest then
        -- Older clients: name, level, trivial, complete, ... (6 values per quest).
        local raw, list = { GetGossipActiveQuests() }, {}
        for k = 1, #raw, 6 do list[#list + 1] = { id = (k + 5) / 6, complete = raw[k + 3], title = raw[k] } end
        local i = AT.PickFinished(list)
        if hand then if i then leftHandIn(list[i].title) end return end
        if i then log("opening " .. tostring(list[i].title)); SelectGossipActiveQuest(i); return true end
    end
end
-- since: when a wait for the route began (settle), nil on the first look. hand: as gossipTurnIn's.
local function gossipNew(G, since, hand)
    local page = AT.page
    local again = function(s) gossipNew(G, s) end
    if G and G.GetAvailableQuests and G.SelectAvailableQuest then
        local list = {}
        for _, q in ipairs(G.GetAvailableQuests() or {}) do
            list[#list + 1] = { id = q.questID, title = q.title, trivial = q.isTrivial, level = q.questLevel,
                                repeatable = AT.RepeatNow(q.questID, q.repeatable or (q.frequency and q.frequency > 0)) }
        end
        if hand then return leftNew(list) end
        local i, id, refused, why, verdict = AT.PickAvailable(list, allowFor(since), AT.AllOn())
        if id then note("gossip", list[i].title, "opening", after(since)); logAccept("opening " .. tostring(list[i].title)); G.SelectAvailableQuest(id)
        elseif refused and not openHeld("gossip", refused, verdict, why, since, function() G.SelectAvailableQuest(refused.id) end) then settle("gossip", page, verdict, refused.title, why, since, again, refused.id, refused.level) end
    elseif GetGossipAvailableQuests and SelectGossipAvailableQuest then
        -- Older clients: name, level, trivial, frequency, repeatable, legendary, ignored (7 per quest).
        local raw, list = { GetGossipAvailableQuests() }, {}
        for k = 1, #raw, 7 do
            list[#list + 1] = { id = (k + 6) / 7, title = raw[k], trivial = raw[k + 2], repeatable = raw[k + 4] }
        end
        if hand then return leftNew(list, true) end
        -- (Only names here, and a place in the list for an id.)
        local i, _, refused, why, verdict = AT.PickAvailable(list, allowFor(since, true), AT.AllOn())
        if i then note("gossip", list[i].title, "opening", after(since)); logAccept("opening " .. tostring(list[i].title)); SelectGossipAvailableQuest(i)
        elseif refused and not openHeld("names", refused, verdict, why, since, function() SelectGossipAvailableQuest(refused.id) end) then settle("gossip", page, verdict, refused.title, why, since, again) end
    end
end
ns:On("GOSSIP_SHOW", function()
    AT.Saw("GOSSIP_SHOW")
    local G = C_GossipInfo
    if AT.Paused() then gossipTurnIn(G, true); gossipNew(G, nil, true) return end
    if AT.Enabled() and gossipTurnIn(G) then return end
    if canTakeMore() then gossipNew(G) end
end)

-- A plain list's new quests (no gossip); the same as gossipNew.
local function greetingNew(since, hand)
    if not (GetNumAvailableQuests and GetAvailableTitle and SelectAvailableQuest) then return end
    local page = AT.page
    local list = {}
    for i = 1, GetNumAvailableQuests() or 0 do
        local trivial, frequency, repeatable, _, number
        if GetAvailableQuestInfo then trivial, frequency, repeatable, _, number = GetAvailableQuestInfo(i) end
        if ns.leadIns and type(number) == "number" then pcall(ns.leadIns.OfferedHere, number) end   -- (where the client says which quest it is)
        list[#list + 1] = { id = i, number = type(number) == "number" and number > 0 and number or nil, title = GetAvailableTitle(i), trivial = trivial,
                            repeatable = repeatable or (type(frequency) == "number" and frequency > 0) }
    end
    if hand then return leftNew(list, true) end
    local i, _, refused, why, verdict = AT.PickAvailable(list, allowFor(since, true), AT.AllOn())
    if i then note("greeting", list[i].title, "opening", after(since)); logAccept("opening " .. tostring(list[i].title)); SelectAvailableQuest(i)
    elseif refused and not openHeld("greeting", refused, verdict, why, since, function() SelectAvailableQuest(refused.id) end) then settle("greeting", page, verdict, refused.title, why, since, greetingNew) end
end

-- Quest NPC with a plain list of quests (no gossip): a finished one, else a new one.
ns:On("QUEST_GREETING", function()
    AT.Saw("QUEST_GREETING")
    local hand = AT.Paused()
    if (hand or AT.Enabled()) and GetNumActiveQuests and GetActiveTitle and SelectActiveQuest then
        local list = {}
        for i = 1, GetNumActiveQuests() or 0 do
            local title, complete = GetActiveTitle(i)
            list[#list + 1] = { id = i, complete = complete, title = title }
        end
        local i = AT.PickFinished(list)
        if hand then if i then leftHandIn(list[i].title) end
        elseif i then log("opening " .. tostring(list[i].title)); SelectActiveQuest(i); return end
    end
    if hand then greetingNew(nil, true) elseif canTakeMore() then greetingNew() end
end)

-- A quest offered to you on its own page (from an NPC's list, straight after a turn-in, or an item that
-- starts one): accept it. id: the quest on the page; since: as gossipNew. on (tests): { title, text }, the page's.
function AT.Take() AcceptQuest() end
local function detailOffer(id, since, on)
    local page = AT.page
    on = on or { title = GetTitleText and GetTitleText(), text = GetObjectiveText and ns.api.Safe(GetObjectiveText()) or nil }
    local title = on.title
    local fromItem = not UnitExists("npc")   -- (an item you used starts it: you asked for it)
    local facts = AT.Facts(id, title, fromItem, since and (GetTime() - since) or 0, { page = on.text })
    local v, why = AT.Decide(facts)
    if v == "accept" then
        note("detail", title, "accepted", why .. (since and (", " .. after(since)) or ""))
        logAccept("accepted " .. tostring(title))
        if id then AT.byFlow[id] = true end
        AT.Take()
        return
    end
    if v == "hold" then ns.startsNow.Hold(id, title, facts.startsKind) end
    settle("detail", page, v, title, why, since, function(s) detailOffer(id, s, on) end, id)
end
AT._gossipNew, AT._detailOffer = gossipNew, detailOffer   -- (tests)
-- The same page in a visit you do by hand: nothing is pressed or said; the line over the bar still tells an escort's.
function AT.DetailByHand(id, on)
    local facts = AT.Facts(id, on.title, not UnitExists("npc"), 0, { page = on.text, anyway = true })
    if facts.startsKind then ns.startsNow.Page(id, on.title, facts.startsKind) end
    if AT.ShouldAccept(AT.AcceptOn(), false, freeSlots()) and AT.Decide(facts) == "accept" then ns.visit.Left("accept " .. tostring(on.title)) end
end
ns:On("QUEST_DETAIL", function()
    AT.Saw("QUEST_DETAIL")
    local fromPlayer = UnitExists("npc") and UnitIsPlayer("npc") and true or false
    if AT.Paused() and not fromPlayer then
        if not (AT.RepeatNow(GetQuestID and GetQuestID())) then
            AT.DetailByHand(GetQuestID and GetQuestID(), { title = GetTitleText and GetTitleText(), text = GetObjectiveText and ns.api.Safe(GetObjectiveText()) or nil })
        end
        return
    end
    if not AT.ShouldAccept(AT.AcceptEnabled(), fromPlayer, freeSlots()) then return end   -- (a player's: QuestShare.lua)
    if QuestGetAutoAccept and QuestGetAutoAccept() then return end   -- the game took it already
    if leftRepeat() then return end
    detailOffer(GetQuestID and GetQuestID())
end)

-- "Have you finished?": press Complete (not for quests that take your gold).
ns:On("QUEST_PROGRESS", function()
    AT.Saw("QUEST_PROGRESS")
    if not (IsQuestCompletable and IsQuestCompletable()) then return end
    if AT.Paused() then if not AT.RepeatNow(GetQuestID and GetQuestID()) then leftHandIn(GetTitleText and GetTitleText()) end return end
    if not AT.Enabled() then return end
    if leftRepeat(true) then return end
    if GetQuestMoneyToGet and (GetQuestMoneyToGet() or 0) > 0 then
        log("left to you (it takes gold): " .. tostring(GetTitleText and GetTitleText()))
        return
    end
    CompleteQuest()
end)

-- The reward page: take it, unless there's a choice to make.
ns:On("QUEST_COMPLETE", function()
    AT.Saw("QUEST_COMPLETE")
    if AT.Paused() then if not AT.RepeatNow(GetQuestID and GetQuestID()) then leftHandIn(GetTitleText and GetTitleText()) end return end
    if not AT.Enabled() then return end
    if leftRepeat() then return end
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0
    local pick = AT.Reward(n)
    local title = GetTitleText and GetTitleText()
    if not pick then
        ns.questRewards.SayPick(title)
        log("waiting for you to pick a reward: " .. tostring(title))
        return
    end
    log("turned in " .. tostring(title))
    AT.NoteChange()   -- (0.35.826: before the game's QUEST_TURNED_IN, which may come after its next window)
    GetQuestReward(pick)
end)

-- Pure: the two ticks in words. route, all: AT.RouteOn(), AT.AllOn().
function AT.AcceptWords(route, all)
    if all then return "accept every quest for you (grey ones too; not repeatable hand-ins)" end
    if route then return "accept Flow's route quests for you (the others are yours to take)" end
    return "accept nothing for you"
end
-- /flow accept route | all | off (on: the same as route). The quest window's two ticks set the same.
ns.commands.accept = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "route" then ns.db.quests.autoAccept, ns.db.quests.acceptAll = true, false
    elseif arg == "all" then ns.db.quests.acceptAll = true
    elseif arg == "off" then ns.db.quests.autoAccept, ns.db.quests.acceptAll = false, false end
    if ns.acceptBar and ns.acceptBar.Refresh then pcall(ns.acceptBar.Refresh) end
    ns:Print(AT.AcceptWords(AT.RouteOn(), AT.AllOn())
        .. "  (" .. AT.HOLD_ALSO .. "; /flow accept route | all | off)")
end

ns.commands.turnin = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then ns.db.quests.autoTurnIn = (arg == "on") end
    ns:Print("turn in finished quests for you: " .. (ns.db.quests.autoTurnIn == false and "off" or "on")
        .. "  (" .. AT.HOLD_ALSO .. "; /flow turnin on|off)")
end

-------------------------------------------------------------------------------
-- Hold Ctrl (or Shift) to do it yourself (0.35.400), the whole visit through (26.53.35)
--
-- "When I get to Mangletooth and try to talk to him, there's like six quests
-- ... it just automatically goes through the quest. If we hit Control, it
-- would not automatically go into the quest, because I can't pick what
-- quests. I just want to look at them. Show it in the tooltip: hold Control
-- to not auto complete." Shift did this already; Ctrl does now too, and the
-- NPC's tooltip says so for anyone Flow would act at.
-- 26.53.35: "if I just did control, that means I'm in a cautious mode and I don't want it auto accepting or
-- auto completing. I want to do everything manual in that session." The key was asked again at each window,
-- so letting it go handed the next one back to Flow. Now it counts for the visit (Visit.lua).
-------------------------------------------------------------------------------
-- Is this visit to the NPC yours to do (or the key down now)? Asked by everything that acts at an NPC.
function AT.Paused() return ns.visit.Key() ~= nil or ns.visit.ByHand() ~= nil end
AT.HOLD = "Hold Ctrl as you click an NPC to do the whole visit yourself"   -- (the same words everywhere it's told)
AT.HOLD_ALSO = "h" .. AT.HOLD:sub(2)   -- (in the middle of a line)
AT.TIP = "Flow clicks through this NPC for you. Hold Ctrl as you click to do the whole visit yourself."
-- Pure: the tooltip's line for an NPC, or nil. acts: Flow would do something at them; byHand: V.Line's words, when
-- you're on a visit to them that you do yourself.
function AT.TipFor(acts, byHand)
    if not acts then return nil end
    return byHand or AT.TIP
end

-- Pure: would Flow accept or hand in anything at an NPC, by the quest data? o: { starts, ends (their quests' numbers),
-- done(id) (finished, in your log), on(id) (in your log), raw(id), available(raw), isRepeat(raw), turnIn, all, route, onRoute(id) }
function AT.ActsAt(o)
    if o.turnIn then
        for _, id in ipairs(o.ends or {}) do
            local raw = o.done(id) and o.raw(id)
            if raw and not o.isRepeat(raw) then return true end
        end
    end
    if o.all or o.route then
        for _, id in ipairs(o.starts or {}) do
            local raw = not o.on(id) and (o.all or o.onRoute(id)) and o.raw(id)
            if raw and not o.isRepeat(raw) and o.available(raw) then return true end
        end
    end
    return false
end
-- The same from the game, kept a moment (a tooltip is written again every fifth of a second).
local acts = {}   -- [npc id] = { at, yes }
function AT.ActsNow(npcId)
    if not npcId then return false end
    local talk = ns.visit.acted[npcId]   -- (a line of theirs Flow picked before: VendorTalk.lua)
    if (talk == "shop" and ns.vendorTalk.On()) or (talk == "one" and ns.oneChoice.On()) then return true end
    local c, now = acts[npcId], GetTime()
    if c and now - c.at < 2 then return c.yes end
    local Q, N, R = ns.quests, ns.nav, ns.repeatables
    local npc = Q:QuestieGet("GetNPC", npcId)
    local yes = false
    if npc then
        local ok, r = pcall(AT.ActsAt, { starts = npc.questStarts, ends = npc.questEnds, turnIn = AT.TurnInOn(), all = AT.AllOn(), route = AT.RouteOn(),
            done = function(id) return Q:InLog(id) and C_QuestLog and C_QuestLog.IsComplete and ns.api.Safe(C_QuestLog.IsComplete(id)) == true end,
            on = function(id) return Q:InLog(id) end, raw = function(id) return Q:QuestieGet("GetQuest", id) end,
            available = function(raw) return Q:Available(raw) end, isRepeat = function(raw) return R and R.Is and R.Is(raw) == true or false end,
            onRoute = function(id) return AT.PickupOnRoute(N and N.plan, id) end })
        yes = ok and r == true
    end
    if not c then c = {}; acts[npcId] = c end
    c.at, c.yes = now, yes
    return yes
end

-- The NPCs your route has you accept from or hand in to, as far as Flow does it for you: { [lower name] = true }.
-- (The route's own plan for what's accepted, as AT.MayTakeHere asks it; a hand-in from any step.)
local npcs, npcsAt = {}, 0
function AT.QuestNpcs()
    local now = GetTime()
    if now - npcsAt < 2 then return npcs end
    npcsAt = now
    wipe(npcs)
    local N = ns.nav
    local function add(g)
        for _, name in ipairs(type(g.npcs) == "table" and g.npcs or {}) do
            if type(name) == "string" then npcs[name:lower()] = true end
        end
    end
    if AT.AcceptOn() then
        for _, s in ipairs(N and N.plan or {}) do
            local g = s.goal
            if g and type(g.key) == "string" and g.key:find("^pickup:") then add(g) end
        end
    end
    if AT.TurnInOn() then
        for _, g in ipairs(N and N.Goals and N:Goals() or {}) do
            if type(g.key) == "string" and g.key:find(":done$") then add(g) end
        end
    end
    return npcs
end
local function addTip(tt)
    if not (tt and tt.GetUnit) then return end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and ns.api.Safe(unit) or nil
    if type(unit) ~= "string" or ns.api.Safe(UnitIsPlayer(unit)) or (UnitIsEnemy and ns.api.Safe(UnitIsEnemy("player", unit))) then return end
    local name = ns.api.Safe(UnitName(unit))
    if type(name) ~= "string" then return end
    local V = ns.visit
    local hand = V.HandAt(unit) and V.Line() or nil
    -- (By hand: said at the one you're with, whatever they have left; else where a quest or their list has something for Flow.)
    local would = (hand and (AT.AcceptOn() or AT.TurnInOn())) or AT.QuestNpcs()[name:lower()] == true or AT.ActsNow(ns.whoGives.NpcIdOf(unit))
    local line = AT.TipFor(would, hand)
    if line then tt:AddLine(line, 0.6, 0.8, 1, true) end
end
AT._addTip = addTip   -- (tests)
ns:Register("unitTipPart", "autoTurnIn", { order = 20, write = addTip })   -- (UnitTip.lua)
