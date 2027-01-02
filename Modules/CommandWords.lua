-------------------------------------------------------------------------------
-- What can follow each /flow command, for Tab in the chat line (26.53.163). How an entry is written: TabComplete.lua.
--
-- Read from each command's own code. These are the commands there were when this came; a new command registers its
-- words beside itself, in its own file. {} takes nothing more. Words that come from a table of Flow's (the route's kinds,
-- your professions, the top bar's items) are asked for there, so they can't fall behind.
-------------------------------------------------------------------------------

local _, ns = ...

local function words(cmd, spec) ns:Register("commandWords", cmd, spec) end
local ON, OFF = { "on" }, { "off" }
local ONOFF = { ON, OFF }
local function free(what, after) return { free = what, after = after } end
local function pluck(list, field)
    local out = {}
    for _, e in ipairs(list or {}) do out[#out + 1] = e[field] end
    return out
end
local ITEM = "<item: shift-click it, or its name>"
local KEY = "<a key, like F6>"

-- These only say something, or open or close one window.
for _, cmd in ipairs({ "bagroom", "batch", "bind", "boons", "buylog", "carekeys", "classquests", "clickcasting", "clicking",
    "comingback", "cooldowns", "copy", "cultivation", "drops", "dump", "dungeon", "dungeonleft", "dungeonlevels",
    "dungeonquests", "dungeontracker", "facts", "feedback", "fornow", "forms", "gold", "height", "held", "help", "hideeat",
    "inv", "inventory", "keys", "ladder", "leftovers", "mail", "materials", "menusections", "missed", "powerbar", "priceexp",
    "pricing", "questbags", "questicons", "questitems", "questlevels", "reagents", "rep", "repeatables", "report", "rides",
    "setsicons", "setup", "skills", "speed", "spots", "stops", "tidy", "training", "transit", "under", "upgrades", "where",
    "audioreset" }) do words(cmd, {}) end

-- On or off, and nothing else.
for _, cmd in ipairs({ "advice", "areas", "bagborders", "bags", "combo", "errorband", "escorts", "gamepin", "healthfade",
    "hearth", "hop", "invites", "lootroom", "money", "nearfirst", "onechoice", "overlap", "sheen", "tracking", "turnin",
    "vendortalk", "zoom" }) do words(cmd, ONOFF) end

---------------------------------------------------------------- Your buttons and what to press
words("rot", { { "guide", "your rotation in plain words" }, { "why", "why each spell is or isn't suggested" }, ON, OFF,
    { "lock", "hidden with nothing to press" }, { "unlock", "always shown" }, { "stats" }, { "known" }, { "debug" }, { "reset" } })
words("action", { ON, OFF, { "loot", "the key loots your kills", next = ONOFF } })
words("jobs", { { "keys" }, { "default" }, { "swap", next = free("<button>", free("<the other button>")) },
    { "shared", next = ONOFF }, { "print" }, { "setup", quiet = true }, { "edit", quiet = true },
    list = function()
        local out = {}
        for _, j in ipairs(ns.buttons.Jobs()) do out[#out + 1] = { j.key:lower(), next = free("<button number>", ONOFF) } end
        return out
    end,
    free = "<how many buttons, 1-4>" })
local BUFFKEY = { { "off", "no key" }, free = KEY }
local BUFFBUTTON = { ON, OFF, { "why", "why it shows what it shows", next = { { "quick" } } } }
words("buffbutton", BUFFBUTTON); words("selfbutton", BUFFBUTTON)
words("buffkey", BUFFKEY); words("selfkey", BUFFKEY)
words("buffkey2", BUFFKEY); words("selfkey2", BUFFKEY)
words("key", { { "test" } })
words("ranks", { { "fix" } })
words("seal", { { "righteousness" }, { "crusader" }, { "command" }, { "justice" }, { "light" }, { "wisdom" }, { "fury" }, { "auto" } })
words("blessing", { { "might" }, { "wisdom" }, { "kings" }, { "salvation" }, { "light" }, { "sanctuary" }, { "auto" } })
words("newspell", { ON, OFF, { "reset" } })
words("autoplace", { { "forget" } })
words("clicks", { { "macros", "make your click macros" } })
words("spec", { { "auto", "by your talents" }, list = function() return ns.roles.Mine() end })
words("talents", { { "dump" } })
words("adapt", { { "reset" } })
words("audit", { { "reset" }, { "shots", next = ONOFF } })
words("mark", free("<a note>"))

---------------------------------------------------------------- Fights and groups
words("plates", { { "on", "Flow's own nameplates" }, { "off", "the game's" }, { "everyone", "on every nameplate" }, { "enemies", "on enemies only" }, { "config", "sizes and looks to choose" },
    { "numbers", "what the numbers show", next = { { "none" }, { "target", "your target's" }, { "all", "every enemy's" } } },
    { "sample", quiet = true } })
words("threat", { ON, OFF, { "config", "sizes and looks to choose" }, { "bar" }, { "badge", "a small number at the side" },
    { "solo", "on your own too", next = ONOFF }, { "sample", quiet = true } })
local KIND = { list = function() return pluck(ns.unitFrames.KINDS, 1) end }
words("frames", { { "config" }, ON, OFF, { "reset" }, { "menu" }, { "lock" }, { "unlock" }, { "show", next = KIND }, { "hide", next = KIND },
    { "scale", next = free("<0.5-2>") }, { "text", next = { list = function() return ns.unitFrames.TEXT_MODES end } },
    { "game", "the game's own frames", next = { { "hide" }, { "show" } } }, { "sample", quiet = true } })
local METERS = { ON, OFF, { "run", "show this run" }, { "runs", "the runs kept" }, free = "<how many rows: 3, 5 or 10>" }
words("meters", METERS); words("meter", METERS)
words("deaths", { { "show" } })
words("fights", { { "report", "a line after each fight, on or off" }, { "reset", "forget every fight" } })
words("choices", { { "reset" } })
words("log", { ON, OFF, { "auto", "at every login" } })

---------------------------------------------------------------- The route, the arrow and the map
local function group() return ns.follow.Members() end
local FRIEND = "<someone in your group>"
local function dungeons() return ns.dungeons:AllNames() end
local KINDS = { { "all" }, { "none" }, list = function()
    local out = {}
    for _, k in ipairs(ns.nav.Kinds()) do out[#out + 1] = { k.key:lower(), next = ONOFF } end
    return out
end }
words("nav", { ON, OFF, { "why" }, { "include", next = KINDS }, { "sort", next = { list = function() return pluck(ns.xpValue:List(), "key") end } },
    { "steps", next = { { "area" }, { "all" }, free = "<how many>" } }, { "skipped" }, { "unskip" }, { "professions", next = ONOFF },
    { "profarrow", next = { ON, OFF, { "echo" } } }, { "arrow", next = { { "modern" }, { "3d" }, { "flat" } } },
    { "arrowcolor", next = { { "distance" }, { "route" } } }, { "frame", next = { { "full" }, { "ring" } } },
    { "markers", next = { { "dots" }, { "arrows" } } }, { "quests" }, { "optimal" }, { "complete" }, { "xp", next = ONOFF, quiet = true }, { "distance" },
    { "learn" }, { "forget" }, { "stops", quiet = true }, { "hidden", quiet = true }, { "unhide", quiet = true } })
local ZONE = { list = function() return pluck(ns.nav.ZoneChoicesNow(), "name") end, free = "<a zone>" }
words("zones", { { "all" }, { "none", "no zone ticked; with Auto on, Flow picks the zones" }, { "here", "only the one you're in" }, { "first", "finish each zone before leaving it" },
    { "on", next = ZONE }, { "off", next = ZONE } })
words("way", { { "clear" }, { "repair" }, { "vendor" }, { "flight" }, { "inn" }, { "bank" }, { "auction" }, { "mail" },
    list = group, free = "<x> <y> [note]" })
words("follow", { { "off" }, { "stop", quiet = true }, list = group, free = FRIEND })
words("party", { { "share" }, { "join" }, { "leave" }, { "quests", next = { { "mine" }, { "party" }, list = group, free = FRIEND } },
    { "follow", next = { { "off" }, list = group, free = FRIEND } }, { "mine", quiet = true }, { "help", quiet = true } })
words("focus", { { "clear", "no custom route" } })
words("auto", { ON, OFF, { "skip", "not this zone" } })
words("focusmode", { ON, OFF, { "skip" } })   -- (its older name)
words("planner", { { "why" } })
words("plan", { { "why" } })   -- (its older name)
words("tracker", { ON, OFF, { "flow", "unfolded" }, { "fold" }, { "dock", "under Questie's" }, { "undock" }, { "here" }, { "next" } })
words("look", { { "off", "put it away" }, { "stop", "look for nothing" }, { "key", next = free(KEY) }, free = "<a name to look for>" })
words("map", { ON, OFF, { "opacity", "how strong the path is", next = free("<10-100>") }, { "move", "the path moves", next = ONOFF } })
words("paths", { ON, OFF, { "clean" }, { "tidy" } })
words("cleanmap", { ON, OFF, { "defaults", "Questie's own" } })
words("nodes", { { "seen", "how near their rings open", next = free("<yards, 20-400>") } })
words("legs", { ON, OFF, { "forget" } })
words("gates", { { "forget" } })
words("crossings", { { "forget" } })
words("places", { { "share", "with every Flow player", next = { { "off", "stop sharing" } } }, { "unshare", quiet = true } })
words("mob", free("<npc id>"))
words("dungeons", { { "leave", "your usual route, the run kept" }, { "back", "to the dungeon route" }, { "off", "cancel the run" },
    list = function() return pluck(ns.dungeons:AtLevel(), "name") end, free = "<a dungeon>" })
local DUNGEON = { list = dungeons, free = "<a dungeon>" }
words("dungeonmap", { { "print" }, { "forget", next = DUNGEON }, list = dungeons, free = DUNGEON.free })
words("dungeonwindow", DUNGEON)

---------------------------------------------------------------- Quests
words("accept", { { "route", "those on your route" }, { "all" }, OFF, { "on", quiet = true } })
words("quest", { ON, OFF, { "plates", "turn nameplates on" } })
words("questlog", { { "left", "what's left behind" }, { "zones", "by zone" } })
words("questshare", { ON, OFF, { "all", "accept everything shared" }, { "fit", "only what fits you" } })
words("questline", free("<quest number>"))
words("questdata", free("<quest number>"))
words("findquest", free("<part of a quest's name>"))
words("journal", free("<how many>"))

---------------------------------------------------------------- Gear, bags, the bank and gold
local function roles(after)
    return { list = function()
        local out = {}
        for i, r in ipairs(ns.roles.Mine()) do out[i] = { r, next = after } end
        return out
    end }
end
words("gear", { ON, OFF, { "why" }, { "offspec", "keep gear for other roles, or not" }, { "sets" },
    { "set", next = roles(free("<the set's name>")) }, { "save", "what you wear", next = roles() }, { "forget", next = roles() } })
words("sets", { { "restore", next = free("<the set's name>") }, { "letgo", next = free("<the set's name>") } })
words("keepsets", { { "build" } })
words("roll", { { "window", "where the roll window comes up", next = { { "done" }, { "back", "the game's place" }, { "why" },
    { "hide", quiet = true }, { "reset", quiet = true } } }, free = "<shift-click an item>" })
words("find", free("<part of a name>"))
words("loot", { { "nojunk", "leave grey items" }, { "junk", "take them" }, { "on", quiet = true }, { "off", quiet = true } })
words("sell", { ON, OFF, { "forget", "your never-sell list" } })
words("banker", { { "show" }, { "bank" }, { "deposit" }, { "withdraw" }, { "prices" }, { "sell" }, ON, OFF })
words("goal", { { "list" }, { "add", next = free(ITEM .. " <how many>") }, { "remove", next = free(ITEM) }, { "clean" } })
words("ah", { { "watch", next = free(ITEM .. " [at most, like 2g]") }, { "unwatch", next = free(ITEM) }, { "scan", "read prices now" } })
words("auctions", { { "show" }, ON, OFF, { "forget", "what didn't sell" } })
words("trader", { { "show" }, { "share", "of your gold on one trade", next = free("<1-100>") },
    { "min", "the least it must gain", next = { { "vendor", next = free("<silver>") }, { "resale", next = free("<silver>") } } }, ON, OFF })
local EXP = "<the experiment's name>"
words("exp", { { "start", next = free("<name> | <what you expect>") },
    { "add", next = free(EXP, { { "test", next = free(ITEM .. " [at <price>]") }, { "control", next = free(ITEM .. " [at <price>]") } }) },
    { "price", next = free(EXP, free("<price>", free(ITEM))) }, { "watch", next = free(ITEM) }, { "unwatch", next = free(ITEM) },
    { "vendor" }, { "end", next = free(EXP) }, { "forget", next = free(EXP) } })
words("price", free(ITEM))
words("book", free(ITEM))
words("farming", free("<how many days>"))
words("market", free("<how many>"))
words("posts", free("<how many>"))
words("trades", { { "forget" } })

---------------------------------------------------------------- Professions
local PROFS = { { "all" }, { "buy", "what it needs, or not" }, { "off" }, { "stop", quiet = true } }
local PROF_NAMES = { again = true, list = function()
    local out = {}
    for _, n in ipairs(ns.api.PROFESSION_NAMES) do out[#out + 1] = n:lower() end
    return out
end }
PROFS.list = function()
    local out = {}
    for _, n in ipairs(PROF_NAMES.list()) do out[#out + 1] = { n, next = PROF_NAMES } end
    return out
end
local PROF = { { "plan", "how Flow raises them" }, { "focus", "only your professions", next = PROFS }, { "remind", "what to learn or train" } }
words("professions", PROF); words("prof", PROF)
words("profchoice", { list = function()
    local GATHER = { { "asgo", "as you go" }, { "off", "not now" }, { "plan" } }
    local CRAFT = { { "carry", "with what you carry" }, { "pace", "with your level" }, { "cap", "as high as it goes" }, { "off", "not now" },
        { "buy" }, { "nobuy" }, { "plan" } }
    local FISH = { { "zone", "enough for the zone you're in" }, { "pace", "with your level" }, { "cap", "as high as it goes" }, { "off", "not now" } }
    local out = {}
    for _, n in ipairs(ns.api.PROFESSION_NAMES) do
        out[#out + 1] = { n:lower(), next = not ns.profChoice.GATHER[n] and CRAFT or ns.craftAim.Has(n) and FISH or GATHER }
    end
    return out
end })
local SELLKEEP = { { "sell" }, { "keep" } }
words("gather", { { "mining", next = SELLKEEP }, { "herbalism", next = SELLKEEP }, { "skinning", next = SELLKEEP },
    { "for", "keep for one you don't have", next = { { "none" }, list = function()
        local out = {}
        for _, name in ipairs({ "Mining", "Herbalism", "Skinning" }) do
            for _, n in ipairs(ns.professions.CRAFTS_FOR[name] or {}) do out[#out + 1] = n:lower() end
        end
        return out
    end } } })
words("craftplan", { { "print" } })

---------------------------------------------------------------- Your screen, chat and settings
words("settings", { list = function()
    local out = {}
    for _, p in ipairs(ns.settings.SUBPAGES) do out[#out + 1] = { p.id, p.title } end
    return out
end })
words("export", { { "settings", "your ticks, as text to copy" }, { "dump" } })
words("import", { { "settings", "paste them" } })
words("edit", { { "done" }, { "back", "as it was" } })
words("screen", { { "fix", "put Flow's frames back" } })
words("reveal", { { "all", "everything now" }, { "reset", "one at a time again" } })
words("buffs", { ON, OFF, { "reset", "its first place" } })
words("bonus", { ON, OFF, { "say" } })
words("buttons", { ON, OFF, { "pull" }, { "pins" }, { "situations" } })
local ITEMS = { again = true, list = function() return ns.infoBar.Available(select(2, UnitClass("player"))) end }
local ONE = { list = ITEMS.list }
words("infobar", { ON, OFF, { "top" }, { "bottom" }, { "free" }, { "lock" }, { "unlock" }, { "labels" }, { "nolabels" }, { "reset" },
    { "font", next = free("<8-24>") }, { "opacity", next = free("<0-100>") }, { "add", next = ONE }, { "remove", next = ONE }, { "show", next = ITEMS },
    { "push", next = ONOFF }, { "minimap", next = { { "game" }, { "popup" } } } })
words("chat", { { "live", "Flow Chat without a reload", next = ONOFF }, { "stamps", "the time on each line", next = { { "short" }, { "long" }, OFF } },
    { "copy", "chat in a box to copy from", next = free("<how many lines>") } })
words("whispers", { { "replay", "back in chat after a reload", next = ONOFF } })
words("ask", { { "setup", "connect Claude" }, { "check", "reload for answers" }, { "connect", quiet = true }, { "reload", quiet = true },
    free = "<a message>" })

---------------------------------------------------------------- Reports and checks
words("api", { { "combatlog", next = { ON, OFF, { "auto" } } } })
words("dev", { ON, OFF, { "auto" } })
words("perf", { { "quick" }, { "deep", next = ONOFF }, { "reset" } })
words("problems", { { "clear", "start the list afresh" } })
words("share", { ON, OFF, { "logs", next = { ON, OFF, { "advanced" } } }, { "ask" }, { "reset", "a new install ID" } })
words("test", { { "all", "every one again" }, { "login", "after each login", next = ONOFF }, { "reload", "at the next reload" },
    free = "<words of a test's name>" })
