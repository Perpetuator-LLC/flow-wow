-------------------------------------------------------------------------------
-- Flow - InfoBarProfs.lua
-- Your professions on Flow Top Bar: a picture and a level each (26.53.75).
--
-- "It would be nice if we could put the professions up on the top bar, just like they look on your way in the flow router,
-- where we have the icon and then the level number ... if we click on fishing, it opens fishing ... sometimes users like to
-- put on special gear that increases it beyond the max. And so sometimes it's good to see if that gear is on."
--
-- One item of the bar ("Professions"), a tile for each profession this character has: the main ones, then First Aid,
-- Cooking and Fishing. The pictures and the rule for "at your cap" are the Flow Router's tabs' (ProfDrawer.lua).
--     [icon] 187 +8     white: it can still rise; +8: the game's own number for what gear, a food or a lure adds now
--     [icon] 150        orange: at the cap of its rank, with a higher rank to train (the tooltip says where)
--     [icon] 300 +5     quiet: as high as it goes
-- A small dot on its icon (26.53.203): its next rank can be learned close to where you are (Crafting/ProfNear.lua).
-- A click opens that profession's own window, the game's (C_TradeSkillUI.OpenTradeSkill, an ordinary call: the game shows its
-- window itself, Flow never does); another closes it. On Forever the gathering professions have one too (the diagnostics
-- of 30 Dec: Skinning's was read). Where the game won't open it: Flow Professions.
--
-- NOT KNOWN: which event tells that the bonus changed. The skill lines', gear's and your own buffs' are all followed, and
-- pointing at a tile reads it again: one that was behind then is counted for the diagnostics (PB.behind).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local PB = {}
ns.profBar = PB

PB.ID = "professions"
PB.LAST = { ["First Aid"] = 1, Cooking = 2, Fishing = 3 }   -- the order after the main ones
PB.SHORT = 2          -- what gives the bonus: this many named without Ctrl
PB.WORN = 19          -- the last slot gear is worn in

-------------------------------------------------------------------------------
-- What there is to show
-------------------------------------------------------------------------------
-- Pure: your professions in the bar's order, with plain numbers. list: A.ProfessionSlots' or A.Professions'
-- -> { { name, rank, max, mod (nil: none, or the game gives none), line, unsure } }
function PB.Sort(list)
    local out = {}
    for i, p in ipairs(list or {}) do
        if p.name and not p.other then
            local rank, max, mod = tonumber(A.Safe(p.rank)), tonumber(A.Safe(p.max)), tonumber(p.mod)
            local unsure = p.unsure or not rank or (max or 0) <= 0
            out[#out + 1] = { name = p.name, rank = not unsure and rank or nil, max = not unsure and max or nil, unsure = unsure or nil,
                              mod = mod and mod ~= 0 and mod or nil, line = p.line, at = (PB.LAST[p.name] or 0) * 100 + i }
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end
function PB.Read()
    local list = A.ProfessionSlots()
    if #list == 0 then list = A.Professions() end   -- (a client without the slots: the levels alone)
    return PB.Sort(list)
end

-- Which are left off the bar: this character's own choice.
local function off() return ns.db and ns.db.prof and ns.db.prof.barOff or {} end
-- Pure: those not left out; all of them when that would leave none.
function PB.Shown(list, left)
    local out = {}
    for _, p in ipairs(list or {}) do if not left[p.name] then out[#out + 1] = p end end
    return #out > 0 and out or list or {}
end
function PB.Find(list, name)
    for _, p in ipairs(type(list) == "table" and list or {}) do if p.name == name then return p end end
    return nil
end

-- Pure: "top" (it goes no higher), "cap" (a higher rank to train first), "open", or nil: its level isn't known.
function PB.State(p)
    if p.unsure then return nil end
    if ns.profDrawer.Capped(p) then return "cap" end
    return p.rank >= p.max and "top" or "open"
end
local function paint(c, s) return "|cff" .. c.hex .. s .. "|r" end
-- Pure: a tile's words. -> the level, the bonus (each nil: none)
function PB.Words(p)
    local state, T = PB.State(p), ns.theme
    if not state then return nil, nil end
    local s = tostring(p.rank)
    if state == "top" then s = paint(T.muted, s) elseif state == "cap" then s = paint(T.arrow, s) end
    return s, p.mod and paint(p.mod > 0 and T.good or T.bad, string.format("%+d", p.mod)) or nil
end
function PB.Parts(list)
    local out = {}
    for i, p in ipairs(PB.Shown(list, off())) do
        local text, aside = PB.Words(p)
        out[i] = { key = p.name, label = p.name, icon = ns.disposition.PROF_ICON[p.name] or ns.professions.ICON, text = text, aside = aside, dot = ns.profNear.Dot(p.name) }
    end
    return out
end

-------------------------------------------------------------------------------
-- What gives the bonus
-------------------------------------------------------------------------------
-- Pure: how much one line of a tooltip raises this profession by, or nil. ("Equip: Increased Herbalism +2.") The one reader of
-- such words is Fishing's (FishSkill.lua): another profession's name stands where it looks for Fishing.
function PB.Raises(text, prof)
    if type(text) ~= "string" then return nil end
    if prof == "Fishing" then return (ns.fishSkill.Read(text)) end
    local s, name = text:lower(), prof:lower()
    if s:find("fishing", 1, true) or not s:find(name, 1, true) then return nil end
    return (ns.fishSkill.Read((s:gsub(name, "fishing"))))
end
-- What you wear: { { name, lines = { words } } }.
function PB.Worn()
    local out = {}
    for slot = 1, PB.WORN do
        local link = A.Safe(GetInventoryItemLink("player", slot))
        if link then
            local words = {}
            for _, l in ipairs((ns.gear:TooltipLines(link))) do words[#words + 1] = l.left end
            out[#out + 1] = { name = link:match("%[(.-)%]") or "what you wear", lines = words }
        end
    end
    return out
end
-- { { name, amount, left = seconds (nil: it stays) } }, as far as Flow can read. worn: PB.Worn's
function PB.Gives(prof, worn)
    if prof == "Fishing" then return ns.fishSkill.On().parts end   -- (gear, food and lure)
    local out = {}
    for _, w in ipairs(worn) do
        local n = 0
        for _, l in ipairs(w.lines) do n = n + (PB.Raises(l, prof) or 0) end
        if n > 0 then out[#out + 1] = { name = w.name, amount = n } end
    end
    return out
end
local function sum(gives)
    local n = 0
    for _, g in ipairs(gives or {}) do n = n + g.amount end
    return n
end

-------------------------------------------------------------------------------
-- The next rank
-------------------------------------------------------------------------------
-- Pure: where a step's place is, in words: ", Orgrimmar, 340 yd". me: where you are; nameOf(map)
function PB.Where(points, me, world, nameOf)
    local best, bestD
    for _, pt in ipairs(points or {}) do
        local cont, wx, wy = world(pt)
        if me and me.wx and wx and cont == me.cont then
            local d = math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
            if not bestD or d < bestD then best, bestD = pt, d end
        end
    end
    best = best or (points and points[1])
    local name = best and best.map and nameOf(best.map)
    return (name and (", " .. name) or "") .. (bestD and string.format(", %d yd", math.floor(bestD + 0.5)) or "")
end
local function mapName(map)
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and info.name or nil
end
-- How the next rank is learned now: words, or nil when it has none. The skill plan's own rules and step (SkillPlan.lua).
function PB.Next(p)
    local SP = ns.skillPlan
    local level = A.Safe(UnitLevel("player")) or 0
    local tier = SP.Tier(p.name, p.rank, p.max, level, SP.TierSeen(p.name, p.max))
    if not tier then return nil end
    if not tier.ready then
        local asks = {}
        if p.rank < tier.skill then asks[1] = p.name .. " " .. tier.skill end
        if level < tier.level then asks[#asks + 1] = "level " .. tier.level end
        return string.format("%s %s asks for %s.", tier.name, p.name, #asks > 0 and table.concat(asks, " and ") or "more than you have")
    end
    local goal = SP.TierGoal(p.name, level)
    if not goal then return string.format("%s %s comes from a quest you've taken.", tier.name, p.name) end
    local N = ns.nav
    local where = goal.anywhere and "" or PB.Where(goal.points, N:PlayerPos(), function(pt) return N:ToWorld(pt.map, pt.x, pt.y) end, mapName)
    return goal.text .. where .. (goal.cost and goal.cost > 0 and (", " .. ns.Money(goal.cost)) or "") .. "."
end

-------------------------------------------------------------------------------
-- The tooltip
-------------------------------------------------------------------------------
local function giveWords(g, ctrl)
    return string.format("%s +%d%s", g.name, g.amount, ctrl and g.left and string.format(" (%d min left)", math.ceil(g.left / 60)) or "")
end
function PB.Detail(p)
    if p.unsure then return "You have it; the game doesn't say its level here." end
    return string.format("%d of %d%s", p.rank, p.max, p.mod and string.format(", %+d on you now", p.mod) or "")
end
-- Pure: the lines under it. o: { gives = PB.Gives', next = PB.Next's words, near = ns.profNear.Tip's (it has a dot), ctrl }
function PB.Lines(p, o)
    local out, state = {}, PB.State(p)
    local gives, ctrl, more = o.gives or {}, o.ctrl, false
    for i, l in ipairs(o.near or {}) do out[i] = l end
    if #gives > 0 then
        local names = {}
        for i, g in ipairs(gives) do if ctrl or i <= PB.SHORT then names[#names + 1] = giveWords(g, ctrl) end end
        more = #gives > #names or gives[1].left ~= nil
        out[#out + 1] = "From: " .. table.concat(names, ", ") .. (#gives > #names and string.format(" and %d more", #gives - #names) or "")
    end
    local rest = (p.mod or 0) - sum(gives)
    if rest ~= 0 and (p.mod or #gives > 0) then
        more = true
        if ctrl then
            out[#out + 1] = rest > 0 and string.format("%+d from something Flow can't name", rest) or string.format("The game itself counts %+d of that.", p.mod or 0)
        end
    end
    if state == "cap" and not o.near then
        out[#out + 1] = "At its cap: train the next rank."
        if o.next then out[#out + 1] = o.next end
    elseif state == "top" then out[#out + 1] = "As high as it goes."
    elseif o.next then
        more = true
        if ctrl then out[#out + 1] = "Next rank: " .. o.next end
    end
    if more and not ctrl then out[#out + 1] = "Ctrl: more" end
    return out
end
-- As the tooltip opens: the level read again, and what only the tooltip says.
function PB.Hover(c)
    if ns.infoBar.Again(PB.ID) then PB.behind = (PB.behind or 0) + 1 end
    c.ctrl = ns.nav.CtrlHeld() and true or false
    c.profGives, c.profNext, c.profNear = nil, nil, nil
    local p = PB.Find(PB.Read(), c.part)
    if not p or p.unsure then return end
    local okG, gives = pcall(function() return PB.Gives(p.name, p.name ~= "Fishing" and PB.Worn() or nil) end)
    c.profGives = okG and gives or nil
    local okN, words = pcall(PB.Next, p)
    c.profNext = okN and words or nil
    ns.profNear.Look()   -- (how far it is now)
    local okT, tip = ns.fallBack.Try("profession dots", ns.profNear.Tip, p.name)
    c.profNear = okT and tip or nil
    if not (okG and okN) then ns.problems.Note("data", "a profession's tooltip on Flow Top Bar", tostring(not okG and gives or words)) end
end

-------------------------------------------------------------------------------
-- The click
-------------------------------------------------------------------------------
-- The one place that touches the game (tests stand in for this, never for a game function). -> did it do it
function PB.Game(what, line)
    local T = C_TradeSkillUI
    if what == "close" then return T ~= nil and T.CloseTradeSkill ~= nil and (pcall(T.CloseTradeSkill)) end
    if not (T and T.OpenTradeSkill and line) then return false end
    local ok, opened = pcall(T.OpenTradeSkill, line)
    return ok and A.Safe(opened) == true
end
-- Is this profession's window the one that's open? (Not while the game's overview of all of them lies over it.)
function PB.IsOpen(prof)
    local name, frame = ns.craftHint.OpenProfession()
    if not (name and frame) or A.BaseProfession(name) ~= prof then return false end
    local book = frame.BookPage
    return not (book and book.IsShown and book:IsShown())
end
-- -> "opened", "closed", "flow" (Flow Professions instead), "fight" (not in one)
function PB.Click(prof, combat)
    if combat == nil then combat = InCombatLockdown() end
    local did
    local own = ns.professions._Frame()
    if combat then
        ns:Print(ns.infoBar.NAME .. ": " .. prof .. " can't be opened or closed in a fight; click again after it.")
        did = "fight"
    elseif PB.IsOpen(prof) then PB.Game("close"); did = "closed"
    elseif own and own:IsShown() and own.barProf == prof then own:Hide(); did = "closed"
    else
        local p = PB.Find(PB.Read(), prof)
        PB.last = { prof = prof, line = p and p.line, came = false }   -- (before the call: the game may show it in it)
        if PB.Game("open", p and p.line) then did = "opened"
        else
            ns.professions:Open()
            own = ns.professions._Frame()
            if own then own.barProf = prof end
            did = "flow"
        end
        PB.last.did = did
    end
    return did
end
ns:On("TRADE_SKILL_SHOW", function() if PB.last then PB.last.came = true end end)

-------------------------------------------------------------------------------
-- The item
-------------------------------------------------------------------------------
-- Its own options: a tick for each profession you have; the last one ticked stays.
PB.MENU = {}
local N_PROFS = #A.PROFESSION_NAMES
function PB.SetShown(name, on)
    local prof = ns.db.prof
    local left = {}
    for k in pairs(off()) do left[k] = true end
    left[name] = not on or nil
    if not on then
        local some = false
        for _, p in ipairs(PB.Read()) do some = some or not left[p.name] end
        if not some then return false end
    end
    prof.barOff = next(left) and left or nil
    ns.infoBar.Refresh()
    return true
end
-- First, for each with a dot: "Take me there".
for i = 1, N_PROFS do PB.MENU[i] = function() return ns.profNear.Row(i) end end
for i = 1, N_PROFS do
    PB.MENU[N_PROFS + i] = function()
        local p = PB.Read()[i]
        if not p then return nil end
        local function get() return PB.Find(PB.Shown(PB.Read(), off()), p.name) ~= nil end
        return ns.infoBar.TickRow("prof", p.name, get, function(on) PB.SetShown(p.name, on) end,
            { prof = p.name, tip = "On the bar, for this character. The last one stays: \"Remove from the bar\" takes them all off." })
    end
end

-- For the diagnostics: what each reads, by the game and by Flow, and what the bar says.
function PB.Diag()
    local list, worn = PB.Read(), PB.Worn()
    local out = { string.format("professions: on the bar %s (%s); behind when pointed at: %d", tostring(ns.infoBar.Shown() and ns.infoBar.IsChosen(PB.ID)),
        tostring(ns.infoBar.ShownText(PB.ID) or "no text"):gsub("|", "!"), PB.behind or 0) }
    for _, p in ipairs(list) do
        local ok, gives = pcall(PB.Gives, p.name, worn)
        local bits = {}
        for _, g in ipairs(ok and gives or {}) do bits[#bits + 1] = giveWords(g, true) end
        out[#out + 1] = string.format("  %s: %s of %s, the game's modifier %s, read by Flow %s; line %s, %s", p.name, tostring(p.rank), tostring(p.max),
            tostring(p.mod or "none"), ok and (#bits > 0 and table.concat(bits, ", ") or "nothing") or ("failed: " .. tostring(gives)), tostring(p.line), tostring(PB.State(p)))
    end
    out[#out + 1] = ns.profNear.Line()
    local l = PB.last
    out[#out + 1] = l and string.format("  last opened from the bar: %s (line %s): %s, a window came: %s", l.prof, tostring(l.line), tostring(l.did), l.came and "yes" or "no")
        or "  none opened from the bar this session"
    return out
end

ns:Register("infoBarItem", PB.ID, { name = "Professions", icon = ns.professions and ns.professions.ICON or "Interface\\Icons\\Trade_Engineering", order = 55,
    alias = { "profession", "profs", "skills" },
    events = { "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "PLAYER_EQUIPMENT_CHANGED", "WEAPON_ENCHANT_CHANGED" },
    unitEvents = { "UNIT_AURA", "UNIT_INVENTORY_CHANGED" },
    read = PB.Read, parts = PB.Parts,
    value = function() return nil end,   -- (its tiles say it)
    title = function(_, c) return c.part end,
    detail = function(v, c) local p = PB.Find(v, c.part); return p and PB.Detail(p) end,
    hover = PB.Hover,
    extra = function(v, c)
        local p = PB.Find(v, c.part)
        return p and PB.Lines(p, { gives = c.profGives, next = c.profNext, near = c.profNear, ctrl = c.ctrl }) or {}
    end,
    click = function(_, part) if part then PB.Click(part) else return "menu" end end,
    clickTip = "Click: open this profession, or close it. Right-click: this item's options",
    menu = PB.MENU, lines = PB.Diag })
