-- Where each Flow setting lives (0.35.1019): "Ideally each window has its own settings, reachable from that
-- window (Flow Tracker's on the Tracker, the arrow's on the arrow). Flow Settings should keep only
-- far-reaching things that don't belong on any one window."
--
-- S.HOMES: the windows that hold settings, with the title their part of Flow Settings goes by.
-- S.HOME_OF: a tick's window by the start of its words, for ticks added without `window = ...` (a tick
-- that names its window itself needs no line here). S.GENERAL_OF: why a tick stays in Flow Settings.
-- The settings self-test fails on a tick that has neither: give it a window here (or `window =` on its
-- AddCheck), or a reason. Only the first match counts, so a longer prefix goes before a shorter one.

local _, ns = ...
local S = ns.settings

S.HOMES.buttons      = { title = "Flow Buttons", order = 10 }
S.HOMES.arrow        = { title = "The arrow", order = 20 }
S.HOMES.tracker      = { title = "Flow Tracker", order = 30 }
S.HOMES.map          = { title = "Flow Router", order = 40 }          -- the world map and the minimap
S.HOMES.infobar      = { title = "Flow Top Bar", order = 50 }
S.HOMES.unitframes   = { title = "Flow Unit Frames", order = 55 }
S.HOMES.buffs        = { title = "Flow Buffs", order = 58 }
S.HOMES.cooldowns    = { title = "Flow Cooldowns", order = 59 }
S.HOMES.improvements = { title = "Flow Improvements", order = 60 }
S.HOMES.look         = { title = "Flow Look", order = 65 }
S.HOMES.banker       = { title = "Flow Banker", order = 70 }          -- your bags and the bank
S.HOMES.seller       = { title = "Flow Seller", order = 75 }
S.HOMES.auctions     = { title = "Flow Auctions", order = 80 }
S.HOMES.dungeonmap   = { title = "Flow Dungeon Map", order = 85 }
S.HOMES.questlog     = { title = "Flow Quest Log", order = 90 }

local function home(prefix, key) S.HOME_OF[#S.HOME_OF + 1] = { prefix, key } end
local function general(prefix, why) S.GENERAL_OF[#S.GENERAL_OF + 1] = { prefix, why } end

-- The buttons and the cast key's look.
for _, p in ipairs({ "Self button", "Button 1's Shift", "Button ", "Dock the self button", "Hold Ctrl",
    "A job is on one button", "Click the icons beside", "Sparks on the fight spell",
    "Keep my fight presses", "Fight spells in priority order", "Show the modifier's spell", "Show what a spell is waiting",
    "A glint round", "Alignment lines while you move" }) do home(p, "buttons") end
-- The arrow.
for _, p in ipairs({ "Faint profession arrow", "Profession arrow beside", "The arrow's text always" }) do home(p, "arrow") end
-- Flow Tracker.
home("Show Questie's tracker", "tracker"); home("Show WoW's quest tracker", "tracker")
-- The world map and the minimap (Flow Router lives on the world map).
for _, p in ipairs({ "Dungeons button on the world map", "Dungeons button on the minimap", "Flight masters on the world map",
    "World map:", "Show the paths you've walked", "Draw the walked paths", "Zone info when hovering", "Clean map",
    "Minimap frame", "Shift+right-click the minimap", "The minimap shows what your next step" }) do home(p, "map") end
-- Bars.
for _, p in ipairs({ "Flow Top Bar", "Fold the game's bag buttons", "Hide the game's XP and reputation" }) do home(p, "infobar") end
for _, p in ipairs({ "Flow Unit Frames", "Hide the game's own player and target", "Hide the game's own party and raid", "Lock Flow Unit Frames" }) do home(p, "unitframes") end
home("List my buffs", "buffs")
-- Windows.
for _, p in ipairs({ "Flow Look watches", "Flow Look targets", "The button with \"Out in the world\" does Flow Look" }) do home(p, "look") end
for _, p in ipairs({ "Gear set icons on your bags", "\"Keep set for\" ticks", "A clear quality border" }) do home(p, "banker") end
for _, p in ipairs({ "Flow Seller under", "Open a vendor's shop", "Sell a quest item you chose", "Sell what has no auction price",
    "Keep materials for Skinning" }) do home(p, "seller") end
for _, p in ipairs({ "Look up what you sell again", "Learn what to ask from your own sales", "Make money at the auction house", "Alt + click an item",
    "Flow Trader:", "Buy what my route needs" }) do home(p, "auctions") end
for _, p in ipairs({ "Drop chances on Flow Dungeon Map", "Show a boss's drops", "Boss drops:" }) do home(p, "dungeonmap") end
home("Say which quests you could drop", "questlog")

-- What stays in Flow Settings, and why.
local KEY = "what your keys cast: every button and the Flow key follow it"
for _, p in ipairs({ "The Flow key", "Fishing on the self button", "After a fight:", "Sit by a campfire", "Buff and heal a friendly",
    "Offer Find Herbs", "Start auto attack", "With several enemies", "In a form", "The key follows your form",
    "Flow's key keeps", "Heals and potions on", "Hide before eating", "Put a form's new spells", "What your clicks cast",
    "A first rotation for your class" }) do general(p, KEY) end
local ROUTE = "how the route is planned: the arrow, Flow Tracker, the map and Flow Router all follow it"
for _, p in ipairs({ "Lead me from group to group", "Do everything in an area", "Offer a quicker way", "Take a quicker way",
    "Start an escort", "Learn how long my trips", "Finish each zone before leaving it", "Pick up quests done",
    "Plan a visit to each group", "Ring your next step's flight master", "Say when you're in a zone",
    "Hold hard and elite quests", "Accept everything my party", "Pick the only line" }) do general(p, ROUTE) end
local ITEMS = "every item tooltip and every bag, not one window"
for _, p in ipairs({ "Short item tooltips", "How many you have", "How you got an item", "Where an item comes from", "Recipes that use it",
    "Offer to destroy a grey", "Roll hints", "Gear sets keep up", "Your buffs on a player's tooltip",
    "Fill every Waylaid Crate", "Ask before wearing an upgrade" }) do general(p, ITEMS) end
local GAME = "on the game's own windows, chat or nameplates"
for _, p in ipairs({ "A Copy button on the chat", "Clickable web addresses", "Keep what you typed", "Your whispers back",
    "Flow buttons on WoW's windows", "Search box on the macro", "A dark band behind the game's red",
    "Flow's own slim nameplates", "Combo points on your target's", "Your threat on enemy", "Show threat on your own", "A small threat badge", "Keep click-cast macros",
    "Wait for me before starting an escort" }) do general(p, GAME) end
local ALL = "every Flow window and the whole game"
for _, p in ipairs({ "Flow's menus open in a fight", "Restart WoW's sound", "Ease off in raids" }) do general(p, ALL) end
