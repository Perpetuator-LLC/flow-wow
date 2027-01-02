-- Where each Flow setting lives (0.35.1019; 26.53.210: on the thing itself).
--
-- "I would actually prefer that almost all of our options are on the elements where they impact the thing. The only
-- ones that should show up in the main options are the globals. ... Everything else should be right-click what you see
-- and edit it." So a tick is in the menu of what it's about, and Flow's page in the game's Options keeps what
-- touches many things, or nothing you could click.
--
-- S.HOMES: the things with settings of their own, each with how you get to its menu (Settings.lua says what each
--   field is). One more, from any file: ns.settings.HOMES.mine = { title = , order = , where = , rows = }.
-- home(): a tick's place by the start of its words, and the section of that menu it stands in (none: the first,
--   with the everyday ones). A tick that says so itself (`window`, `under`) needs no line here.
-- general(): why a tick stays on the page. shows(): one that is on the page too, under "Show".
-- The settings self-tests fail on a tick with neither a home nor a reason. Only the first match counts, so a longer
-- prefix goes before a shorter one.

local _, ns = ...
local S = ns.settings

local COG = "right-click its title bar, or the cog on it"
-- The tabs of Flow HUD (26.53.226). `rows` are what the search finds there; the tabs draw their own (EditPanes.lua). A line
-- that stands for an added tick in other words names it: [the line's key] = the tick's label (false: not a setting, left out).
S.HUD_SAME = {
    unitframes = { frames = "Flow Unit Frames", lock = "Lock Flow Unit Frames", ["hide.units"] = "Hide the game's own player and target frames",
        ["hide.group"] = "Hide the game's own party and raid frames" },
    plates = { casting = false, use = "Flow's own slim nameplates", threat = "Your threat on enemy nameplates", alone = "Show threat on your own too",
        badge = "A small threat badge instead of the bar", points = "Combo points on your target's nameplate" },
}
-- The unit frames' lines for all of them at once, whichever frame the tab is on.
local function framesAll()
    local PG = ns.framePage
    local was, out = PG.picked, {}
    PG.picked = PG.ALL
    local ok, err = pcall(function()
        for _, d in ipairs(PG.Ticks()) do if d.key == "frames" then out[1] = { ticks = { d } } end end
        for _, row in ipairs(PG.Rows()) do out[#out + 1] = row end
    end)
    PG.picked = was
    if not ok then ns:Log("settings", "the unit frames' choices: " .. tostring(err)) end
    return out
end
local KEY_RULES, ALL_BUTTONS, WHEN = "Key rules", "All buttons", "When a button shows"
S.HOMES.buttons      = { title = "Flow Buttons", order = 10, hud = "buttons",
    parts = function(part)
        local job = ns:Get("buttonJob", part)
        return part == "keys" and KEY_RULES or part == "show" and WHEN or job and job.name or ALL_BUTTONS
    end,
    rows = function()
        local out = S.LineRows(ns.keyRules.Rows())
        table.insert(out, 1, { title = true, text = KEY_RULES })
        table.insert(out, 1, { title = true, text = S.HOMES.buttons.title })   -- (nothing stands outside a part)
        return out
    end,
    -- A job's settings stand under that job, on the tab of a button that has it.
    open = function(section, text)
        local V, B = ns.buttonsView, ns.buttons
        local at, job = section == KEY_RULES and "keys" or "all", nil
        if section == WHEN then at = math.min(tonumber(tostring(text):match("%d")) or 2, B.Count()) end
        for _, j in ipairs(B.Jobs()) do
            for b = 1, j.def.name == section and not job and B.Count() or 0 do
                if B.Has(b, j.key) then at, job = b, j.key break end
            end
        end
        ns.editPanes.Show("buttons", at)
        if job then V.SetOptions(job) end
    end }
S.HOMES.cooldowns    = { title = "Flow Cooldowns", order = 11, hud = "cooldowns", rows = function() return ns.cooldowns.MenuRows() end }
S.HOMES.buffs        = { title = "Flow Buffs", order = 12, hud = "buffs", rows = function() return ns.buffStrip.MenuRows() end }
S.HOMES.castbar      = { title = "Flow Cast Bar", order = 15, hud = "castbar", rows = function() return ns.castBar.MenuRows() end }
S.HOMES.unitframes   = { title = "Flow Unit Frames", order = 13, hud = "unitframes",
    rows = function() return S.LineRows(framesAll(), S.HUD_SAME.unitframes) end }
S.HOMES.plates       = { title = "Flow's nameplates", order = 14, hud = "plates",
    rows = function() return S.LineRows(ns.plateThreat.sample.Rows(), S.HUD_SAME.plates) end }

S.HOMES.arrow        = { title = "The arrow", order = 20, where = "right-click it",
    rows = function() return ns.nav.ArrowRows() end }
-- How the route is planned: nothing on the screen is the route, so it's in the menu every part of it opens.
S.HOMES.route        = { title = "Your route", order = 25, where = "right-click the arrow or the Flow Tracker", whole = true,
    sections = { ["Order"] = true, ["Route"] = true, [ns.menu.PLANNER] = true, ["Professions"] = true, ["Quests"] = true, ["Party"] = true },
    rows = function() return ns.menu:RouteItems() end }
S.HOMES.tracker      = { title = "Flow Tracker", order = 30, where = "right-click its title",
    rows = function() return ns.routeTracker.OwnRows() end }
-- (The Flow Router's cog opens the map's.)
S.HOMES.map          = { title = "The world map", bar = "Flow Router", order = 40, where = "right-click the Flow button on the world map",
    rows = function() return ns.mapButton.AllRows() end }
S.HOMES.minimap      = { title = "The minimap", order = 42, where = "right-click the Flow button on the world map, Minimap",
    rows = function() return ns.minimapFrame.MenuRows(ns.db.nav) end }
S.HOMES.infobar      = { title = "Flow Top Bar", order = 50, where = "right-click it",
    rows = function() return ns.infoBar.BarRows() end }
S.HOMES.improvements = { title = "Flow Improvements", order = 60, where = "right-click the ! button",
    rows = function() return ns.advisor.OwnRows() end }
S.HOMES.look         = { title = "Flow Look", order = 65, where = "right-click its eye, or its window's title bar",
    rows = function() return ns.look.MenuItems(ns.db.look) end }
S.HOMES.banker       = { title = "Flow Banker", order = 70, where = COG }          -- your bags and the bank
S.HOMES.seller       = { title = "Flow Seller", order = 75, where = COG }
S.HOMES.auctions     = { title = "Flow Auctions", order = 80, where = COG }
S.HOMES.dungeonmap   = { title = "Flow Dungeon Map", order = 85, where = COG }
S.HOMES.questlog     = { title = "Flow Quest Log", order = 90, where = COG }
S.HOMES.questwindow  = { title = "Flow's bar on the quest window", bar = "Flow", order = 92, where = "right-click it, or the cog on it" }
S.HOMES.spells       = { title = "Flow Spells", order = 94, where = COG }
S.HOMES.professions  = { title = "Flow Professions", order = 95, where = COG }
S.HOMES.clickcasting = { title = "Flow Click Casting", order = 96, where = COG }

local function home(key, under, prefixes)
    for _, p in ipairs(prefixes) do
        S.HOME_OF[#S.HOME_OF + 1] = { p, key }
        if under then S.UNDER_OF[#S.UNDER_OF + 1] = { p, under } end
    end
end
local function general(why, prefixes) for _, p in ipairs(prefixes) do S.GENERAL_OF[#S.GENERAL_OF + 1] = { p, why } end end
local function shows(labels) for _, l in ipairs(labels) do S.SHOWS[l] = true end end

-- The buttons and the cast key's look.
home("buttons", nil, { "Self button", "Button 1's Shift", "Button ", "Dock the self button", "Hold Ctrl",
    "A job is on one button", "Click the icons beside", "Sparks on the fight spell",
    "Keep my fight presses", "Fight spells in priority order", "Show the modifier's spell", "Show what a spell is waiting",
    "A glint round" })
home("castbar", nil, { "Flow Cast Bar" })
home("unitframes", nil, { "Flow Unit Frames", "Hide the game's own player and target", "Hide the game's own party and raid", "Lock Flow Unit Frames" })
home("plates", nil, { "Flow's own slim nameplates", "Combo points on your target's", "Your threat on enemy", "Show threat on your own", "A small threat badge" })

-- The arrow.
home("arrow", nil, { "Arrow colour by distance" })
home("arrow", "Its text", { "The arrow's text always", "A dark band behind the arrow's" })
home("arrow", "Profession arrow", { "Faint profession arrow", "Profession arrow beside" })
home("arrow", "More", { "Alignment lines while you move", "The game's own marker on your", "In a dungeon, a panel in the arrow's" })

-- Your route: the Flow menu, Planner (Menu.PlanItems).
home("route", nil, { "Arrow follows paths", "Finish each zone before leaving it", "Hearthstone suggestions" })   -- (Order and Route have these)
home("route", "In one place", { "Do everything in an area", "Pick up quests done", "Plan a visit to each group", "Lead me from group to group",
    "Lead me to spread-out quests" })
home("route", "Which quests first", { "Hold hard and elite quests", "Look ahead to the quests", "Start an escort before" })
home("route", "On the way", { "Offer a quicker way", "Take a quicker way", "Learn how long my trips", "Ring your next step's flight master",
    "Say when you're in a zone" })

home("route", "Party", { "Ask about a party's route" })   -- (the Flow menu, Party)

-- (26.53.297) What they're called in the Flow menu: the thing in a word or two, the rest in its tip.
local function short(list) for i = 1, #list, 2 do S.SHORT_OF[#S.SHORT_OF + 1] = { list[i], list[i + 1] } end end
short{ "The arrow's text always above", "Text above", "The arrow's text always below", "Text below", "A dark band behind the arrow's", "Dark band behind it",
    "Faint profession arrow", "Faint arrow", "Profession arrow beside", "Beside the main one",
    "Alignment lines while you move", "Alignment lines", "In a dungeon, a panel in the arrow's", "Panel in dungeons",
    "The game's own marker on your", "WoW's marker on your step" }
short{ "Hold hard and elite quests", "Hold hard quests while solo", "Start an escort before", "Escorts first", "Look ahead to the quests", "Look ahead past a hand-in",
    "Plan a visit to each group", "Visit each group of mobs", "Lead me to spread-out quests", "Spread-out quests too",
    "Pick up quests done", "Pick up quests done there first", "Do everything in an area", "Do an area together", "Lead me from group to group", "Lead me from group to group",
    "Ring your next step's flight master", "Ring the next flight master", "Offer a quicker way", "Offer a quicker way",
    "Take a quicker way", "Take it after 5 seconds", "Learn how long my trips", "Learn my travel times", "Say when you're in a zone", "Say when a zone isn't picked" }
-- The route's kinds of steps (registry "routeKind").
short{ "Get my XP bonuses", "XP bonuses", "Low-level quests", "Low-level quests", "Trainers", "Trainers", "Repair, selling", "Repair, selling",
    "Repeatable hand-ins", "Repeatable hand-ins", "The bank (", "Banking", "Ones to learn", "Ones to learn", "Add flights to the route", "Flights on the route",
    "Crossing to another continent", "Zeppelins and boats", "Battlegrounds", "Battlegrounds" }

-- Flow Tracker.
home("tracker", nil, { "Show Questie's tracker", "Show WoW's quest tracker", "An eye beside mobs", "Nearby herbs and ore above" })
home("tracker", "In a dungeon", { "In a dungeon, the Flow Tracker", "Say what's left before you leave" })

-- The world map (Flow Router lives on it) and the minimap.
home("map", nil, { "Show the route on the world map", "Flight masters on the world map", "World map: quest areas", "World map: one mark a zone",
    "Show the paths you've walked", "Clean trail on", "Draw the walked paths", "Zone info when hovering", "World map: your zone's info", "Clean map", "Your professions at the top" })
home("map", "The path", { "Path moves along" })
home("minimap", nil, { "Step areas on the minimap", "Profession nodes near you", "The minimap shows what your next step",
    "Dungeons button on the minimap", "Shift+right-click the minimap" })
home("minimap", "Markers on the frame", { "Minimap frame marker" })
home("minimap", "The frame", { "Minimap frame" })

-- Bars.
home("infobar", nil, { "Flow Top Bar", "Fold the game's bag buttons", "Hide the game's XP and reputation" })

-- Windows.
home("look", nil, { "Flow Look follows", "Flow Look targets", "The button with \"Out in the world\" does Flow Look" })
home("banker", nil, { "Gear set icons on your bags", "\"Keep set for\" ticks", "A clear quality border", "Library books" })
home("banker", "Your gear", { "Gear sets keep up", "Ask before wearing an upgrade" })
home("banker", "Making room", { "Offer to destroy a grey", "Fill every Waylaid Crate" })
home("seller", nil, { "Flow Seller: auto", "Flow Seller under", "Open a vendor's shop", "Buy what your route needs from a vendor" })
home("seller", "What may be sold", { "Sell a quest item you chose", "Sell what has no auction price", "Keep materials for Skinning",
    "Keep only your best", "Let go of quest items" })
home("auctions", nil, { "Look up what you sell again", "Learn what to ask from your own sales", "Make money at the auction house", "Alt + click an item",
    "Flow Trader:", "Buy what my route needs" })
home("dungeonmap", nil, { "Drop chances on Flow Dungeon Map", "Show a boss's drops", "Boss drops:" })
home("questlog", nil, { "Say which quests you could drop", "Say when quests in your log", "Share quests with your party", "Accept everything my party" })
home("questwindow", nil, { "Turn in finished quests", "Accept Flow's route quests", "Accept every quest", "Wait for me before starting an escort",
    "Pick the only line" })
home("spells", nil, { "New spells: offer", "Upgrade spell ranks", "Put a form's new spells" })
home("professions", nil, { "Profession reminders" })
home("clickcasting", nil, { "Keep click-cast macros", "What your clicks cast" })

-- What you can't right-click while it's off: on the page too, beside the arrow, the tracker and the button (registry "window").
shows({ "Cooldowns", "Flow Cast Bar", "List my buffs and their time left", "Flow Unit Frames", "Flow's own slim nameplates", "Flow Top Bar", "Flow Improvements: the ! button and its list in chat", "Show the route on the world map", "Minimap frame",
    "Dungeons button on the minimap", "Gear set icons on your bags", "Flow Seller under the vendor window" })

-- What stays on the page, and why.
general("every tooltip of the game's, wherever it opens", { "Short item tooltips", "How many you have", "How you got an item",
    "Where an item comes from", "Recipes that use it", "Your buffs on a player's tooltip" })
general("on the game's own windows or chat, where Flow has nothing to right-click", { "Roll hints", "A Copy button on the chat", "Clickable web addresses",
    "Keep what you typed", "Your whispers back", "Flow buttons on WoW's windows", "Search box on the macro", "A dark band behind the game's red" })
general("every Flow window and the whole game", { "Flow's menus open in a fight", "Restart WoW's sound", "Ease off in raids" })
