-- Flow's settings: a page in the game's Options > AddOns > Flow (the
-- Settings API; older clients: Interface Options). /flow settings opens it.
--
-- Flow's own options are filed two ways, and the row at the top of the page
-- picks which ("Settings filed", S.Filing; 0.35.850):
--
-- BY WHEN YOU USE THEM (the usual, 0.35.170; they were one long list under
-- "Flow" before), S.GROUPS:
--
--   Easy keys      Click "Set key", press the key (modifiers and mouse
--                  buttons 3-5 work). If the key already does something,
--                  Flow says what and you choose: use it anyway (your own
--                  binding is untouched and comes back if you clear Flow's
--                  key) or pick another. Movement keys get an extra warning.
--                  Then what the key does with Shift and Alt, and at
--                  fishing and gathering steps.
--   In a group     Ctrl + key on a friend, group buffs, sharing quests, invites.
--   Finding your way
--                  The arrow, the order of the route, the path on the map.
--   Quests         Turning in and accepting at the NPC.
--   Loot and selling
--   New spells and professions
--   On your screen Flow's windows, the quest trackers, Flow's buttons on the
--                  game's windows, tooltips, the intro.
--   Just for fun   Bonus mode.
--
-- BY SUBJECT (pull request 48, YourBIMpossible: Z-Flow's topics, its
-- Settings/Topics.lua), S.TOPICS: General and Appearance (Windows and
-- buttons, Chat), Travel and Questing (The arrow, The way there, Flights
-- and crossings, The map and minimap), Combat and Class (Next spell,
-- Nameplates, Spells and trainers), Buffs and Recovery, Gear and Loot
-- (Loot), Bags, Vendors and Bank, Professions and Crafting, Auctions and
-- Prices, Party and Dungeons, Advanced and Diagnostics. The buttons and
-- their keys stand first either way.
--
-- and, kept apart because they're the game's settings, not Flow's:
--
--   Suggested WoW settings
--                  The game settings Flow recommends (Setup.lua rows: auto
--                  loot, nameplates, target of target, ...), each with what
--                  Flow suggests and why; "Use Flow's suggestions" sets all.
--
-- A new option goes in the group where a player would look for it while
-- doing that thing, and names the subject it belongs to as well. From
-- another file: S:AddCheck{ group = "route", topic = "travel.map", ... }
-- (a topic's key, or the topic and one of its sections joined by a dot).
-- Name only the group and the subject is its group's usual one
-- (S.GROUP_TOPIC); name only a subject (group = "travel.map", the way
-- pull request 48 wrote them) and the group is that subject's usual one
-- (S.TOPIC_GROUP). A tick with neither stands under "More" by use and
-- "Not filed yet" by subject, and the settings self-test fails on it.
--
-- A search box at the top of the page finds a setting by its words: its
-- label first, then other words for it (S.SYNONYMS, or synonyms = {...} on
-- its AddCheck def) and its group's name, then its note and its help.
-- Matching rows turn gold and the rest dim, and Enter goes to the next
-- match: the page is built once at fixed positions, with hand-made rows
-- (the keys, the buttons) between the rows the helpers make, so a search
-- lights and jumps rather than moving anything.
--
-- Nothing here calls Blizzard's panel functions (ShowUIPanel/HideUIPanel on
-- their frames): doing that from add-on code taints the game menu.

local _, ns = ...
local S = {}
ns.settings = S

local frame

-- The groups, by when you use them, in the order they're shown. "more" only
-- shows when a file added a tick naming neither a group nor a subject.
S.GROUPS = {
    { key = "key",    title = "Easy keys",                  note = "your buttons' keys, and what they cast" },
    { key = "group",  title = "In a group",                 note = "playing with other people" },
    { key = "route",  title = "Finding your way",           note = "the arrow, the route and the map" },
    { key = "quests", title = "Quests",                     note = "at the NPC" },
    { key = "loot",   title = "Loot and selling",           note = "at a corpse, at a vendor" },
    { key = "learn",  title = "New spells and professions", note = "when you learn something" },
    { key = "screen", title = "On your screen",             note = "Flow's windows, the trackers, Flow's buttons" },
    { key = "fun",    title = "Just for fun" },
    { key = "more",   title = "More" },
}
local groupKnownSet = {}
for _, g in ipairs(S.GROUPS) do groupKnownSet[g.key] = true end

-- The topics, by subject, in the order they're shown (Z-Flow's list: its
-- Settings/Topics.lua). A row names its place in `topic`: a topic's key
-- ("travel"), or the topic and one of its sections joined by a dot
-- ("travel.map"). There is no catch-all topic: a row naming no place on
-- this list stands under "Not filed yet" (S.ExtrasUnfiled), and the
-- settings self-test fails on it.
S.TOPICS = {
    { key = "general",    title = "General and Appearance",   note = "windows, buttons and chat", sections = {
        { key = "windows", title = "Windows and buttons" },
        { key = "chat",    title = "Chat" },
    } },
    { key = "travel",     title = "Travel and Questing",      note = "the arrow, the route and the map", sections = {
        { key = "arrow",   title = "The arrow" },
        { key = "route",   title = "The way there" },
        { key = "flights", title = "Flights and crossings" },
        { key = "map",     title = "The map and minimap" },
    } },
    { key = "combat",     title = "Combat and Class",         note = "the next spell, nameplates, your class", sections = {
        { key = "rotation", title = "Next spell" },
        { key = "plates",   title = "Nameplates" },
        { key = "spells",   title = "Spells and trainers" },
    } },
    { key = "buffs",      title = "Buffs and Recovery",       note = "your buffs, and eating and drinking back up" },
    { key = "gear",       title = "Gear and Loot",            note = "your gear, and what drops", sections = {
        { key = "loot",    title = "Loot" },
    } },
    { key = "bags",       title = "Bags, Vendors and Bank",   note = "selling, your bags and the bank" },
    { key = "professions", title = "Professions and Crafting", note = "learning and making things" },
    { key = "auctions",   title = "Auctions and Prices",      note = "the auction house, and what things fetch" },
    { key = "party",      title = "Party and Dungeons",       note = "playing with other people" },
    { key = "advanced",   title = "Advanced and Diagnostics", note = "sound, speed, and sorting Flow out" },
}
-- The places on the page, in the order they're drawn: each topic, then
-- its sections. (General and Appearance is the one exception in the
-- drawing, not the filing: its Windows and buttons section is drawn at
-- the top, over the buttons' keys, and the topic's own rows follow it --
-- see build().)
S.PLACES = {}
local placeKnownSet = {}
for _, t in ipairs(S.TOPICS) do
    S.PLACES[#S.PLACES + 1] = { key = t.key, title = t.title, note = t.note }
    placeKnownSet[t.key] = true
    for _, s in ipairs(t.sections or {}) do
        local key = t.key .. "." .. s.key
        S.PLACES[#S.PLACES + 1] = { key = key, title = s.title, section = true }
        placeKnownSet[key] = true
    end
end
local function placeKnown(key)
    return placeKnownSet[key] == true
end

-- The sub-pages under Flow in Options > AddOns (0.35.1046), one per topic
-- of the by-subject list, plus the suggested WoW settings: the left tree
-- of the game's Options lists them the way other add-ons' sub-menus are
-- (Auctionator, Prat). Each is built the first time it's shown, from the
-- same rows as the main page (build's `only`): `keys` the places it
-- draws, `keyBlock` the buttons and their keys at its top, `suggest` the
-- suggested WoW settings table. General and Appearance holds the keys,
-- under Windows and buttons.
-- (0.35.1048) Since 0.35.1019 a tick that belongs to one window stands under "On their windows" at the
-- end of the main page, not in its topic: that list is a sub-page of its own (`windows`), drawn on no
-- other. A topic whose ticks have all gone to their windows (Auctions and Prices: Flow Auctions) has
-- nothing left: it isn't listed (S.SubpagesInUse).
S.SUBPAGES = {}
for _, t in ipairs(S.TOPICS) do
    local keys = { [t.key] = true }
    for _, s in ipairs(t.sections or {}) do keys[t.key .. "." .. s.key] = true end
    local withKeys = t.key == "general"
    if withKeys then keys["general.windows"] = nil end   -- (drawn under the keys, build's `first`)
    S.SUBPAGES[#S.SUBPAGES + 1] = { id = t.key, title = t.title, keys = keys, keyBlock = withKeys, topic = t.key }
end
S.SUBPAGES[#S.SUBPAGES + 1] = { id = "windows", title = "On their windows", keys = {}, windows = true }
S.SUBPAGES[#S.SUBPAGES + 1] = { id = "suggest", title = "Suggested WoW settings", keys = {}, suggest = true }
-- The topics the page's own rows (build's addRow, not S:AddCheck) are filed under. The self-test
-- "settings: sub-pages ..." fails when a built row names a topic missing here (the page's f.rowTopics).
S.ROW_TOPICS = { general = true, travel = true, combat = true, buffs = true, gear = true, bags = true,
    professions = true, party = true }
-- Pure: does a sub-page have anything to show? extras: the ticks (S.extraChecks).
function S.SubpageHas(def, extras)
    if def.suggest or def.keyBlock then return true end
    if def.windows then return true end   -- (the page's own arrow, map and seller rows live there: 0.35.1041)
    if S.ROW_TOPICS[def.topic or ""] then return true end
    for _, x in ipairs(extras or {}) do
        local p = S.PlaceOf(x, "subject")
        if p and def.keys[p] and not S.Home(x) then return true end
    end
    return false
end
-- The sub-pages to list, in order.
function S.SubpagesInUse()
    local out = {}
    for _, def in ipairs(S.SUBPAGES) do
        if S.SubpageHas(def, S.extraChecks) then out[#out + 1] = def end
    end
    return out
end

-- A tick that names only one of the two: where it goes in the other. A
-- group's usual subject, and a subject's usual group (a section first,
-- then its topic).
S.GROUP_TOPIC = { key = "combat", group = "party", route = "travel.route", quests = "travel",
    loot = "bags", learn = "combat.spells", screen = "general", fun = "general" }
S.TOPIC_GROUP = { general = "screen", travel = "route", ["travel.flights"] = "route", ["travel.arrow"] = "route",
    ["travel.route"] = "route", ["travel.map"] = "route", combat = "key", ["combat.spells"] = "learn",
    ["combat.plates"] = "screen",
    buffs = "key", gear = "loot", bags = "loot", professions = "learn", auctions = "loot",
    party = "group", advanced = "screen" }

-- How the page is filed: "use" (by when you use them, the usual) or
-- "subject". Saved for the account: it's how you like to read the page.
S.FILINGS = { "use", "subject" }
function S.Filing()
    local s = ns.db and ns.db.settings
    return (s and s.filing == "subject") and "subject" or "use"
end

-- Pure: where a tick (or a menu section: anything with group and topic)
-- stands when the page is filed by `filing`: a group's key by use, a place
-- of S.PLACES by subject; by use, "more" when it names neither; by
-- subject, nil (unfiled) when it names no place.
function S.PlaceOf(def, filing)
    if type(def) ~= "table" then
        if filing == "subject" then return nil end
        return "more"
    end
    local g, tp = def.group, def.topic
    if filing == "subject" then
        if placeKnown(tp) then return tp end
        if placeKnown(g) then return g end                 -- (a subject named as the group, pull request 48's way)
        local fromGroup = groupKnownSet[g] and S.GROUP_TOPIC[g]
        return placeKnown(fromGroup) and fromGroup or nil
    end
    if groupKnownSet[g] then return g end
    local subject = (placeKnown(g) and g) or (placeKnown(tp) and tp) or nil
    if not subject then return "more" end
    return S.TOPIC_GROUP[subject] or S.TOPIC_GROUP[subject:match("^[^.]+")] or "more"
end

-- Other words a setting is found by, named on its AddCheck def
-- (synonyms = { "junk", ... }): the search reads them by the def's label.
local defSynonyms = {}

-- S:AddCheck{ group, topic, label, note, tip, get, set, synonyms }: one more
-- tick box, at the end of its group (a key from S.GROUPS) when the page is
-- filed by use, and of its topic (a place of S.PLACES) when it's filed by
-- subject (S.PlaceOf). Add it before the page first opens (at file load).
S.extraChecks = {}
function S:AddCheck(def)
    self.extraChecks[#self.extraChecks + 1] = def
    if type(def) == "table" and type(def.label) == "string" and type(def.synonyms) == "table" then
        defSynonyms[def.label] = def.synonyms
    end
end
-- Menu sections shown here (0.35.277). Pure: what kind of row an entry of
-- a menu becomes: "check" (it has a tick), "action" (it does something),
-- nil (a title, a line, nothing to click).
function S.MenuRowKind(it)
    if type(it) ~= "table" or it.title or it.sep or it.rule or not it.func then return nil end
    if it.checked ~= nil or it.radio then return "check" end
    return "action"
end
-- Pure: an entry's words without the menu's indent.
function S.MenuRowText(it) return (tostring(it.text or ""):gsub("^%s+", "")) end
-- Pure: the entry of a freshly built list with the same words.
function S.FindMenuItem(items, text)
    for _, it in ipairs(items or {}) do
        if S.MenuRowText(it) == text then return it end
    end
    return nil
end
-- (26.52.1) Pure: a menu's entries as Flow Settings draws them: { { item }, ... }, where a run of entries with the
-- same `choice` (Flow Buffs' "How many buffs": 4, 8, ...) is one { item = the first, choice, options = their words, faces =
-- { [n] = a picture to stand on that button, its words in the tooltip (26.53.59: an entry's `face`) } }.
-- Titles, lines and menuOnly entries are left out.
function S.ChoiceRuns(items)
    local out = {}
    for _, it in ipairs(items or {}) do
        if type(it) == "table" and not it.menuOnly and not it.title and not it.sep then
            local last = out[#out]
            if it.choice and last and last.choice == it.choice then
                last.options[#last.options + 1] = S.MenuRowText(it)
                last.faces[#last.options] = it.face
            elseif it.choice then
                out[#out + 1] = { item = it, choice = it.choice, options = { S.MenuRowText(it) }, faces = { it.face } }
            else
                out[#out + 1] = { item = it }
            end
        end
    end
    return out
end
-- Pure: the words of the entry in use of a choice (nil: none is).
function S.ChoiceNow(items, choice)
    for _, it in ipairs(items or {}) do
        if type(it) == "table" and it.choice == choice and it.checked then return S.MenuRowText(it) end
    end
    return nil
end
-- Pure: a choice's entry by its words.
function S.ChoiceItem(items, choice, text)
    for _, it in ipairs(items or {}) do
        if type(it) == "table" and it.choice == choice and S.MenuRowText(it) == text then return it end
    end
    return nil
end

-- (0.35.609) "A lot of the windows should have their own kind of menu ... the flow arrow should have a
-- section of just the options that correlate to the arrow ... the flow tracker, pretty much any window."
-- A tick added with `window = "arrow"` (or "tracker", "buttons", "improvements"; a list for several)
-- is also in that window's right-click menu, in a section of its own: S:WindowItems.
-- (0.35.1019) "Ideally each window has its own settings, reachable from that window ... Flow Settings should
-- keep only far-reaching things that don't belong on any one window." A tick's home is its window
-- (`window`, else S.HOME_OF by its words, Modules/SettingsHomes.lua); a tick with a home leaves its group in
-- Flow Settings and stands at the end under "On their windows", by window, still found by the search. A tick
-- that stays in its group says why (`general = "why"`, else S.GENERAL_OF). The settings self-test fails on a
-- tick with neither.
S.HOMES = {}         -- [key] = { title, order }: the windows (SettingsHomes.lua)
S.HOME_OF = {}       -- { { prefix, home } }: a tick's home by the start of its words
S.GENERAL_OF = {}    -- { { prefix, why } }: why a tick stays in Flow Settings
-- (26.52.47) Each answer is kept for as long as the list has as many entries: the windows' order asks for every
-- tick once a window, against some hundred beginnings each, and it was a sixth of all the self-tests' own work.
local prefixKept = setmetatable({}, { __mode = "k" })   -- [list] = { n = its entries, by = { [label] = the answer or false } }
local function byPrefix(list, label)
    if type(label) ~= "string" then return nil end
    local kept = prefixKept[list]
    if not kept or kept.n ~= #list then kept = { n = #list, by = {} }; prefixKept[list] = kept end
    local found = kept.by[label]
    if found == nil then
        found = false
        for _, e in ipairs(list) do
            if label:sub(1, #e[1]) == e[1] then found = e[2] break end
        end
        kept.by[label] = found
    end
    return found or nil
end
S._ByPrefix = byPrefix   -- (tests)
-- A tick's window, or nil (it stays general).
function S.Home(def)
    if type(def) ~= "table" then return nil end
    if def.general then return nil end
    local w = def.window
    if type(w) == "table" then w = w[1] end
    if type(w) == "string" then return w end
    return byPrefix(S.HOME_OF, def.label)
end
-- Why a tick stays in Flow Settings, or nil.
function S.General(def)
    if type(def) ~= "table" then return nil end
    if def.general then return def.general end
    if S.Home(def) then return nil end
    return byPrefix(S.GENERAL_OF, def.label)
end
function S.InWindow(def, window)
    local w = type(def) == "table" and def.window
    if w == window then return true end
    if type(w) == "table" then for _, x in ipairs(w) do if x == window then return true end end end
    return window ~= nil and S.Home(def) == window
end
-- The ticks that live on a window, in the order they were added.
function S.HomeChecks(window)
    local out = {}
    for _, def in ipairs(S.extraChecks) do if S.Home(def) == window then out[#out + 1] = def end end
    return out
end
-- (26.52.57) A window that shows its ticks itself, by group (Flow Buttons): each says its group where it's added,
-- part = "fight" beside window = "buttons", so a new one stands in its place by itself. short: its words where
-- there's less room; own = "...": the window has a control of its own for it, which does the same (said in words).
-- A self-test fails on a tick of Flow Buttons with no group. -> the ticks of one group, in the order they were added
function S.PartChecks(window, part)
    local out = {}
    for _, def in ipairs(S.extraChecks) do
        if def.part == part and not def.own and def.get and def.set and S.InWindow(def, window) then out[#out + 1] = def end
    end
    return out
end
-- The windows that have ticks, by their order.
-- builtIn: { [key] = rows } of Flow Settings' own rows with a home (0.35.1041), which count too.
function S.HomesInUse(builtIn)
    local out = {}
    for key, h in pairs(S.HOMES) do if #S.HomeChecks(key) > 0 or #((builtIn or {})[key] or {}) > 0 then out[#out + 1] = { key = key, title = h.title, order = h.order or 50 } end end
    table.sort(out, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.title < b.title end)
    return out
end
-- A view's title ("Flow Banker") -> its home's key, when it has ticks.
function S.HomeOfTitle(title)
    for key, h in pairs(S.HOMES) do
        if h.title == title and #S.HomeChecks(key) > 0 then return key end
    end
    return nil
end
-- The row at the end of a window's menu: Flow Settings at that window's part.
function S.OpenRow(window)
    local h = S.HOMES[window]
    return { text = "All " .. (h and h.title or "its") .. " settings in Flow Settings", openFor = window,
        tip = "Options > AddOns > Flow > On their windows, at this window's settings (they're also in this menu).",
        func = function() S:OpenFor(window) end }
end
-- Pure (but for the ticks' own get and set): a window's settings as menu rows, under `title`.
--   defs: the ticks (S.extraChecks); extra: rows to put first (the window's own, like the arrow's look).
function S.WindowRows(defs, window, title, extra)
    local items = { { title = true, text = title } }
    -- (0.35.1024) A setting the window's own rows already carry isn't listed again among its ticks
    -- (the arrow's text above or below: in its look rows and, since 0.35.1019, homed on the arrow).
    local have = {}
    for _, it in ipairs(extra or {}) do
        items[#items + 1] = it
        if it.text then have[it.text] = true end
    end
    for _, def in ipairs(defs or {}) do
        if S.InWindow(def, window) and def.get and def.set and not have[def.label] then
            items[#items + 1] = { text = def.label, tip = def.tip, stay = true, setting = window,
                checked = def.get() and true or false,
                refresh = function(it) it.checked = def.get() and true or false end,
                func = function() def.set(not def.get()) end }
        end
    end
    if S.HOMES[window] then items[#items + 1] = S.OpenRow(window) end
    return items
end
function S:WindowItems(window, title, extra) return S.WindowRows(self.extraChecks, window, title, extra) end

-- The added ticks filed at one place, in the order they were added. key: a
-- group's (filed by use) or a place's (by subject); filing: S.Filing()'s
-- when not given. (A tick with a home is drawn under its window instead, 0.35.1019.)
function S.ExtrasFor(key, filing)
    filing = filing or S.Filing()
    local out = {}
    for _, x in ipairs(S.extraChecks) do
        if S.PlaceOf(x, filing) == key and not S.Home(x) then out[#out + 1] = x end
    end
    return out
end

-------------------------------------------------------------------------------
-- The search over the page's rows. Pure: no frames, no saved variables.
-- Ported from Z-Flow's settings search (its Settings/Topics.lua): a row is
-- found by its label, by other words for it and its group's words, and by
-- its note and help, in that order of weight.
-------------------------------------------------------------------------------

-- Letters U+00C0 to U+00FF as plain ones, by the second byte of their two
-- (\195 then \128 to \191). A space where there is no letter to give.
local SEARCH_LATIN = "aaaaaaaceeeeiiiidnooooo ouuuuyts" .. "aaaaaaaceeeeiiiidnooooo ouuuuyty"

-- Pure: text folded for matching: lower case, accents and marks off,
-- anything that isn't a letter or a number becomes one space.
function S.SearchFold(text)
    if type(text) ~= "string" then return "" end
    local s = text:gsub("\195([\128-\191])", function(b)
        local at = b:byte() - 127
        return SEARCH_LATIN:sub(at, at)
    end)
    s = s:gsub("\197[\146\147]", "oe")
    s = s:gsub("\197[\160\161]", "s")
    s = s:gsub("\197[\189\190]", "z")
    s = s:gsub("\197\184", "y")
    -- Marks written after their letter (U+0300 to U+036F) are dropped.
    s = s:gsub("\204[\128-\191]", "")
    s = s:gsub("\205[\128-\175]", "")
    s = s:lower():gsub("[^%w]+", " ")
    s = s:gsub("^ +", "")
    s = s:gsub(" +$", "")
    return s
end

-- Pure: the folded words of a typed search.
function S.SearchWords(text)
    local out = {}
    for word in S.SearchFold(text):gmatch("%S+") do out[#out + 1] = word end
    return out
end

-- A row's words with the game's colour and picture codes taken out, so
-- they never reach the match.
local function searchPlain(text)
    local s = tostring(text or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|T[^|]*|t", "")
    s = s:gsub("|r", "")
    return s
end

-- Other words a setting is found by, for the rows that name none of their
-- own: keyed by the row's exact label. A starter pass, in Z-Flow's style:
-- the word a player would type for the thing, which the label and the
-- help between them don't already say. Add a row here (or synonyms = {...}
-- on an AddCheck def) when a setting proves hard to find.
S.SYNONYMS = {
    -- Buffs and Recovery; Combat and Class
    ["Heal yourself: hold"] = { "self cast", "selfcast", "modifier" },
    ["Shift + easy key heals you"] = { "self heal", "emergency" },
    ["Alt + easy key: healthstone or potion"] = { "emergency", "panic" },
    ["Flow key does fishing and gathering steps"] = { "lure", "pole", "herbalism", "mining" },
    ["Your role"] = { "tank", "healer", "dps", "spec" },
    ["Cooldowns"] = { "timers", "waits", "faces" },
    -- Party and Dungeons
    ["Ctrl + easy key: on a friend you target"] = { "ally" },
    ["Target button buffs your group"] = { "raid" },
    ["Accept group invites from friends"] = { "auto invite", "party invite" },
    -- Travel and Questing
    ["Arrow"] = { "pointer", "needle" },
    ["Arrow colour by distance"] = { "color" },
    ["Arrow follows paths you've walked"] = { "roads", "tracks" },
    ["Finish a zone before leaving it"] = { "checklist", "complete zone", "stay" },
    ["Map zoomed out: zones"] = { "continent", "how many", "marks" },
    ["Map zoomed in: steps"] = { "stops", "how many", "route" },
    ["Show the route on the world map"] = { "trail", "line", "path", "dashes" },
    ["Path opacity"] = { "alpha", "faint", "strength" },
    ["Path moves along the route"] = { "dots", "drift", "animation", "animate" },
    ["Clean trail on the world map"] = { "dashes", "discs", "dots", "zflow" },
    ["Walked tracks join within"] = { "paths", "roads" },
    ["World map: quest areas"] = { "cloud", "hover", "circles", "area of a step", "region", "quest objectives", "mobs" },
    ["Step areas on the minimap"] = { "circles", "quest areas" },
    ["Minimap frame"] = { "border", "round", "square", "compass" },
    ["Profession nodes near you"] = { "herbalism", "mining", "tracking" },
    ["Colour-blind route colours"] = { "colorblind", "color" },
    ["Show the paths you've walked on the world map"] = { "tracks", "roads", "history" },
    ["Draw the walked paths made clean (roads)"] = { "tracks", "streets" },
    ["Flight masters on the world map"] = { "taxi", "fly" },
    ["Ring your next step's flight master on the flight map"] = { "taxi", "fly" },
    ["Zone info when hovering the world map"] = { "level range", "fishing", "levels" },
    ["World map: one mark a zone when zoomed out"] = { "discs", "zones" },
    ["Clean map"] = { "questie", "declutter", "icons" },
    -- Travel and Questing: turning in and accepting
    ["Turn in finished quests for you"] = { "hand in", "auto turn in", "turnin" },
    ["Accept Flow's route quests for you"] = { "auto accept", "pick up" },
    ["Accept every quest for you"] = { "auto accept", "pick up", "all quests" },
    ["Settings filed"] = { "group", "topic", "subject", "order", "layout" },
    -- Bags, Vendors and Bank; Gear and Loot
    ["Leave junk behind when looting"] = { "trash", "auto loot", "greys" },
    ["Flow Seller: auto-sell at vendors"] = { "junk", "sell all", "trash" },
    ["Flow Seller: auto-sell grey junk"] = { "junk", "trash", "greys" },
    ["Flow Seller: auto-cleanup after selling"] = { "tidy", "clean up", "broom" },
    -- Combat and Class; Professions and Crafting
    ["New spells: offer to place or bind them"] = { "trainer", "learn", "rank" },
    ["Upgrade spell ranks on your bars"] = { "trainer", "rank up", "higher rank" },
    ["Profession reminders"] = { "trainer" },
    -- General and Appearance; Advanced and Diagnostics
    ["Tooltips where WoW shows them"] = { "step card", "hover" },
    ["Intro on the arrow when you log in"] = { "splash", "login", "welcome" },
    ["Keep what you typed in chat over a reload"] = { "history", "remember" },
    ["Your whispers back in chat after a reload"] = { "history", "remember", "tells" },
    ["Restart WoW's sound when your speakers change"] = { "audio", "headphones", "volume" },
    -- The self button and the Flow key's extras
    ["After a fight: eat and drink in one sit, or bandage when that covers it"] = { "food", "drink", "rest" },
    ["Sit by a campfire for the camp buffs"] = { "cooking", "fire", "rest" },
    ["Hide before eating when an enemy is near"] = { "stealth", "safe" },
    ["Fishing on the self button, your weapon on the target button"] = { "pole", "lure" },
    ["The Flow key casts your teleport or hearthstone"] = { "hearth", "home" },
    ["The Flow key resurrects a dead friend you target"] = { "res", "revive" },
    ["The Flow key skins a looted corpse"] = { "skinning", "leather" },
    ["The Flow key opens clams, crates and boxes in your bags"] = { "lockboxes" },
    ["Offer Find Herbs / Find Minerals on your Flow key"] = { "tracking", "nodes", "gathering" },
    ["Hold hard and elite quests while solo"] = { "difficult", "later", "wait", "among elites", "danger" },
    ["Gear sets keep up with your upgrades"] = { "equipment", "outfit", "best gear" },
    ["Make money at the auction house (experimental)"] = { "ah", "gold", "auctioneer" },
    ["Say when you're in a zone you haven't picked"] = { "warning", "wrong zone" },
}

-- The other words for one row's label: its own def's first (AddCheck rows
-- carry theirs with them), then the table's.
function S.SearchSynonymsFor(label)
    if type(label) ~= "string" then return nil end
    local own = defSynonyms[label]
    if own then return own end
    return S.SYNONYMS[label]
end

-- A place's words for the middle of the search: its topic's title and
-- note, and the place's own title when it is a section (so "arrow" finds
-- the rows filed under The arrow, and "map" the ones under The map and
-- minimap). "suggest" is the game's own settings, kept apart below
-- Flow's. Filed by use, a group's title and note.
local function searchPlaceWords(key)
    if key == "suggest" then return "Suggested WoW settings the game's own settings" end
    if type(key) ~= "string" then return "" end
    if groupKnownSet[key] then
        for _, g in ipairs(S.GROUPS) do
            if g.key == key then return (g.title or "") .. " " .. (g.note or "") end
        end
    end
    local topicKey = key:match("^[^.]+") or key
    local words = ""
    for _, t in ipairs(S.TOPICS) do
        if t.key == topicKey then
            words = (t.title or "") .. " " .. (t.note or "")
            break
        end
    end
    for _, p in ipairs(S.PLACES) do
        if p.key == key and p.section then
            words = words .. " " .. (p.title or "")
            break
        end
    end
    return words
end

-- Pure: how well a row matches a search, or nil when it doesn't. Every
-- word must be found somewhere: a word in the label counts 4, one in the
-- row's other words or its group's words counts 2, one in its note or its
-- help counts 1. row: { label, note, tip, groupWords, synonyms }.
function S.SearchMatch(row, words)
    if type(row) ~= "table" or type(words) ~= "table" or #words == 0 then return nil end
    local extra = {}
    if type(row.synonyms) == "table" then
        for i = 1, #row.synonyms do
            if type(row.synonyms[i]) == "string" then extra[#extra + 1] = row.synonyms[i] end
        end
    end
    if type(row.groupWords) == "string" then extra[#extra + 1] = row.groupWords end
    local label = S.SearchFold(searchPlain(row.label))
    local mid = S.SearchFold(table.concat(extra, " "))
    local rest = S.SearchFold(searchPlain(row.note) .. " " .. searchPlain(row.tip))
    local score = 0
    for i = 1, #words do
        local word = words[i]
        if label:find(word, 1, true) then
            score = score + 4
        elseif mid:find(word, 1, true) then
            score = score + 2
        elseif rest:find(word, 1, true) then
            score = score + 1
        else
            return nil
        end
    end
    return score
end

-- The added ticks that name no subject on the list, by their topic or their
-- group (S.PlaceOf). Filed by subject they are drawn last, under "Not filed
-- yet" (by use: under More), so a tick is never hidden -- and the settings
-- self-test fails while any exist.
function S.ExtrasUnfiled()
    local out = {}
    for _, x in ipairs(S.extraChecks) do
        if not S.PlaceOf(x, "subject") and not S.Home(x) then out[#out + 1] = x end
    end
    return out
end

-- (Tests) is this a place a tick may name? A topic's key, or a topic and
-- one of its sections joined by a dot.
function S.PlaceKnown(key) return placeKnown(key) end

local MODIFIER_KEYS = {
    LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
    LALT = true, RALT = true, LMETA = true, RMETA = true,
}
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function withModifiers(key)
    local s = ""
    if IsAltKeyDown() then s = s .. "ALT-" end
    if IsControlKeyDown() then s = s .. "CTRL-" end
    if IsShiftKeyDown() then s = s .. "SHIFT-" end
    return s .. key
end

local function label(key)
    if not key then return "not set" end
    return (GetBindingText and GetBindingText(key, "KEY_", true)) or key
end
-- (0.35.554: for the Flow Buttons window's own key capture, ButtonsView.lua.)
S.WithModifiers, S.KeyLabel, S.MOUSE, S.MODIFIER_KEYS = withModifiers, label, MOUSE, MODIFIER_KEYS

local function button(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 110, 24)
    b:SetText(text)
    return b
end

-- (26.52.78) Flow's own window for this page (Modules/SettingsWindow.lua), used in a fight, when the game won't
-- let an add-on open its Options: { body = the frame its pages hang on, pages = by filing, on = shown now }.
-- Its pages are built apart from the ones in the game's Options (never moved from there: that frame is the
-- game's), from the same rows and the same get and set, so both always say the same.
local own

-- Every tick box and value on one page shows the current state.
local function fill(frame)
    if not frame then return end
    if frame.keyValue then   -- (only the page that has the keys)
        frame.keyValue:SetText(label(ns.db.cast.key))
        frame.clear:SetEnabled(ns.db.cast.key ~= nil)
        frame.key2Value:SetText(label(ns.db.cast.key2))
        frame.clear2:SetEnabled(ns.db.cast.key2 ~= nil)
        local buffKey = ns.buffButton and ns.buffButton.Key and ns.buffButton.Key() or nil
        frame.key3Value:SetText(label(buffKey) .. ((buffKey and ns.buffButton and not ns.buffButton.On()) and "  |cff888888(self button off)|r" or ""))
        frame.clear3:SetEnabled(buffKey ~= nil)
        local buffKey2 = ns.buffButton and ns.buffButton.Key and ns.buffButton.Key(2) or nil
        frame.key4Value:SetText(label(buffKey2))
        frame.clear4:SetEnabled(buffKey2 ~= nil)
    end
    -- (0.35.563) Buttons 3 and 4, and how many there are.
    local J = ns.buttons
    local count = J and J.Count() or 2
    for slot, row in pairs(frame.slotRows or {}) do
        local b, n = S.SlotButton(slot)
        local k = J and J.KeyOf(b, n) or nil
        local have = b <= count
        row.value:SetText(have and label(k) or "|cff777777(add a button first)|r")
        row.name:SetAlpha(have and 1 or 0.45)
        row.set:SetEnabled(have)
        row.clear:SetEnabled(have and k ~= nil)
    end
    if frame.buttonCount then
        frame.buttonCount:SetText(string.format("Buttons: %d of %d", count, J and J.MAX or 4))
        frame.addButton:SetEnabled(J ~= nil and count < J.MAX)
        frame.removeButton:SetEnabled(J ~= nil and count > 1)
    end
    for _, c in ipairs(frame.checks or {}) do
        local ok, on = pcall(c.get)
        c:SetChecked(ok and on and true or false)
        if c.now then local ok2, t = pcall(c.nowText); c.now:SetText(ok2 and t or "") end
        if c.mark then local ok3, m = pcall(c.markText); c.mark:SetText(ok3 and m or "") end
    end
    if frame.suggestRefresh then pcall(frame.suggestRefresh) end
    -- Button rows: the choice in use is lit.
    for _, row in ipairs(frame.choices or {}) do
        local ok, v = pcall(row.get)
        for _, b in ipairs(row.buttons) do
            if ok and v == b.value then b:LockHighlight() else b:UnlockHighlight() end
        end
    end
    -- Sliders: the handle and the value in words (filling: not a change of yours).
    for _, s in ipairs(frame.sliders or {}) do
        local ok, v = pcall(s.get)
        if ok and type(v) == "number" then
            s.filling = true
            s:SetValue(v)
            s.filling = false
            s.value:SetText(s.fmt(v))
        end
    end
end
-- The page in use, and the others in sight (the game's Options may be open beside Flow's own window).
local function refresh()
    fill(frame)
    for _, p in ipairs(own and S.PagesInSight() or {}) do if p ~= frame then fill(p) end end
end

local function stopCapture(msg)
    frame.capturing = false
    frame.capture:Hide()
    frame.status:SetText(msg or "")
end

-- A key was pressed while capturing: check it, then set it or ask.
-- Pure: how the notice box looks. kind: "conflict", "done", "info"; nil: no
-- box. -> r, g, b, its height beyond the text, flash?
function S.NoticeLook(kind)
    if kind == "conflict" then return 1, 0.55, 0.1, 54, true end   -- (room for the buttons under the text)
    if kind == "done" then return 0.3, 0.9, 0.3, 16, true end
    if kind == "info" then return 0.6, 0.6, 0.6, 16, false end
    return nil
end
-- Shows, recolours or hides the box around the key messages.
function S.Notice(f, kind)
    if not (f and f.noticeBg) then return end
    local r, g, b, extra, flash = S.NoticeLook(kind)
    local shown = r ~= nil
    f.noticeBg:SetShown(shown)
    f.noticeFlash:SetShown(shown)
    for _, e in ipairs(f.noticeEdges) do e:SetShown(shown) end
    f.noticeKindShown = kind
    if not shown then return end
    f.noticeBg:SetColorTexture(r * 0.18, g * 0.18, b * 0.18, 0.92)
    f.noticeFlash:SetColorTexture(r, g, b, 1)
    for _, e in ipairs(f.noticeEdges) do e:SetColorTexture(r, g, b, 0.9) end
    f.noticeBg:SetHeight((f.status:GetStringHeight() or 12) + extra)
    f.noticeAnim:Stop()
    f.noticeFlash:SetAlpha(0)
    if flash then f.noticeAnim:Play() end
end

-- Which of Flow's own keys already has this key: 1, 2 (the easy key's) or 3
-- or 4 (the self button's two); nil: none. Pure: keys = { key1, key2, buffKey, buffKey2 }.
function S.FlowSlotOf(key, keys)
    for slot = 1, math.max(4, #keys) do
        if key and keys[slot] == key then return slot end
    end
    return nil
end
-- (0.35.563: two keys for each of Flow's buttons, buttons 1 to 4: slot = (button - 1) * 2 + 1 or 2.)
S.SLOT_NAME = { "button 1's key", "button 1's second key", "button 2's key", "button 2's second key",
                "button 3's key", "button 3's second key", "button 4's key", "button 4's second key" }
S.SLOTS = 8
function S.SlotButton(slot) return math.floor((slot - 1) / 2) + 1, ((slot - 1) % 2) + 1 end
-- Every Flow key, by slot.
function S.FlowKeys()
    local out = {}
    for slot = 1, S.SLOTS do
        local b, n = S.SlotButton(slot)
        out[slot] = ns.buttons and ns.buttons.KeyOf(b, n) or nil
    end
    return out
end
local function setSlotKey(key, slot)
    local b, n = S.SlotButton(slot)
    if ns.buttons then ns.buttons.SetKey(b, n, key) end
end
local function doneText(key, slot)
    local b = S.SlotButton(slot)
    return "|cff66ff66" .. label(key) .. " now presses button " .. b .. ".|r"
end
-- The words for a key something else of the game's already uses. Pure.
function S.ConflictText(keyLabel, what, movement)
    return string.format("%s%s already does: |cffffd200%s|r. While Flow has the key it does only Flow's thing, never both.\n\"Use it anyway\" keeps your own binding for later; \"Use it and unbind\" takes it off that key for good.",
        movement and "|cffff9933A movement key: not recommended.|r " or "", keyLabel, what)
end
-- Takes the game's own binding off a key, for good (saved with your
-- bindings). -> what it did, in words, or nil (nothing was on it).
function S.Unbind(key)
    if InCombatLockdown() or not (key and SetBinding) then return nil end
    local what, action = ns.cast:Conflict(key)
    if not action then return nil end
    SetBinding(key)
    if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
    return what
end
local function choose(key)
    stopCapture()
    -- One of Flow's own keys already: it moves (one key can't press two buttons).
    local mine = S.FlowSlotOf(key, S.FlowKeys())
    local moved = ""
    if mine and mine ~= frame.slot then
        setSlotKey(nil, mine)
        moved = "  |cffffd200(It was " .. S.SLOT_NAME[mine] .. ": moved.)|r"
    end
    local what, action = ns.cast:Conflict(key)
    if what and action and (action:find("FlowBuffButton", 1, true) or action:find("FlowButton", 1, true)) then what = nil end
    if not what then
        setSlotKey(key, frame.slot)
        frame.noticeKind = "done"
        frame.status:SetText(doneText(key, frame.slot) .. moved)
        refresh()
        return
    end
    frame.pendingKey = key
    frame.pendingAction = action
    frame.noticeKind = "conflict"
    frame.status:SetText(S.ConflictText(label(key), what, ns.cast:IsMovement(action)))
    frame.confirm:Show()
    frame.unbind:Show()
    frame.another:Show()
end


local WIDTH = 580
-- The key rows (0.35.268): the label, then the key in its own column, then
-- the buttons, far enough right that a long label ("Self button's second
-- key:") and a long key ("CTRL-SHIFT-BUTTON4") never run under them; and a
-- little more room between the rows.
S.KEY_VALUE_X, S.KEY_BUTTON_X, S.KEY_ROW = 200, 360, 32

-- Suggested WoW settings, as a table (0.35.480): where each column starts.
S.SUGGEST_COLS = { label = 42, want = 400, now = 486, mark = 528 }
S.MATCH = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
-- Pure: a row's cells: what Flow suggests, how it's set now, do they match?
function S.SuggestCells(suggested, on)
    local want, now = suggested and true or false, on and true or false
    return want and "on" or "off", now and "on" or "off", want == now
end
-- Pure: the last column. A row that differs isn't wrong: it may be your choice.
function S.SuggestMark(same)
    return same and S.MATCH or "|cffffb000differs|r"
end
-- The line at the end of the main page (26.51.4): where a problem or an idea is filed and read.
function S.IssuesText()
    local place = ns.report and ns.report.PLACE or "github.com/Perpetuator-LLC/flow-wow/issues"
    return "Found a problem, or have an idea? File it at " .. place
        .. " (a form for a bug, one for an idea). /flow feedback makes the text to paste; /flow report adds Flow's own checks."
end
-- Pure: what "Use Flow's suggestions" would change: { { label, to = "on" | "off" } }.
S.WILL_MAX = 3
function S.SuggestWill(list)
    local n = #(list or {})
    if n == 0 then return "|cff66ff66Everything matches:|r nothing would change." end
    local names = {}
    for i = 1, math.min(n, S.WILL_MAX) do names[#names + 1] = string.format("%s (to %s)", tostring(list[i].label), tostring(list[i].to)) end
    if n > S.WILL_MAX then names[#names + 1] = string.format("and %d more", n - S.WILL_MAX) end
    return string.format("Would change %d setting%s: %s.", n, n == 1 and "" or "s", table.concat(names, "; "))
end

-- The search's rows: every row the helpers below make, in page order,
-- with the words it is found by (see S.SearchMatch), the label the search
-- lights, and where on the page it stands. build() says which place it
-- is in as it goes (buildingPlace); a row made under no place still
-- counts, with no place words.
local searchRows = {}
local buildingPlace
-- (0.35.854) And where the row stands filed the other way (buildingAlso), so a search finds it by
-- either grouping's names: "combat" on the page filed by use, "easy keys" on the one by subject.
local buildingAlso
local function noteSearchRow(text, note, tip, mark, y)
    if not mark then return end
    local words = searchPlaceWords(buildingPlace)
    if buildingAlso and buildingAlso ~= buildingPlace then words = words .. " " .. searchPlaceWords(buildingAlso) end
    searchRows[#searchRows + 1] = { label = text, note = note, tip = tip,
        groupWords = words, synonyms = S.SearchSynonymsFor(text),
        mark = mark, y = y }
end

-- A topic's heading; note: a few grey words beside it (what the topic covers).
local function heading(f, y, text, note)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h:SetPoint("TOPLEFT", 16, y)
    h:SetText(text)
    if note then
        local n = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        n:SetPoint("BOTTOMLEFT", h, "BOTTOMRIGHT", 8, 1)
        n:SetText(note)
    end
    f.headings = f.headings or {}
    f.headings[#f.headings + 1] = text
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    line:SetSize(WIDTH - 40, 1)
    line:SetColorTexture(1, 0.82, 0.25, 0.5)
    return y - 34
end

-- A section's heading inside its topic: smaller than a topic's, and not
-- one of the page's headings (S:Headings is the topics, top to bottom).
local function subheading(f, y, text)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", 16, y)
    h:SetText(text)
    return y - 26
end

-- A tick box: label, grey note, tooltip; get() -> on, set(on).
local function check(f, y, text, note, tip, get, set)
    local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c:SetPoint("TOPLEFT", 14, y)
    c.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.label:SetPoint("LEFT", c, "RIGHT", 4, 0)
    c.label:SetText(text .. (note and ("  |cff888888" .. note .. "|r") or ""))
    c.get = get
    c:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        local ok, err = pcall(set, on)
        if not ok then ns:Log("settings", text .. ": " .. tostring(err)) end
        -- (26.51.47) In a fight too. What a setting changes on Flow's buttons or keys the game takes only
        -- after it: the setting is set again then, so nothing it skipped in the fight is lost.
        if ns.afterCombat.Held("setting:" .. text, function() pcall(set, on) end) then
            (f.status or frame.status):SetText(ns.afterCombat.NOTE)
        end
        refresh()
    end)
    if tip then
        c:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(text)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    frame.checks[#frame.checks + 1] = c
    noteSearchRow(text, note, tip, c.label, y)
    return c, y - 28
end

-- A row of buttons, one per choice; the one in use is lit.
-- options = { { label, value, width, name (for a label that's a picture) }, ... }; get() -> value, set(value).
-- `tipTitle`: the tooltip's title when the row has no name of its own.
local function choices(f, y, text, tip, options, get, set, tipTitle)
    local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    l:SetPoint("TOPLEFT", 18, y - 5)
    l:SetText(text)
    local row = { get = get, buttons = {}, label = l }
    local prev
    for _, o in ipairs(options) do
        local b = button(f, o[1], o[3] or 40)
        b:SetHeight(22)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 250, y) end
        b.value = o[2]
        b:SetScript("OnClick", function(self)
            local ok, err = pcall(set, self.value)
            if not ok then ns:Log("settings", text .. ": " .. tostring(err)) end
            refresh()
        end)
        if tip then
            b:SetScript("OnEnter", function(self)
                ns.Tip(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine((tipTitle or text) .. (o[4] and ": " .. o[4] or ""))
                GameTooltip:AddLine(tip, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        row.buttons[#row.buttons + 1] = b
        prev = b
    end
    frame.choices[#frame.choices + 1] = row
    noteSearchRow(text, nil, tip, l, y)
    return row, y - 30
end

-- A slider: its name, a handle to drag, the value in words on the right.
-- get() -> number, set(number), fmt(number) -> text. Built from plain parts
-- (no game template: which slider templates a client has varies).
local function slider(f, y, text, tip, min, max, step, get, set, fmt)
    local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    l:SetPoint("TOPLEFT", 18, y - 5)
    l:SetText(text)
    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(200, 18)
    s:SetPoint("TOPLEFT", 250, y - 3)
    s:EnableMouse(true)
    s.track = s:CreateTexture(nil, "BACKGROUND")
    s.track:SetPoint("LEFT", 0, 0); s.track:SetPoint("RIGHT", 0, 0)
    s.track:SetHeight(4)
    s.track:SetColorTexture(1, 1, 1, 0.2)
    s:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = s:GetThumbTexture()
    if thumb then thumb:SetSize(8, 18); thumb:SetVertexColor(1, 0.82, 0.25, 1) end
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s.value = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    s.value:SetPoint("LEFT", s, "RIGHT", 10, 0)
    s.label, s.get, s.fmt, s.name = l, get, fmt or tostring, text
    s:SetScript("OnValueChanged", function(self, v)
        v = math.max(min, math.min(max, math.floor(v / step + 0.5) * step))
        self.value:SetText(self.fmt(v))
        if self.filling then return end
        local ok, err = pcall(set, v)
        if not ok then ns:Log("settings", text .. ": " .. tostring(err)) end
    end)
    if tip then
        s:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(text)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    frame.sliders[#frame.sliders + 1] = s
    noteSearchRow(text, nil, tip, l, y)
    return s, y - 30
end

-- One page of Flow Settings, filed by `filing` ("use" or "subject",
-- S.Filing). Each way is built once, the first time it's wanted, and kept:
-- switching shows the other (S.ShowPage). `frame` is the page in use.
local pages = {}
-- The sub-pages (S.SUBPAGES), by id: each its own scrolling page on its own
-- canvas; `only` (build's third argument) is the sub-page's entry.
local subPages = {}
local function build(parent, filing, only, into)   -- (into: the table a main page is kept in; `pages` unless given)
    filing = (only or filing == "subject") and "subject" or "use"
    local other = filing == "subject" and "use" or "subject"   -- (the search finds a row by both: buildingAlso)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)
    local f = CreateFrame("Frame", (not only and not into) and "FlowSettings" or nil, scroll)   -- (the global name is the main page's, in the game's Options)
    f:SetSize(WIDTH, 900)
    scroll:SetScrollChild(f)
    f.scroll = scroll
    f.filing = filing
    f.onParent = { scroll }   -- (what hangs on the canvas itself: shown and hidden with the page)
    if only then subPages[only.id] = f else (into or pages)[filing] = f end
    frame = f
    f.checks = {}
    f.choices = {}
    f.sliders = {}
    searchRows = {}
    f.searchRows = searchRows
    buildingPlace = nil

    local y = -12   -- (a sub-page starts at the top: its own heading follows)
    if not only then
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.title:SetPoint("TOPLEFT", 16, -12)
    f.title:SetText("Flow Settings  |cff888888v" .. (ns.Version and ns.Version() or "?") .. "|r")

    -- How the page is filed (0.35.850): by when you use them (the usual) or
    -- by subject (pull request 48). Both stay: which reads better is a
    -- matter of taste.
    f.filingRow, y = choices(f, -58, "Settings filed",
        "By when you use them (the usual): Easy keys, In a group, Finding your way, Quests, Loot and selling, New spells and professions, On your screen. "
            .. "By subject: General and Appearance, Travel and Questing, Combat and Class, Buffs and Recovery, Gear and Loot, Bags, Vendors and Bank, "
            .. "Professions and Crafting, Auctions and Prices, Party and Dungeons, Advanced and Diagnostics. The same settings either way; only the order changes.",
        { { "By when you use them", "use", 150 }, { "By subject", "subject", 90 } },
        function() return S.Filing() end,
        function(v) S.SetFiling(v) end)
    end   -- (not only)

    -- The places' rows are drawn by the loop further down, from the
    -- built-in rows (`rows`, each filed both ways) and the ticks other files
    -- added (S:AddCheck). Two helpers first, shared with the top of the
    -- page: a place's added ticks, and what moved here from the arrow's
    -- menu under a place. (y is the page's cursor, shared by every builder
    -- below.)
    local function drawExtras(key)
        for _, x in ipairs(S.ExtrasFor(key, filing)) do
            buildingAlso = S.PlaceOf(x, other)
            _, y = check(f, y, x.label, x.note, x.tip, x.get, x.set)
        end
        buildingAlso = nil
    end
    local function sectionsAt(key)
        local out = {}
        for _, sec in ipairs((ns.menu and ns.menu.SettingsSections and ns.menu.SettingsSections()) or {}) do
            if S.PlaceOf(sec, filing) == key and not sec.home then out[#out + 1] = sec end   -- (a homed one: its window's part)
        end
        return out
    end
    -- One section: a small heading (none in a window's part, which has its own), then its entries. (26.52.1) A run
    -- of radio entries with the same `choice` is one row of buttons, the one in use lit (S.ChoiceRuns); an entry
    -- with menuOnly (open Flow Settings, hide the window) is only in the menu.
    local function drawSection(sec)
        local okB, list = pcall(sec.build)
        local drawn = sec.home ~= nil
        for _, run in ipairs(S.ChoiceRuns(okB and list or {})) do
            local it = run.item
            local kind = run.choice and "choice" or S.MenuRowKind(it)
            if kind and not drawn then
                drawn = true
                local sub = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                sub:SetPoint("TOPLEFT", 16, y - 6)
                sub:SetText(sec.title)
                y = y - 24
            end
            local text = S.MenuRowText(it)
            local function current()
                local okN, now = pcall(sec.build)
                local cur = okN and S.FindMenuItem(now, text) or nil
                if cur and cur.refresh then pcall(cur.refresh, cur) end
                return cur
            end
            if kind == "choice" then
                local label = run.choice
                local options = {}
                for n, o in ipairs(run.options) do
                    local face = run.faces[n]
                    options[n] = { face or o, o, face and 30 or math.max(40, #o * 7 + 16), face and o or nil }
                end
                _, y = choices(f, y, label, it.tip, options,
                    function() local okN, now = pcall(sec.build); return okN and S.ChoiceNow(now, label) or nil end,
                    function(v)
                        local okN, now = pcall(sec.build)
                        local cur = okN and S.ChoiceItem(now, label, v) or nil
                        if cur and cur.func then cur.func() end
                    end)
            elseif kind == "check" then
                _, y = check(f, y, text, nil, it.tip,
                    function() local cur = current(); return (cur and cur.checked) and true or false end,
                    function() local cur = current(); if cur and cur.func then cur.func() end end)
            elseif kind == "action" then
                local b = button(f, text, 420)
                b:SetPoint("TOPLEFT", 18, y)
                b:SetScript("OnClick", function()
                    local cur = current()
                    if cur and cur.func then pcall(cur.func) end
                end)
                f.menuButtons = f.menuButtons or {}
                f.menuButtons[#f.menuButtons + 1] = b
                y = y - 28
            end
        end
    end
    local function drawSections(key)
        -- What moved here from a menu (the arrow's, the flight paths'): each section as drawSection draws it.
        for _, sec in ipairs(sectionsAt(key)) do
            buildingAlso = S.PlaceOf(sec, other)
            drawSection(sec)
        end
    end
    -- The built-in rows, each filed both ways: addRow(group, topic, draw) by
    -- use and by subject, in the order they're drawn within a place. A row
    -- added with after = true comes after the place's added ticks.
    local rows = {}
    local function addRow(group, topic, draw, after)
        -- (A row whose home is one window is drawn under "On their windows" instead: homeRow below.)
        rows[#rows + 1] = { group = group, topic = topic, draw = draw, after = after }
    end
    -- (0.35.1041) The row just added lives on one window (S.HOMES): drawn there, not in its group.
    local function homeRow(home)
        rows[#rows].home = home
    end
    local function rowsAt(key)
        local out = {}
        for _, r in ipairs(rows) do
            if S.PlaceOf(r, filing) == key and not r.home then out[#out + 1] = r end
        end
        return out
    end
    -- One place whole: its built-in rows, then its added ticks, then what
    -- moved here from the menu, then its rows that come after the ticks.
    local function drawPlace(key)
        buildingPlace = key
        local here = rowsAt(key)
        for _, r in ipairs(here) do if not r.after then buildingAlso = S.PlaceOf(r, other); r.draw() end end
        drawExtras(key)
        drawSections(key)
        for _, r in ipairs(here) do if r.after then buildingAlso = S.PlaceOf(r, other); r.draw() end end
        buildingAlso = nil
    end

    -- The buttons and their keys stand at the top of the page (they are
    -- the page's main job), under the first heading: Easy keys by use;
    -- General and Appearance, Windows and buttons by subject. The rest of
    -- that place follows them.
    f.groupTop = {}
    local hasKeys = not only or only.keyBlock
    local set, set2   -- (the keys' Set buttons, wired below: only a page with the keys has them)
    local first = filing == "subject" and "general.windows" or "key"
    if hasKeys then   -- (to the end of the keys block: the buttons and their keys)
    if filing == "subject" then
        f.groupTop["general"] = y
        y = heading(f, y, S.TOPICS[1].title, S.TOPICS[1].note)
        f.groupTop["general.windows"] = y
        y = subheading(f, y, "Windows and buttons")
    else
        f.groupTop["key"] = y
        y = heading(f, y, S.GROUPS[1].title, S.GROUPS[1].note)
    end
    local name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 16, y - 4)
    name:SetText("Button 1 key:")
    f.keyValue = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.keyValue:SetPoint("LEFT", f, "TOPLEFT", S.KEY_VALUE_X, 0)
    f.keyValue:SetPoint("TOP", name, "TOP", 0, 0)
    f.keyValue:SetWidth(S.KEY_BUTTON_X - S.KEY_VALUE_X - 8)
    f.keyValue:SetJustifyH("LEFT")
    f.keyValue:SetWordWrap(false)
    set = button(f, "Set key", 90)
    set:SetPoint("TOPLEFT", S.KEY_BUTTON_X, y)
    f.clear = button(f, "Clear", 80)
    f.clear:SetPoint("LEFT", set, "RIGHT", 8, 0)
    -- A second key for the same button (e.g. one under each hand).
    local name2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name2:SetPoint("TOPLEFT", 16, y - S.KEY_ROW - 4)
    name2:SetText("Button 1 second key:")
    f.key2Value = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.key2Value:SetPoint("LEFT", f, "TOPLEFT", S.KEY_VALUE_X, 0)
    f.key2Value:SetPoint("TOP", name2, "TOP", 0, 0)
    f.key2Value:SetWidth(S.KEY_BUTTON_X - S.KEY_VALUE_X - 8)
    f.key2Value:SetJustifyH("LEFT")
    f.key2Value:SetWordWrap(false)
    set2 = button(f, "Set key", 90)
    set2:SetPoint("TOPLEFT", S.KEY_BUTTON_X, y - S.KEY_ROW)
    f.clear2 = button(f, "Clear", 80)
    f.clear2:SetPoint("LEFT", set2, "RIGHT", 8, 0)
    -- The self button's own key (BuffButton.lua, CareKeys.lua): your second
    -- key, for buffs out of a fight and heals and potions in one.
    local name3 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name3:SetPoint("TOPLEFT", 16, y - 2 * S.KEY_ROW - 4)
    name3:SetText("Button 2 key:")
    f.key3Value = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.key3Value:SetPoint("LEFT", f, "TOPLEFT", S.KEY_VALUE_X, 0)
    f.key3Value:SetPoint("TOP", name3, "TOP", 0, 0)
    f.key3Value:SetWidth(S.KEY_BUTTON_X - S.KEY_VALUE_X - 8)
    f.key3Value:SetJustifyH("LEFT")
    f.key3Value:SetWordWrap(false)
    local set3 = button(f, "Set key", 90)
    set3:SetPoint("TOPLEFT", S.KEY_BUTTON_X, y - 2 * S.KEY_ROW)
    f.clear3 = button(f, "Clear", 80)
    f.clear3:SetPoint("LEFT", set3, "RIGHT", 8, 0)
    f.set3 = set3
    -- And a second key for it, as Flow's own key has (0.35.231).
    local name4 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name4:SetPoint("TOPLEFT", 16, y - 3 * S.KEY_ROW - 4)
    name4:SetText("Button 2 second key:")
    f.key4Value = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.key4Value:SetPoint("LEFT", f, "TOPLEFT", S.KEY_VALUE_X, 0)
    f.key4Value:SetPoint("TOP", name4, "TOP", 0, 0)
    f.key4Value:SetWidth(S.KEY_BUTTON_X - S.KEY_VALUE_X - 8)
    f.key4Value:SetJustifyH("LEFT")
    f.key4Value:SetWordWrap(false)
    local set4 = button(f, "Set key", 90)
    set4:SetPoint("TOPLEFT", S.KEY_BUTTON_X, y - 3 * S.KEY_ROW)
    f.clear4 = button(f, "Clear", 80)
    f.clear4:SetPoint("LEFT", set4, "RIGHT", 8, 0)
    f.set4 = set4
    f.keyNames = { name, name2, name3, name4 }
    -- (0.35.563) Buttons 3 and 4: the same two rows each ("I would have just figured that'd be button
    -- 1, 2, 3 or whatever, and you could just maybe say add a button"). A button you haven't
    -- added shows its rows greyed.
    f.slotRows = {}
    for slot = 5, S.SLOTS do
        local b, n = S.SlotButton(slot)
        local row = {}
        row.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 16, y - (slot - 1) * S.KEY_ROW - 4)
        row.name:SetText(string.format("Button %d %s:", b, n == 2 and "second key" or "key"))
        row.value = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.value:SetPoint("LEFT", f, "TOPLEFT", S.KEY_VALUE_X, 0)
        row.value:SetPoint("TOP", row.name, "TOP", 0, 0)
        row.value:SetWidth(S.KEY_BUTTON_X - S.KEY_VALUE_X - 8)
        row.value:SetJustifyH("LEFT")
        row.value:SetWordWrap(false)
        row.set = button(f, "Set key", 90)
        row.set:SetPoint("TOPLEFT", S.KEY_BUTTON_X, y - (slot - 1) * S.KEY_ROW)
        row.clear = button(f, "Clear", 80)
        row.clear:SetPoint("LEFT", row.set, "RIGHT", 8, 0)
        f.slotRows[slot] = row
        f.keyNames[slot] = row.name
    end
    -- (0.35.601: in the Set key / Clear columns: "Remove the last button" ran off the page.)
    f.addButton = button(f, "Add one", 90)
    f.addButton:SetPoint("TOPLEFT", S.KEY_BUTTON_X, y - S.SLOTS * S.KEY_ROW)
    f.removeButton = button(f, "Remove", 80)
    f.removeButton:SetPoint("LEFT", f.addButton, "RIGHT", 8, 0)
    for _, b in ipairs({ f.addButton, f.removeButton }) do
        b:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self == f.addButton and "Add a button" or "Remove the last button", 1, 0.82, 0)
            GameTooltip:AddLine(self == f.addButton and "One more Flow button, with keys of its own (up to 4)." or "The last Flow button goes, and its keys do what they did before.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    f.buttonCount = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.buttonCount:SetPoint("TOPLEFT", 16, y - S.SLOTS * S.KEY_ROW - 4)
    y = y - S.SLOTS * S.KEY_ROW
    local help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", 16, y - 32)
    help:SetWidth(WIDTH - 40)
    help:SetJustifyH("LEFT")
    help:SetText("Press either key (or click the suggestion icon) to cast what Flow suggests. "
        .. "In combat WoW doesn't let add-ons change what a key casts, so it keeps the spell it "
        .. "had when the fight started; a small \"key:\" icon shows it.")
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("TOPLEFT", 16, y - 66)
    f.status:SetWidth(WIDTH - 40)
    f.status:SetJustifyH("LEFT")
    -- Key news gets a box of its own, and flashes when it appears ("it looks
    -- like other menu text and is not obvious it just popped up", 0.35.208):
    -- orange for a key something else uses (the buttons are inside it),
    -- green for a key that was set, grey for the rest.
    f.noticeBg = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    f.noticeBg:SetPoint("TOPLEFT", f.status, "TOPLEFT", -8, 8)
    f.noticeBg:SetWidth(WIDTH - 24)
    f.noticeEdges = {}
    for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = f:CreateTexture(nil, "BORDER")
        if i <= 2 then
            e:SetPoint(side .. "LEFT", f.noticeBg, side .. "LEFT")
            e:SetPoint(side .. "RIGHT", f.noticeBg, side .. "RIGHT")
            e:SetHeight(1)
        else
            e:SetPoint("TOP" .. side, f.noticeBg, "TOP" .. side)
            e:SetPoint("BOTTOM" .. side, f.noticeBg, "BOTTOM" .. side)
            e:SetWidth(i == 3 and 3 or 1)   -- (a thicker bar down the left)
        end
        f.noticeEdges[i] = e
    end
    f.noticeFlash = f:CreateTexture(nil, "ARTWORK")
    f.noticeFlash:SetAllPoints(f.noticeBg)
    f.noticeFlash:SetAlpha(0)
    f.noticeAnim = f.noticeFlash:CreateAnimationGroup()
    for n = 1, 3 do
        local up = f.noticeAnim:CreateAnimation("Alpha")
        up:SetFromAlpha(0); up:SetToAlpha(0.55); up:SetDuration(0.12); up:SetOrder(n * 2 - 1)
        local down = f.noticeAnim:CreateAnimation("Alpha")
        down:SetFromAlpha(0.55); down:SetToAlpha(0); down:SetDuration(0.28); down:SetOrder(n * 2)
    end
    S.Notice(f, nil)
    -- (Every message on this line shows the box; an empty one hides it.)
    local rawSet = f.status.SetText
    f.status.SetText = function(self, text)
        rawSet(self, text)
        local kind = (text and text ~= "") and (f.noticeKind or "info") or nil
        f.noticeKind = nil
        S.Notice(f, kind)
    end
    f.confirm = button(f, "Use it anyway", 120)
    f.confirm:SetPoint("TOPLEFT", 16, y - 96)
    f.unbind = button(f, "Use it and unbind", 150)
    f.unbind:SetPoint("LEFT", f.confirm, "RIGHT", 8, 0)
    f.another = button(f, "Pick another", 110)
    f.another:SetPoint("LEFT", f.unbind, "RIGHT", 8, 0)
    f.confirm:Hide(); f.unbind:Hide(); f.another:Hide()
    y = y - 126

    -- (0.35.554) The Flow Buttons window: everything about them (26.52.57).
    local buttonsView = button(f, "Flow Buttons...", 170)
    buttonsView:SetPoint("TOPLEFT", 16, y)
    buttonsView:SetScript("OnClick", function() if ns.buttonsView then ns.buttonsView:Open() end end)
    f.buttonsView = buttonsView
    local buttonsHelp = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    buttonsHelp:SetPoint("LEFT", buttonsView, "RIGHT", 10, 0)
    buttonsHelp:SetWidth(WIDTH - 220)
    buttonsHelp:SetJustifyH("LEFT")
    buttonsHelp:SetText("Everything about them: what each button does and casts, its keys, how many, where they go and how they look.")
    y = y - 32
    -- Every other key: hover-to-bind mode (Modules/BindMode.lua), here so
    -- it's easy to find (also in the arrow's menu and /flow bind).
    local hover = button(f, "Hover to bind keys...", 170)
    hover:SetPoint("TOPLEFT", 16, y)
    hover:SetScript("OnClick", function() if ns.bind then ns.bind:Start() end end)
    local hoverHelp = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hoverHelp:SetPoint("LEFT", hover, "RIGHT", 10, 0)
    hoverHelp:SetWidth(WIDTH - 220)
    hoverHelp:SetJustifyH("LEFT")
    hoverHelp:SetText("Hover any action button and press a key. Nothing changes until you click Save.")
    y = y - 32
    -- The keys bound straight to a spell (from the Flow Spells list), which
    -- the game's own Key Bindings window never lists: beside the other key
    -- things (0.35.280: "all of the key binding stuff together").
    local shown = button(f, "Show keys bound to spells", 170)
    shown:SetPoint("TOPLEFT", 16, y)
    shown:SetScript("OnClick", function() if ns.commands.keys then pcall(ns.commands.keys) end end)
    f.showKeys = shown
    local shownHelp = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    shownHelp:SetPoint("LEFT", shown, "RIGHT", 10, 0)
    shownHelp:SetWidth(WIDTH - 220)
    shownHelp:SetJustifyH("LEFT")
    shownHelp:SetText("Lists them in chat: keys that cast a spell at once, set from the Flow Spells list.")
    y = y - 32
    end   -- (hasKeys)
    if not hasKeys then
        -- (Every tick says "can't change in combat" here: a quiet line at the top right.)
        f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.status:SetPoint("TOPRIGHT", -16, -16)
        f.status:SetWidth(220)
        f.status:SetJustifyH("RIGHT")
    end

    -- Flow's own options: each place's built-in rows (below), then the
    -- ticks other files added to it with S:AddCheck. Every row says where
    -- it stands both ways: addRow(group by use, place by subject, draw).

    -- Easy keys: what it casts in and around fights.
    -- Heals land on you when nobody friendly is targeted (the game's Auto
    -- Self Cast, in the setup suggestions); this key forces it on you anyway.
    addRow("key", "buffs", function()
        f.selfCastRow, y = choices(f, y, "Heal yourself: hold",
            "Hold this while casting a heal to put it on yourself even with someone else targeted. With nobody friendly targeted, heals land on you with no key at all (Auto Self Cast, in Flow's suggestions below).",
            { { "Alt", "ALT", 46 }, { "Ctrl", "CTRL", 46 }, { "Shift", "SHIFT", 50 }, { "None", "NONE", 50 } },
            function() return GetModifiedClick and GetModifiedClick("SELFCAST") or "ALT" end,
            function(v)
                -- (26.51.47: a binding of the game's: in a fight it is set as the fight ends.)
                ns.AfterCombat("settings:selfcast", function()
                    if SetModifiedClick then SetModifiedClick("SELFCAST", v) end
                    if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
                end)
            end)
        _, y = check(f, y, "Shift + easy key heals you", "(works in fights too)",
            "The target button's key can't change what it casts during a fight (WoW's rule), so a heal Flow shows mid-fight can't be cast with it. Shift + your key always casts your fastest heal on you, fights included.",
            function() return ns.db.cast.shiftHeal ~= false end,
            function(on) ns.db.cast.shiftHeal = on end)
        _, y = check(f, y, "Alt + easy key: healthstone or potion", "(works in fights too)",
            "Alt + your easy key uses your healthstone, or your best healing potion when you carry no healthstone, even when it's on none of your bars. It's set before the fight and can't switch during one.",
            function() return ns.db.cast.altItem ~= false end,
            function(on) ns.db.cast.altItem = on; if ns.cast and ns.cast._setEmergency then ns.cast._setEmergency() end end)
    end)
    addRow("key", "professions", function()
        _, y = check(f, y, "Flow key does fishing and gathering steps", "(/flow action)",
            "Out of combat at a fishing or gathering step, the key equips your pole, puts on a lure, casts and reels in; at veins and herbs it gathers. It's the key of the button with \"Out in the world\".",
            function() return ns.db.actions.enabled ~= false end,
            function(on) ns.db.actions.enabled = on end)
    end)
    -- Your role: what Flow plays you as (dps / heal / tank: one of your
    -- class's specs each). "Why don't we have a section or an option to
    -- set your spec?"
    addRow("key", "combat", function()
        local cd = ns:ClassData()
        if cd and cd.specs then
            local opts, specNames = { { "Auto", "auto", 46 } }, {}
            for _, role in ipairs({ "dps", "heal", "tank" }) do
                local sp = cd.specs[role]
                if sp then
                    local label = ns.ROLE_LABEL and ns.ROLE_LABEL[role] or role
                    opts[#opts + 1] = { label, role, math.max(46, #label * 7 + 16) }
                    specNames[#specNames + 1] = label .. ": " .. sp.name
                end
            end
            local tip = "The role Flow plays you as (" .. table.concat(specNames, ", ") .. "): the gear it suggests, the food, a paladin's seal, blessing and Righteous Fury, a druid's Bear Form. Auto (the usual): by your talents, the tree you've put the most points in; before talents (or with two trees tied), your class's usual levelling role. Also /flow spec. This character only."
            f.specRow, y = choices(f, y, "Your role", tip, opts,
                function() return (ns.db.spec and ns.db.spec.role) or "auto" end,
                function(v) ns.db.spec.role = v ~= "auto" and v or nil end)
        end
    end)
    -- Paladins: the seal Flow suggests (two rows of buttons, one choice),
    -- and the blessing Flow keeps on you.
    local pal = select(2, UnitClass("player")) == "PALADIN" and ns:Get("rotation", "PALADIN")
    if pal and pal.SetSeal then
        addRow("key", "combat.spells", function()
            local tip = "Auto (the usual): by your role (\"Your role\" above). Tanking: Fury; DPS: Command once you have it; healing in a group: Wisdom; otherwise Righteousness. Pick a seal and Flow suggests that one instead (until you know it, its usual one). Or just cast the seal you want: in Auto, Flow suggests that one from then on while you play that role, until you cast another (with a seal picked here, a cast lasts the fight). Auto goes back to your role's and forgets the seals you cast. Also /flow seal. This character only."
            local get = function() return ns.db.paladinSeal or "auto" end
            local set = function(v) pal.SetSeal(v ~= "auto" and v or nil) end
            f.sealRow, y = choices(f, y, "Paladin seal", tip,
                { { "Auto", "auto", 46 }, { "Righteousness", "Seal of Righteousness", 96 },
                  { "Command", "Seal of Command", 70 }, { "Wisdom", "Seal of Wisdom", 62 } }, get, set)
            f.sealRow2, y = choices(f, y, "", tip,
                { { "Light", "Seal of Light", 50 }, { "Justice", "Seal of Justice", 60 },
                  { "Crusader", "Seal of the Crusader", 70 }, { "Fury", "Seal of Fury", 46 } }, get, set, "Paladin seal")
        end)
        addRow("key", "buffs", function()
            local btip = "The blessing Flow keeps on you. Auto (the usual): by your role (\"Your role\" above). Healing: Wisdom; tanking: Kings once you have it; otherwise Might. In Auto you can also just cast the blessing you want on yourself: Flow keeps that one for the role you're playing (Salvation, Light and Sanctuary too); Auto here forgets it. Pick one here and it stays, whatever you cast. Blessings on your group are separate. Also /flow blessing. This character only."
            f.blessRow, y = choices(f, y, "Paladin blessing", btip,
                { { "Auto", "auto", 46 }, { "Might", "Blessing of Might", 54 },
                  { "Wisdom", "Blessing of Wisdom", 62 }, { "Kings", "Blessing of Kings", 50 } },
                function() return ns.db.paladinBlessing or "auto" end,
                function(v) pal.SetBlessing(v ~= "auto" and v or nil) end)
        end)
    end

    -- In a group: what Flow does for and with the people you play with.
    addRow("group", "party", function()
        _, y = check(f, y, "Ctrl + easy key: on a friend you target", "(heals and buffs)",
            "Your buffs and heals always go on you, even with a friend targeted. Ticked: with a friendly player targeted, Ctrl + your easy key casts the shown heal or buff on them. Otherwise (and with this off) Ctrl + key casts your second attack, or the next way to heal up between fights.",
            function() return ns.db.cast.ctrlTarget ~= false end,
            function(on) ns.db.cast.ctrlTarget = on; if ns.cast then ns.cast:ApplyKey() end end)
        _, y = check(f, y, "Target button buffs your group", "(party and raid)",
            "Out of combat, with nothing else to press, the target button casts your buffs on the people in your group who are missing them, the right one for each: a druid's Mark of the Wild for everyone and Thorns for tanks; a paladin's Might for melee, Wisdom for casters, healers and hunters, Kings for tanks.",
            function() return ns.db.rotation.groupBuffs ~= false end,
            function(on)
                ns.db.rotation.groupBuffs = on
                if ns.buttons then ns.buttons.Noted("groupBuffs", on) end   -- (0.35.551: the group job: Buttons.lua)
            end)
        _, y = check(f, y, "Share quests with your party", "(share yours, accept theirs; /flow questshare)",
            "In a group: a quest you pick up is shared when a party member doesn't have it, and Flow players get your quests they're missing, one every few seconds. Quests your party shares with you are accepted when they fit you (your level, your zones or a dungeon, room in your log; the tick below takes them all). Each quest is offered to each person once.",
            function() return ns.db.quests.share ~= false end,
            function(on) ns.db.quests.share = on end)
        _, y = check(f, y, "Accept group invites from friends", "(/flow invites)",
            "Invites from your friends list and Battle.net friends are accepted for you. Anyone else gets the usual popup.",
            function() return ns.db.invites.friends ~= false end,
            function(on) ns.db.invites.friends = on end)
    end)

    -- Finding your way: the arrow, the order of the route, and the map.
    addRow("route", "travel.arrow", function()
        f.arrowRow, y = choices(f, y, "Arrow",
            "Modern (default): a glossy chevron floating over its shadow; when you arrive, a glowing ring with ripples and a beam of light. 3D: the chevron of lines over a ring of pillars. Flat: the plain line arrow. All turn left and right; WoW: Forever gives no heights, so none can point up or down. Also in the arrow's right-click menu and /flow nav arrow.",
            { { "Modern", "modern", 64 }, { "3D", "3d", 40 }, { "Flat", "flat", 44 } },
            function() return ns.nav:ArrowStyle() end,
            function(v) ns.nav:SetArrowStyle(v) end)
        _, y = check(f, y, "Arrow colour by distance", "(off = the route's colour)",
            "Grey while the step is in another zone, red when it's far away turning yellow then green as you close in, blue once you're in its area. Off: the route's colour (purple / blue / orange), green for your own waypoint.",
            function() return ns.nav:ArrowColorMode() == "distance" end,
            function(on) ns.nav:SetArrowColorMode(on and "distance" or "route") end)
        _, y = check(f, y, "Arrow follows paths you've walked", "(off = straight at the step)",
            "On (default): the arrow follows a path you've walked before when that's at most half again as long as the straight line (round a cliff, along a road), and the world map's dotted path bends with it. Into caves and buildings, and into places with their own way in (up Thunder Bluff by its lifts, into the next zone by its pass), it always takes the way you've used. Off: straight at the step, except those.",
            function() return ns.db.nav.arrowPaths ~= false end,
            function(on) ns.db.nav.arrowPaths = on end)
    end)
    homeRow("arrow")
    addRow("route", "travel.route", function()
        _, y = check(f, y, "Finish a zone before leaving it", "(quests too low or high don't count)",
            "The route does this zone's quests before heading to the next zone. Quests too low (less XP) or 3+ levels above you don't hold you here, and a step just over the border or your class trainer can come any time. Waiting steps say \"(Westfall, after this zone)\".",
            function() return ns.db.nav.zoneFirst ~= false end,
            function(on) ns.db.nav.zoneFirst = on; if ns.nav then ns.nav.Ticked(); ns.nav.ByHand() end end)
    end)
    addRow("route", "travel.map", function()
        _, y = check(f, y, "Show the route on the world map", nil, nil,
            function() return ns.db.nav.mapLines ~= false end,
            function(on) ns.db.nav.mapLines = on end)
        -- (26.52.81) How much of it, by how far out the map is: the menu's "On the map", in its words (OnTheMap.lua).
        local OM = ns.onMap
        f.zonesRow, y = choices(f, y, OM.OUT_ROW, OM.OUT_TIP .. " Also under On the map in the right-click menu of the arrow and the Flow Tracker.",
            { { "Next zone", 1, 84 }, { "3", 3 }, { "5", 5 }, { "10", 10 }, { "All", "all", 48 } },
            function() return ns.mapOverlay.ZonesShown() or "all" end,
            function(v) ns.mapOverlay.SetZonesShown(v) end)
        -- 0 = all (nil can't sit in the options list). (The old "Area" choice is one with "Next step" since 0.35.485.)
        f.stopsRow, y = choices(f, y, OM.IN_ROW, OM.IN_TIP .. " Also /flow nav steps.",
            { { "Next + its area", 1, 110 }, { "3", 3 }, { "5", 5 }, { "10", 10 }, { "All", 0, 48 } },
            function() return ns.nav:AreaMode() and 1 or ns.nav:StopsShown() or 0 end,
            function(v) if v == "area" then ns.nav:SetArea(true) else ns.nav:SetStopsShown(v) end end)
        f.pathAlpha, y = slider(f, y, "Path opacity",
            "How strongly the dotted path between your steps is drawn on the world map. 50% is the usual look (the stretch to your next step a little stronger than the rest); 100% is solid, 10% barely there. Also /flow map opacity 10-100.",
            0.1, 1, 0.05,
            function() return ns.mapOverlay and ns.mapOverlay.PathAlpha() or 0.5 end,
            function(v) if ns.mapOverlay then ns.mapOverlay:SetPathAlpha(v) end end,
            function(v) return string.format("%d%%", v * 100 + 0.5) end)
        _, y = check(f, y, "Path moves along the route", "(the dots drift toward your next steps)",
            "The dots of the path on the world map drift slowly from each step toward the next, so you can see which way the route goes. Off: they stand still. (The game moves them; it costs Flow nothing while they drift.)",
            function() return ns.db.nav.pathMotion ~= false end,
            function(on) ns.db.nav.pathMotion = on; if ns.mapOverlay then ns.mapOverlay.PathChanged() end end)
        _, y = check(f, y, "Clean trail on the world map", "(dashes and numbered discs)",
            "The route on the world map drawn the Z-Flow way: the path as still dashes instead of drifting dots, each step a numbered disc (its number inside it) instead of a dot with words beside it, and a gold X on the step you're heading to. The route itself -- which steps, in which order, by which gates -- is worked out exactly as before, and a disc's tooltip says everything its label did. While it's on, \"Path moves along the route\" has nothing to move; \"Path opacity\" still sets how strongly the dashes draw.",
            function() return ns.mapTrail and ns.mapTrail.On() end,
            function(on) if ns.mapTrail then ns.mapTrail.SetOn(on) end end)
        -- (0.35.550) Walked tracks joining into paths: Nav.lua N.Converge.
        f.pathJoin, y = slider(f, y, "Walked tracks join within",
            "Tracks you've walked closer than this become one path, in their middle (the busier one pulls harder), so your walks turn into a few clean paths. Smaller keeps side-by-side paths apart; larger joins more. Applied from the next tidy (after login, or /flow paths tidy).",
            ns.nav.JOIN_MIN, ns.nav.JOIN_MAX, 2,
            function() return ns.nav.JoinRadius() end,
            function(v) ns.db.nav.pathJoin = v end,
            function(v) return string.format("%d yd", v) end)
        _, y = check(f, y, "Step areas on the minimap", nil,
            "The area of the step the arrow points at, on the minimap (and the step you hover in the Flow Tracker). Point at the minimap over any step's area: it lights up, and a tooltip says what to look for there.",
            function() return ns.db.nav.minimapAreas ~= false end,
            function(on) ns.db.nav.minimapAreas = on; if ns.minimapPin then ns.minimapPin:Hide() end end)
        _, y = check(f, y, "Minimap frame", nil,
            "Flow's own frame around the minimap: a two-grey metal ring with a gold pinstripe and the compass letters in the game's font, replacing the stock gold border. The letters turn with a rotating minimap. Off: the stock frame comes back exactly as it was. Its groove can carry small markers: the \"Minimap frame marker\" ticks further down, each off until you set it.",
            function() return ns.db.nav.minimapFrame == true end,
            function(on) ns.db.nav.minimapFrame = on; if ns.minimapFrame then ns.minimapFrame:Refresh() end end)
        _, y = check(f, y, "Profession nodes near you", "(minimap clouds, Flow Tracker line)",
            "Where ore and herbs your professions can gather spawn around you and your next step: tan (ore) and green (herb) clouds on the minimap, and \"Nearby: Iron Deposit x3\" under the Flow Tracker's steps (+skill when it still raises your skill).",
            function() return ns.db.nav.nearbyNodes ~= false end,
            function(on) ns.db.nav.nearbyNodes = on; if ns.minimapPin then ns.minimapPin:Hide() end end)
    end)
    homeRow("map")
    addRow("route", "travel.arrow", function()
        _, y = check(f, y, "Colour-blind route colours", "(safer colours)",
            "The arrow (and the trail to your next step) is coloured by distance: grey = in another zone, orange to green = closing in, blue = you're in the area. The route's colour shows its state: blue = Shortest path, purple = Most XP first, orange = Custom route (you picked the next step), green = your own waypoint (the arrow too, with \"Arrow colour by distance\" off). On: the same roles in colours that stay apart for the common kinds of colour blindness.",
            function() return ns.theme:ColorBlind() end, function(on) ns.theme:SetColorBlind(on) end)
    end)

    -- Quests: at the NPC.
    addRow("quests", "travel", function()
        _, y = check(f, y, "Turn in finished quests for you", "(hold Ctrl as you click an NPC: that visit is yours)",
            "Talk to the NPC and Flow picks the finished quest, completes it and takes the reward. With several rewards to choose from, you pick (the green arrow is Flow's pick: its tooltip says why). Quests that take gold are left to you.",
            function() return ns.db.quests.autoTurnIn ~= false end,
            function(on) ns.db.quests.autoTurnIn = on end)
        -- (0.35.791) The same two ticks as on the quest window (Quests/AcceptBar.lua).
        local function barNow() if ns.acceptBar and ns.acceptBar.Refresh then pcall(ns.acceptBar.Refresh) end end
        _, y = check(f, y, "Accept Flow's route quests for you", "(hold Ctrl as you click an NPC: that visit is yours)",
            "Talk to a quest giver and Flow opens and accepts the quests your route has you pick up (after turning in any finished ones): in the zones you picked and near your level, and in a city your class quests and the ones that lead into your zones. Any other quest is left to you, and a line at the top of the quest window says why; take one in a zone you haven't ticked and Flow asks if you want to quest there. Also a tick on the quest window.",
            function() return ns.db.quests.autoAccept ~= false end,
            function(on) ns.db.quests.autoAccept = on; barNow() end)
        _, y = check(f, y, "Accept every quest for you", "(hold Ctrl as you click an NPC: that visit is yours)",
            "Flow takes every quest an NPC offers you, grey ones too, whether or not it's on your route. Repeatable hand-ins are left to you, for they use up what you carry. Also a tick on the quest window.",
            function() return ns.db.quests.acceptAll == true end,
            function(on) ns.db.quests.acceptAll = on; barNow() end)
    end)

    -- Loot and selling: at a corpse, at a vendor.
    addRow("loot", "gear.loot", function()
        _, y = check(f, y, "Leave junk behind when looting", "(Flow auto-loots the rest)",
            "Grey items stay in the corpse; everything else (money, quest items, gear, materials) is looted for you. The game's own Auto Loot can't skip junk, so Flow does the looting while this is on and gives it back when you turn this off. Hold Shift to loot by hand. With Skinning, leave it off: a corpse with junk still on it can't be skinned.",
            function() return ns.db.loot.skipJunk == true end,
            function(on) ns.lootFilter:SetEnabled(on) end)
    end)
    addRow("loot", "bags", function()
        _, y = check(f, y, "Flow Seller: auto-sell at vendors", "(also on the Flow Seller drawer)",
            "When you open a vendor, sell everything Flow marks to sell: up to 12 a visit, so you can buy any back (Flow then never sells it again).",
            function() return ns.db.sell.autoAll == true end,
            function(on) ns.db.sell.autoAll = on end)
        _, y = check(f, y, "Flow Seller: auto-sell grey junk", nil,
            "Sells every grey item as soon as you open a vendor.",
            function() return ns.db.sell.autoJunk == true end,
            function(on) ns.db.sell.autoJunk = on end)
        _, y = check(f, y, "Flow Seller: auto-cleanup after selling", "(also on the Flow Seller)",
            "After the Flow Seller sells something, your bags are tidied with the game's Clean Up Bags (the broom on your bags).",
            function() return ns.db.sell.autoCleanup ~= false end,
            function(on) ns.db.sell.autoCleanup = on end)
    end)
    homeRow("seller")

    -- New spells and professions: when you learn something.
    addRow("learn", "combat.spells", function()
        _, y = check(f, y, "New spells: offer to place or bind them", "(/flow newspell)",
            "When you learn a spell, a small card shows it for 10 s: put it on your bar, drag it where you want it, bind a key to it (you confirm first), or say you don't want it on your bars (Flow then stops asking).",
            function() return ns.db.spellbar.offer ~= false end,
            function(on) ns.db.spellbar.offer = on end)
        _, y = check(f, y, "Upgrade spell ranks on your bars", "(when you learn a rank)",
            "When you learn a higher rank of a spell, every action bar slot with an older rank of it gets the new one (after the fight, if you're in one). A lower rank you put back on purpose stays until you learn the next rank.",
            function() return ns.db.spellbar.upgradeRanks ~= false end,
            function(on) ns.db.spellbar.upgradeRanks = on; ns.oldRanks.Dirty() end)
    end)
    addRow("learn", "professions", function()
        _, y = check(f, y, "Profession reminders", "(/flow prof remind)",
            "Now and then (after you log in, when you level up, when a skill reaches its cap, in a town with a trainer you need) a small card says what to learn or train next for your professions, and can point the arrow at the trainer. It closes by itself after 8 s.",
            function() return ns.db.prof.remind ~= false end,
            function(on) ns.db.prof.remind = on end)
    end)

    -- On your screen: Flow's windows (registry "window"), then what other
    -- files add (the trackers, Flow's buttons on the game's windows), then
    -- the tooltips and the intro.
    addRow("screen", "general.windows", function()
        local wins = {}
        for _, w in ns:Each("window") do wins[#wins + 1] = w end
        table.sort(wins, function(a, b) return (a.order or 50) < (b.order or 50) end)
        for _, w in ipairs(wins) do
            _, y = check(f, y, "Show the " .. w.name, "(hidden ones: Show in any Flow menu)",
                "Off hides it. While it's hidden, every Flow right-click menu offers \"Show " .. w.name .. "\" at the bottom.",
                function() local ok, h = pcall(w.hidden); return not (ok and h) end,
                function(on) pcall(on and w.show or w.hide) end)
        end
    end)
    addRow("screen", "general", function()
        _, y = check(f, y, "Tooltips where WoW shows them", "(and the step card)",
            "Flow's tooltips and its step card open where WoW shows its own tooltips (the spot you set in Edit Mode or the interface options). Off: next to what you hover or click. A step card you dragged somewhere stays there. (The arrow's drawer opens beside the arrow, or where you Ctrl-dragged it.)",
            function() return ns.TipsAtGameSpot() end,
            function(on) ns.db.settings.tipsBeside = not on end)
        _, y = check(f, y, "Intro on the arrow when you log in", "(/flow splash replays it)",
            "After logging in or /reload the arrow spins, shows FLOW in its ring, and the version and status underneath.",
            function() return ns.db.splash.enabled ~= false end,
            function(on) ns.db.splash.enabled = on end)
    end, true)

    -- Just for fun: Bonus mode and its extras. (By subject it has no topic
    -- of its own: optional presentation, so General and Appearance.)
    if ns.bonus then
        addRow("fun", "general", function()
            _, y = check(f, y, "Bonus mode: extras just for fun", "(off by default; /flow bonus)",
                "Turns on Flow's fun extras, listed below (each has its own switch).",
                function() return ns.bonus:On() end,
                function(on) ns.bonus:Set(on) end)
            for _, x in ipairs(ns.bonus.EXTRAS) do
                _, y = check(f, y, "   " .. x.label, "(needs Bonus mode)", x.why,
                    function() return ns.db.bonus[x.key] ~= false end,
                    function(on) ns.db.bonus[x.key] = on end)
            end
        end, true)
    end

    -- (26.52.1) A menu section with a home (Flow Buffs' options) is one more built-in row of that window's part.
    for _, sec in ipairs((ns.menu and ns.menu.SettingsSections and ns.menu.SettingsSections()) or {}) do
        if sec.home and S.HOMES[sec.home] then
            addRow(sec.group, sec.topic, function() drawSection(sec) end)
            homeRow(sec.home)
        end
    end
    -- (Tests) the topics the page's own rows are filed under: S.ROW_TOPICS must name each.
    f.rowTopics = {}
    for _, r in ipairs(rows) do
        local p = S.PlaceOf(r, "subject")
        if p and not r.home then f.rowTopics[p:match("^[^.]+")] = true end   -- (a homed one stands on its window)
    end
    -- The first place, under the keys: Easy keys' rows by use, Windows and
    -- buttons' by subject.
    if hasKeys then drawPlace(first) end

    -- Every other place, in order, under its heading.
    local function has(key)
        return #rowsAt(key) > 0 or #S.ExtrasFor(key, filing) > 0 or #sectionsAt(key) > 0
    end
    local function wanted(key) return not only or only.keys[key] == true end   -- (a sub-page draws only its own places)
    if filing == "subject" then
        -- Each topic's heading, then its sections'. (General and
        -- Appearance's heading is at the top of the page; its own rows
        -- follow Windows and buttons with no second heading.)
        for _, p in ipairs(S.PLACES) do
            if p.key ~= first and wanted(p.key) and has(p.key) then
                y = y - 10
                if p.key ~= "general" then
                    f.groupTop[p.key] = y
                    if p.section then y = subheading(f, y, p.title) else y = heading(f, y, p.title, p.note) end
                end
                drawPlace(p.key)
            end
        end
        -- Ticks that name no place on the list: drawn last, never hidden --
        -- and the settings self-test fails while any stand here.
        buildingPlace = nil
        local unfiled = S.ExtrasUnfiled()
        if not only and #unfiled > 0 then
            y = y - 10
            y = heading(f, y, "Not filed yet", "added without a topic: file each under one")
            for _, x in ipairs(unfiled) do
                _, y = check(f, y, x.label, x.note, x.tip, x.get, x.set)
            end
        end
    else
        for _, g in ipairs(S.GROUPS) do
            if g.key ~= first and has(g.key) then
                y = y - 10
                f.groupTop[g.key] = y
                y = heading(f, y, g.title, g.note)
                drawPlace(g.key)
            end
        end
    end
    -- (0.35.1019) The ticks that live on one window: last, by window, each also in that window's own menu.
    -- Still on the page, so the search finds them; S:OpenFor(window) scrolls here (26.51.6: on the sub-page
    -- "On their windows", drawn by this same code).
    f.homeTop, f.homeEnd = {}, {}
    -- (0.35.1041) The built-in rows with a home (homeRow) count too: a window with only those still has its part.
    local builtIn = {}
    for _, r in ipairs(rows) do if r.home then builtIn[r.home] = builtIn[r.home] or {}; table.insert(builtIn[r.home], r) end end
    f.builtInHomes = builtIn
    local homes = S.HomesInUse(builtIn)
    if #homes > 0 and (not only or only.windows) then   -- (on a sub-page: only "On their windows"' own)
        y = y - 10
        buildingPlace = nil
        f.groupTop.onwindow = y
        y = heading(f, y, "On their windows", "each also in its window's right-click menu, or its title bar's cog")
        for _, h in ipairs(homes) do
            f.homeTop[h.key] = y
            y = subheading(f, y, h.title)
            -- (0.35.1050) A row here is still found by the words of the group and the subject it would
            -- stand under: since 0.35.1041 "map" no longer found the Minimap frame, drawn here with none.
            for _, r in ipairs(builtIn[h.key] or {}) do
                buildingPlace, buildingAlso = S.PlaceOf(r, filing), S.PlaceOf(r, other)
                r.draw()
            end
            for _, x in ipairs(S.HomeChecks(h.key)) do
                buildingPlace, buildingAlso = S.PlaceOf(x, filing), S.PlaceOf(x, other)
                _, y = check(f, y, x.label, x.note, x.tip, x.get, x.set)
            end
            buildingPlace, buildingAlso = nil, nil
            f.homeEnd[h.key] = y   -- (26.51.6: where its part ends, for the glow its cog lights: S.Glow)
        end
    end
    y = y - 10

    -- Suggested WoW settings (Setup.lua rows)
    if not only or only.suggest then
    buildingPlace = "suggest"
    f.suggestTop = y
    y = heading(f, y, "Suggested WoW settings", "the game's own settings, kept apart from Flow's")
    local intro = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", 16, y + 4)
    intro:SetWidth(WIDTH - 40)
    intro:SetJustifyH("LEFT")
    intro:SetText("Game settings that help while levelling. The tick is how it's set now; hover a row for why. A row that differs may be how you want it.")
    y = y - 22
    -- (0.35.480) A table: the tick and the setting, what Flow suggests, how
    -- it's set now, and whether the two match. "That way it's also clear, if
    -- they hit do it, what's going to change."
    local C = S.SUGGEST_COLS
    for _, col in ipairs({ { "Setting", C.label }, { "Flow suggests", C.want }, { "Now", C.now }, { "Match", C.mark } }) do
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOPLEFT", col[2], y)
        h:SetText(col[1])
    end
    f.suggestHeadY = y
    y = y - 16
    local suggestions = {}
    f.suggestRows = {}
    for _, r in ipairs(ns.setup and ns.setup:Rows() or {}) do
        local item = r.item
        if item.isOn then
            local c
            c, y = check(f, y, item.label, nil, item.why, item.isOn, item.set)
            c.label:SetWidth(C.want - C.label - 8)
            c.label:SetJustifyH("LEFT")
            if c.label.SetWordWrap then c.label:SetWordWrap(false) end
            local function cell(x, font)
                local t = f:CreateFontString(nil, "OVERLAY", font)
                t:SetPoint("LEFT", c, "LEFT", x - 14, 0)
                return t
            end
            c.want = cell(C.want, "GameFontHighlight")
            c.want:SetText(item.suggested and "on" or "off")
            c.now = cell(C.now, "GameFontHighlight")
            c.mark = cell(C.mark, "GameFontHighlightSmall")
            local function cells()
                local ok, on = pcall(item.isOn)
                return S.SuggestCells(item.suggested, ok and on)
            end
            c.nowText = function() local _, now = cells(); return now end
            c.markText = function() local _, _, same = cells(); return S.SuggestMark(same) end
            c.item = item
            f.suggestRows[#f.suggestRows + 1] = c
            suggestions[#suggestions + 1] = item
        elseif item.choices then
            -- (26.53.62) One of a few values, yours to pick: Flow suggests none, so "Use Flow's suggestions" leaves it alone.
            local c
            c, y = choices(f, y, item.label, item.why, item.choices(), item.get, item.set)
            c.item = item
            f.suggestChoices = f.suggestChoices or {}
            f.suggestChoices[#f.suggestChoices + 1] = c
        elseif item.now and not item.action then
            local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("TOPLEFT", 42, y - 4)
            t:SetWidth(WIDTH - 70)
            t:SetJustifyH("LEFT")
            local ok, now = pcall(item.now)
            t:SetText(item.label .. ":  |cffffd200" .. tostring(ok and now or "?") .. "|r  |cff888888" .. (item.why or "") .. "|r")
            y = y - math.max(24, t:GetStringHeight() + 8)
        end
    end
    local all = button(f, "Use Flow's suggestions", 190)
    all:SetPoint("TOPLEFT", 16, y - 6)
    local function useAll()
        local n = 0
        for _, item in ipairs(suggestions) do
            local want = item.suggested and true or false
            if want ~= (item.isOn() and true or false) then pcall(item.set, want); n = n + 1 end
        end
        ns.db.setup.done = true
        ns:Print(n .. " setting(s) changed to Flow's suggestions.")
        refresh()
    end
    all:SetScript("OnClick", function()
        -- (26.51.47) The game's own settings: some it locks in a fight, so in one they change as it ends.
        if ns.afterCombat.Held("settings:suggestions", useAll) then f.status:SetText("The game's settings change after this fight.") return end
        useAll()
    end)
    f.suggestAll = all
    -- What that button would change, said beside it before you click.
    local will = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    will:SetPoint("TOPLEFT", all, "TOPRIGHT", 10, -1)
    will:SetWidth(WIDTH - 250)
    will:SetJustifyH("LEFT")
    f.suggestWill = will
    f.suggestRefresh = function()
        local list = {}
        for _, item in ipairs(suggestions) do
            local ok, on = pcall(item.isOn)
            local _, _, same = S.SuggestCells(item.suggested, ok and on)
            if not same then list[#list + 1] = { label = item.label, to = item.suggested and "on" or "off" } end
        end
        will:SetText(S.SuggestWill(list))
        all:SetEnabled(#list > 0)
    end
    y = y - 64
    end   -- (the suggested settings)
    -- (26.51.4) Where to file a problem or an idea, at the end of the main page (the game's Options > AddOns,
    -- Flow, too): the one place reports are read.
    if not only then
        local issues = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        issues:SetPoint("TOPLEFT", 16, y - 10)
        issues:SetWidth(WIDTH - 40); issues:SetJustifyH("LEFT")
        issues:SetText(S.IssuesText())
        f.issuesLine = issues
        y = y - 40
    end
    -- (0.35.1013) The very bottom of the main page: whatever another file puts there (the developer-mode button,
    -- DevMode.lua). Not on a sub-page: the five taps belong to the main page's own end.
    if not only and S.PageEnd then local okE, yE = pcall(S.PageEnd, f, y); if okE and type(yE) == "number" then y = yE end end
    f:SetHeight(-y + 20)

    -- The search box, top right, over the title's line. Typing lights the
    -- rows that match gold and dims the rest; the page scrolls to the best
    -- match, and Enter goes to the next one. Clearing the box puts every
    -- row back as it was. (Rows are lit and jumped to, never moved: the
    -- page's rows stand at fixed positions, hand-made ones included.)
    -- The box hangs on the page itself, not the scrolling child, so it
    -- stays in reach after a jump; -40 puts its right edge over the
    -- child's (the scroll bar's 28 and the child's spare 12).
    if not only then   -- (a sub-page is short: no search; the main page searches them all)
    -- (Enter goes to the next match, not out of the box: that's what you'd press it for here.)
    local applySearch, nextMatch
    local search = ns.ui.TextBox(parent, { search = true, width = 170, max = 40, tipSide = "ANCHOR_BOTTOM",
        tip = { "Find a setting",
            "Type the words for the setting you want: the rows that match turn gold, the rest dim, and the page goes to the best match. Enter goes to the next one." },
        onChange = function() applySearch() end,
        onEnter = function(self) nextMatch(self) end })
    search:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -40, -18)
    f.search = search
    local searchLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchLabel:SetPoint("RIGHT", search, "LEFT", -8, 0)
    searchLabel:SetText("Search:")
    local searchCount = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchCount:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -40, -42)
    searchCount:SetWidth(240)
    searchCount:SetJustifyH("RIGHT")
    f.searchCount = searchCount
    f.onParent[#f.onParent + 1] = search
    f.onParent[#f.onParent + 1] = searchLabel
    f.onParent[#f.onParent + 1] = searchCount
    f.searchMatches = {}
    f.searchAt = 0
    local function searchJump(at)
        local m = f.searchMatches[at]
        if not m then return end
        f.searchAt = at
        f.scroll:SetVerticalScroll(math.max(0, -m.y - 10))
        if #f.searchMatches > 1 then
            searchCount:SetText(string.format("%d of %d matches", at, #f.searchMatches))
        else
            searchCount:SetText("1 match")
        end
    end
    function applySearch()   -- (declared above)
        local words = S.SearchWords(search:GetText())
        f.searchMatches = {}
        f.searchAt = 0
        if #words == 0 then
            for _, r in ipairs(f.searchRows) do r.mark:SetTextColor(1, 1, 1) end
            searchCount:SetText("")
            return
        end
        local best = nil
        local bestScore = 0
        for _, r in ipairs(f.searchRows) do
            local score = S.SearchMatch(r, words)
            if score then
                f.searchMatches[#f.searchMatches + 1] = r
                r.mark:SetTextColor(1, 0.82, 0.25)
                if score > bestScore then best, bestScore = #f.searchMatches, score end
            else
                r.mark:SetTextColor(0.45, 0.45, 0.45)
            end
        end
        if #f.searchMatches == 0 then
            searchCount:SetText("no match")
            return
        end
        searchJump(best or 1)
    end
    function nextMatch(self)   -- (declared above)
        local n = #f.searchMatches
        if n == 0 then self:ClearFocus() return end
        searchJump(f.searchAt % n + 1)
    end
    end   -- (not only)

    if not hasKeys then return f end
    -- Key capture overlay (over the visible page).
    local cap = CreateFrame("Button", nil, parent)
    cap:SetAllPoints(parent)
    cap:SetFrameLevel(parent:GetFrameLevel() + 50)
    cap.bg = cap:CreateTexture(nil, "BACKGROUND")
    cap.bg:SetAllPoints()
    cap.bg:SetColorTexture(0, 0, 0, 0.85)
    cap.text = cap:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cap.text:SetPoint("CENTER")
    cap.text:SetText("Press a key for Flow (Escape cancels)")
    cap:EnableKeyboard(true)
    -- (A new frame keeps the keys it takes already; the game refuses this call in a fight, when the page may be built now.)
    if cap.SetPropagateKeyboardInput and not InCombatLockdown() then cap:SetPropagateKeyboardInput(false) end
    cap:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then stopCapture("Cancelled.") return end
        if MODIFIER_KEYS[key] then return end
        choose(withModifiers(key))
    end)
    cap:RegisterForClicks("AnyUp")
    cap:SetScript("OnMouseDown", function(_, mb)
        if MOUSE[mb] then choose(withModifiers(MOUSE[mb])) end
    end)
    cap:Hide()
    f.capture = cap
    f.onParent[#f.onParent + 1] = cap

    -- (f.slot: which key is being set, 1 or 2.)
    -- (26.51.47: in a fight too; the key is bound as the fight ends, ns.buttons.SetKey.)
    local function startCapture(slot)
        frame = f   -- (the page clicked: stopCapture and choose write on it)
        f.slot = slot
        f.confirm:Hide(); f.unbind:Hide(); f.another:Hide()
        f.status:SetText("")
        f.capturing = true
        cap:Show()
    end
    for slot, row in pairs(f.slotRows) do
        row.set:SetScript("OnClick", function() startCapture(slot) end)
        row.clear:SetScript("OnClick", function()
            setSlotKey(nil, slot)
            f.status:SetText(S.SLOT_NAME[slot]:gsub("^%l", string.upper) .. " cleared; that key does what it did before.")
            refresh()
        end)
    end
    f.addButton:SetScript("OnClick", function()
        local J = ns.buttons
        if not J then return end
        J.SetCount(J.Count() + 1)
        f.status:SetText(string.format("Button %d added: set its key here; its jobs are in Flow Buttons.", J.Count()))
        refresh()
    end)
    f.removeButton:SetScript("OnClick", function()
        local J = ns.buttons
        if not J or J.Count() <= 1 then return end
        local gone = J.Count()
        J.SetCount(gone - 1)
        f.status:SetText(string.format("Button %d removed (its set-up is kept for when it comes back).", gone))
        refresh()
    end)
    f.set3:SetScript("OnClick", function() startCapture(3) end)
    f.set4:SetScript("OnClick", function() startCapture(4) end)
    f.clear4:SetScript("OnClick", function()
        setSlotKey(nil, 4)
        f.status:SetText("The self button's second key cleared; that key does what it did before.")
        refresh()
    end)
    f.clear3:SetScript("OnClick", function()
        setSlotKey(nil, 3)
        f.status:SetText("The self button's key cleared; that key does what it did before.")
        refresh()
    end)
    set:SetScript("OnClick", function() startCapture(1) end)
    set2:SetScript("OnClick", function() startCapture(2) end)
    f.clear:SetScript("OnClick", function()
        ns.cast:SetKey(nil, 1)
        f.status:SetText("Flow's key cleared; that key does what it did before.")
        refresh()
    end)
    f.clear2:SetScript("OnClick", function()
        ns.cast:SetKey(nil, 2)
        f.status:SetText("Second key cleared; that key does what it did before.")
        refresh()
    end)
    f.confirm:SetScript("OnClick", function()
        setSlotKey(f.pendingKey, f.slot)
        f.noticeKind = "done"
        f.status:SetText(doneText(f.pendingKey, f.slot))
        f.confirm:Hide(); f.unbind:Hide(); f.another:Hide()
        refresh()
    end)
    -- Takes the key and removes the game's own binding from it, for good
    -- ("allow me to clear the conflict too").
    f.unbind:SetScript("OnClick", function()
        -- (26.51.47: a binding of the game's: in a fight it is taken off as the fight ends.)
        local key, slot = f.pendingKey, f.slot
        if ns.afterCombat.Held("settings:unbind", function() S.Unbind(key) end) then
            setSlotKey(key, slot)
            f.status:SetText(doneText(key, slot) .. "  |cffffd200" .. ns.afterCombat.NOTE .. "|r")
            f.confirm:Hide(); f.unbind:Hide(); f.another:Hide()
            refresh()
            return
        end
        local was = S.Unbind(f.pendingKey)
        setSlotKey(f.pendingKey, f.slot)
        f.noticeKind = "done"
        f.status:SetText(doneText(f.pendingKey, f.slot) .. (was and ("  |cffffd200" .. was .. " no longer has that key.|r") or ""))
        f.confirm:Hide(); f.unbind:Hide(); f.another:Hide()
        refresh()
    end)
    f.another:SetScript("OnClick", function()
        f.confirm:Hide(); f.unbind:Hide(); f.another:Hide()
        f.status:SetText("")
        f.capturing = true
        cap:Show()
    end)
    return f
end

S._build = build

-------------------------------------------------------------------------------
-- The page in Options > AddOns.
-------------------------------------------------------------------------------

local canvas, category
local subCanvas, subCategory = {}, {}   -- (S.SUBPAGES, by id)

-- Shows a sub-page (built the first time), by its id. In a fight too (26.51.47: plain frames).
-- -> the page, or nil.
function S.ShowSub(id)
    local sub = subCanvas[id]
    if not sub then return nil end
    if not subPages[id] then
        for _, def in ipairs(S.SUBPAGES) do
            if def.id == id then build(sub, "subject", def) end
        end
    end
    frame = subPages[id] or frame
    return subPages[id]
end

-- (Tests) builds a sub-page without opening it. -> the page.
function S._BuildSub(id)
    return S.ShowSub(id)
end

-- Shows the page filed by `filing` (built the first time), and hides the
-- other. In a fight too (26.51.47: it makes plain frames, which the game allows). In Flow's own window while
-- that is up (26.52.78), else in the game's Options; options = true: there whatever is up. -> the page, or nil.
function S.ShowPage(filing, options)
    filing = filing == "subject" and "subject" or "use"
    local at, set = canvas, pages
    if own and own.on and not options then at, set = own.body, own.pages end
    if not at then return nil end
    if not set[filing] then
        build(at, filing, nil, set ~= pages and set or nil)
    end
    for k, p in pairs(set) do
        for _, bit in ipairs(p.onParent) do
            if k == filing then
                if bit ~= p.capture then bit:Show() end
            else
                bit:Hide()
            end
        end
    end
    frame = set[filing]
    -- (26.53.45) The page by use and the one by subject both ask for this name, and the game leaves a name with the first
    -- that had it: after a switch it was the page you no longer see. It's the one in use.
    if set == pages then _G.FlowSettings = frame end
    return frame
end
-- (26.52.78) Flow's own window for the page: body, the frame its pages hang on (SettingsWindow.lua makes it once).
function S.UseBody(body) own = own or { body = body, pages = {} } end
-- The page stands in Flow's own window (on) or in the game's Options again (off). -> the page in use, or nil.
function S.StandInOwn(on)
    if not own then return nil end
    own.on = on and true or false
    if on then return S.ShowPage(S.Filing()) end
    for _, p in pairs(own.pages) do   -- (a key being picked there: no more, it would hold the keyboard when shown again)
        p.capturing = false
        if p.capture then p.capture:Hide() end
    end
    frame = pages[S.Filing()] or frame
    return frame
end
-- Is Flow's own window the one in use?
function S.InOwn() return own ~= nil and own.on == true end
-- Every built page that can be seen now, wherever it stands.
function S.PagesInSight()
    local out = {}
    for _, set in ipairs({ pages, subPages, own and own.pages }) do
        for _, p in pairs(set) do if p:IsVisible() then out[#out + 1] = p end end
    end
    return out
end
S.Refresh = refresh

-- Files the page by use or by subject (S.FILINGS), and shows it so.
function S.SetFiling(v)
    if v ~= "subject" and v ~= "use" then return end
    ns.db.settings = ns.db.settings or {}
    ns.db.settings.filing = (v == "subject") and "subject" or nil
    if frame then S.ShowPage(v); refresh() end
end

-- (Tests) builds the page without opening it, so its rows can be checked:
-- filed as you have it, or by `filing`.
function S._Build(filing)
    if canvas then S.ShowPage(filing or S.Filing(), true) end
    return frame
end

local function register()
    canvas = CreateFrame("Frame")
    canvas.name = "Flow"
    canvas:SetSize(WIDTH + 40, 600)
    canvas:SetScript("OnShow", function(self)
        S.ShowPage(S.Filing(), true)
        refresh()
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(canvas, "Flow")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(canvas)
    end
    -- The sub-pages, listed under Flow in the left tree (the older page
    -- list names Flow as their parent).
    for _, def in ipairs(S.SubpagesInUse()) do   -- (0.35.1048: none with nothing to show)
        local sub = CreateFrame("Frame")
        sub.name = def.title
        sub.parent = "Flow"
        sub:SetSize(WIDTH + 40, 600)
        sub:SetScript("OnShow", function()
            S.ShowSub(def.id)
            refresh()
        end)
        subCanvas[def.id] = sub
        if category and Settings and Settings.RegisterCanvasLayoutSubcategory then
            local ok, subcategory = pcall(Settings.RegisterCanvasLayoutSubcategory, category, sub, def.title)
            if ok then subCategory[def.id] = subcategory end
        elseif not category and InterfaceOptions_AddCategory then
            pcall(InterfaceOptions_AddCategory, sub)
        end
    end
end

-- The game's own call that opens its Options at a page (its own function, so a self-test can stand in for it,
-- never for the game's). -> true when it ran.
-- (26.52.78) Never in a fight, whoever asks: it runs the game's protected OpenSettingsPanel, blocked then.
function S.GameOpen(id)
    if InCombatLockdown() then return false end
    return pcall(Settings.OpenToCategory, id) and true or false
end

-- Opens Flow's page in the game's Options. `section` "suggest" scrolls to
-- the suggested WoW settings. Returns false if this client has no page.
-- (26.51.47) In a fight too: "let's just allow all flow windows to be open in combat".
-- (26.52.78) But never through the game's Options then: OpenToCategory runs the game's protected
-- OpenSettingsPanel, and taint.log had it blocked, Flow blamed (27 Dec). In a fight the same page opens in a
-- window of Flow's own (S.OpenOwn, SettingsWindow.lua), which asks nothing of the game's.
-- fight: stands in for the game's lockdown (the self-tests).
function S:Open(section, fight)
    if fight == nil then fight = InCombatLockdown() and true or false end
    if fight then
        local ok = S.OpenOwn and S.OpenOwn(section) and true or false
        S.lastOpen = { section = section, sub = false, how = "Flow's own window", ok = ok, fight = true }
        return ok
    end
    if S.CloseOwn then S.CloseOwn() end   -- (left open since the fight: one Flow Settings at a time)
    local opened = false
    local target = section and subCategory[section] or nil   -- (a sub-page: "suggest", or a topic's key)
    local how, id = "none", nil
    if category and Settings and Settings.OpenToCategory then
        local at = target or category
        id = (at.GetID and at:GetID()) or at
        how = "Settings.OpenToCategory"
        opened = S.GameOpen(id)
    elseif canvas and InterfaceOptionsFrame_OpenToCategory then
        how = "InterfaceOptionsFrame_OpenToCategory"
        opened = pcall(InterfaceOptionsFrame_OpenToCategory, canvas)
        pcall(InterfaceOptionsFrame_OpenToCategory, canvas)  -- (older clients need it twice)
    end
    -- (26.51.6) What was asked of the game, for the diagnostics' "settings cog" lines (S.CogLines).
    S.lastOpen = { section = section, sub = target ~= nil, how = how, id = id, ok = opened and true or false }
    if not opened then return false end
    if target then S.ShowSub(section) elseif canvas then S.ShowPage(S.Filing()) end
    refresh()
    if section == "suggest" and not target and frame and frame.scroll and frame.suggestTop then
        S.ScrollPageTo(frame, frame.suggestTop)   -- (26.51.6: again until the page is laid out, as a cog's)
    end
    return true
end

-- (26.51.6) Flow Settings at one window's settings, from that window's menu or its title bar's cog. "Can it
-- actually go to the specific setting we're clicking on? Flow Router's cog opens the Flow Router settings."
-- Until now it opened the main Flow page and asked for a scroll one frame later, before the game had laid the
-- page out (its scroll range still 0), so the page stayed at its top: the general settings.
-- Now: the game's Options at Flow's "On their windows" sub-page (S.COG_PAGE: only the windows' settings, by
-- window), through Settings.OpenToCategory with the sub-category's ID (S:Open; never ShowUIPanel), scrolled
-- to the window's part (S.ScrollPageTo, again each moment until the page is laid out), that part glowing
-- for a few seconds (S.Glow). Driven by the window's settings home (its S.HOMES key) alone, never by which
-- window it is. A client with no sub-pages opens the main page, which has the same part at its end.
-- What was asked and what showed is kept for the diagnostics ("--- settings cog", S.CogLines).
S.COG_PAGE = "windows"
-- Pure: the scroll that brings a part whose top is `top` (a page's y, 0 or below) to the top of the page.
function S.ScrollFor(top)
    return math.max(0, -(tonumber(top) or 0) - 10)
end
-- Pure: has a scroll of `now` reached `want`, on a page whose scroll range is `range`? (A part in the last
-- screenful can't come to the top: the end of the page is as far as it goes.)
function S.ScrolledTo(now, want, range)
    now, want, range = tonumber(now) or 0, tonumber(want) or 0, tonumber(range) or 0
    if now >= want - 1 then return true end
    return range > 0 and range < want and now >= range - 1
end
S.SCROLL_TRIES = 10
-- Scrolls `page` to the part at `top`: now, and again every tenth of a second until it's there (the game lays
-- a page out only once it's shown: until then its scroll range is 0 and a scroll is undone). rec: a record
-- for the diagnostics, given the scroll asked for and what it got.
function S.ScrollPageTo(page, top, rec)
    local sc = page and page.scroll
    if not sc then return false end
    local want = S.ScrollFor(top)
    local tries = 0
    local function try()
        tries = tries + 1
        local range = sc:GetVerticalScrollRange() or 0
        sc:SetVerticalScroll(math.min(want, range))
        local now = sc:GetVerticalScroll() or 0
        if rec then rec.want, rec.scrolled, rec.range, rec.tries = want, now, range, tries end
        if S.ScrolledTo(now, want, range) or tries >= S.SCROLL_TRIES then return end
        C_Timer.After(0.1, try)
    end
    try()
    return true
end
S.GLOW_SECS = 3
-- Lights a window's part of `page` (its heading and its ticks) in Flow's accent, fading after a few seconds,
-- so the eye lands on it. -> true when the page has that part.
function S.Glow(page, window)
    local top = page and page.homeTop and page.homeTop[window]
    if not top then return false end
    local bottom = (page.homeEnd and page.homeEnd[window]) or (top - 26)
    local g = page.homeGlow
    if not g then
        g = page:CreateTexture(nil, "BACKGROUND")
        local a = ns.theme and ns.theme.arrow or { 1, 0.6, 0 }
        g:SetColorTexture(a[1], a[2], a[3], 0.16)
        local ag = g:CreateAnimationGroup()
        local fade = ag:CreateAnimation("Alpha")
        fade:SetFromAlpha(1); fade:SetToAlpha(0)
        fade:SetStartDelay(S.GLOW_SECS); fade:SetDuration(1.5)
        ag:SetScript("OnFinished", function() g:Hide(); g:SetAlpha(1) end)
        g.fade = ag
        page.homeGlow = g
    end
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", page, "TOPLEFT", 8, top + 4)
    g:SetSize(WIDTH - 24, math.max(22, top - bottom))
    g:SetAlpha(1)
    g:Show()
    page.homeGlowKey = window
    g.fade:Stop(); g.fade:Play()
    return true
end
-- The page a window's settings open on: the "On their windows" sub-page where this client lists sub-pages,
-- else the main page. -> the page and its name.
function S.CogPage()
    if S.InOwn() then return S.ShowPage(S.Filing()), "Flow's own window" end   -- (26.52.78: in a fight)
    if subCanvas[S.COG_PAGE] and subCategory[S.COG_PAGE] then
        return S.ShowSub(S.COG_PAGE), "On their windows"
    end
    if canvas then return S.ShowPage(S.Filing()), "the main page" end
    return nil, "none"
end
-- fight: stands in for the game's lockdown (the self-tests).
function S:OpenFor(window, fight)
    local h = S.HOMES[window]
    local rec = { window = window, title = h and h.title or tostring(window), at = time() }
    ns.db.settings = ns.db.settings or {}
    ns.db.settings.cogLast = rec
    if fight == nil then fight = InCombatLockdown() end
    rec.fight = fight and true or nil   -- (26.51.47: opened in a fight too; said in the diagnostics)
    S.lastOpen = nil
    if not self:Open(S.COG_PAGE, fight and true or false) then
        rec.shown = "nothing: this client has no add-on options page"
        ns:Print("this client has no add-on options page")
        return false
    end
    local lo = S.lastOpen or {}
    rec.asked, rec.how, rec.sub, rec.ok = S.COG_PAGE, lo.how, lo.sub, lo.ok
    rec.id = lo.id ~= nil and tostring(lo.id) or nil
    local page, name = S.CogPage()
    rec.shown = name
    local top = page and page.homeTop and page.homeTop[window]
    rec.top = top
    if not top then rec.shown = name .. ", which has no part for it" return false end
    rec.glow = S.Glow(page, window)
    S.ScrollPageTo(page, top, rec)
    return true
end
-- (Diagnostics, "--- settings cog") the last cog or "All ... settings" row clicked: what it asked the game for
-- and what showed; and what this client has to open a sub-page with.
function S.CogLines()
    local out = {}
    local function has(t, k) return (type(t) == "table" and t[k]) and "yes" or "no" end
    out[#out + 1] = string.format("this client: Settings.OpenToCategory %s, RegisterCanvasLayoutSubcategory %s; sub-page %q registered %s",
        has(Settings, "OpenToCategory"), has(Settings, "RegisterCanvasLayoutSubcategory"), S.COG_PAGE,
        subCategory[S.COG_PAGE] and "yes" or "no")
    local r = ns.db and ns.db.settings and ns.db.settings.cogLast
    if type(r) ~= "table" then
        out[#out + 1] = "no cog clicked yet"
        return out
    end
    out[#out + 1] = string.format("last: %s (%s) at %s: asked %s (as a sub-page %s, by %s, id %s, opened %s); shown: %s",
        tostring(r.title), tostring(r.window), r.at and date("%Y-%m-%d %H:%M", r.at) or "?", tostring(r.asked),
        r.sub and "yes" or "no", tostring(r.how), tostring(r.id), r.ok and "yes" or "no", tostring(r.shown)) .. (r.fight and "; in a fight" or "")
    if r.top then
        out[#out + 1] = string.format("  its part at y %d: scroll wanted %d, got %d of range %d after %d tries; glow %s",
            r.top, r.want or -1, r.scrolled or -1, r.range or -1, r.tries or 0, r.glow and "on" or "off")
    end
    return out
end

-- (Tests) the page's rows: Flow options and suggested WoW settings.
function S:Checks()
    return frame and frame.checks or {}
end
function S:Choices()
    return frame and frame.choices or {}
end
function S:Sliders()
    return frame and frame.sliders or {}
end
-- (Tests) the page's headings, top to bottom.
function S:Headings()
    return frame and frame.headings or {}
end
-- (Tests) the rows the search can see, in page order.
function S:SearchRows()
    return frame and frame.searchRows or {}
end

ns:OnLoad(function(saved)
    saved.settings = saved.settings or {}
    pcall(register)
end)

-- (First run: the key is picked in Flow Buttons' guide, when the target button first
-- appears: ButtonsView.lua, 0.35.557. The page that used to open here never did:
-- Setup.lua marked it asked on every install.)

ns.commands.settings = function(arg)
    local at = (arg or ""):lower():match("%S+")   -- (a sub-page's id: "suggest", or a topic's key)
    if not S:Open(at) then ns:Print("this client has no add-on options page") end
end
ns.commands.key = function(arg)
    if (arg or ""):lower():match("^%s*test") then ns.cast:Test() else ns.commands.settings() end
end
ns:Register("help", "settings", { order = 5, title = "Settings", lines = {
    "/flow settings (or Game Menu > Options > AddOns > Flow) - cast key, Flow options, suggested WoW settings",
    "/flow key test - check the cast key",
    "/flow zoom on|off - max camera zoom",
} })

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "settings", { label = "Settings", title = "Flow Settings", order = 10,   -- (26.51.47: opens in a fight too)
    tip = ns.menu.WINDOW_TIPS.Settings, open = function() ns.commands.settings() end })
