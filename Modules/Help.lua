-- /flow help (also plain /flow). Topics are registered, so new features add
-- their own help without touching this file:
--   ns:Register("help", key, { order = n, title = "...", lines = { "...", ... } })

local _, ns = ...

local topics = {
    { "basics", 10, "Basics", {
        "|cffffd200Tab|r in the chat line finishes the word you've begun, or lists what can follow: try /flow plates, a space and Tab.",
        "Hold |cffffd200Ctrl|r and drag any Flow element to move it (as in Questie).",
        "/flow keys - the keys that cast a spell directly, not from a bar (the game's Key Bindings window doesn't list those)",
        "/flow api - what this game client lets addons see",
    } },
    { "rotation", 20, "Rotation (icon + glowing action button)", {
        "Green = attack, light blue = buff, gold = heal, fast gold pulse = heal now.",
        "Click the icon or press your Flow key to cast it (set the key in /flow settings).",
        "Beside the icon: what Ctrl, Shift and Alt + your key cast (your second attack, your heal, your healthstone or the spell that holds your target). Hold one: its small icon is ringed green.",
        "In combat all four keep what they had at the pull; the one Flow advises pulses gold. Advice on none of them shows in the icon's corner (bar:).",
        "/flow rot guide - your rotation in plain words; /flow rot why - why each spell is or isn't suggested",
        "/flow rot on, off, unlock, lock, stats, known or reset",
    } },
    { "advice", 30, "Advice (round spyglass button with a count)", {
        "Hover for a quick list; click to open it. Rows with an arrow route you there. /flow advice prints it.",
    } },
    { "nav", 40, "Arrow", {
        "Plans your whole trip: objectives, turn-ins (after their objectives), quests to accept,",
        "trainers, and fishing/gathering when it is on the way. Click for the full plan.",
        "Left-click: details. Right-click: next goal. Learns trails as you walk.",
        "Right-click a step anywhere and point at Skip this step: until cleared, for 30 minutes or for 2 levels (then it comes back by itself). To clear a skip, click the step at the end of the Flow Router's list; /flow nav unskip clears all of them, /flow nav skipped lists them.",
        "World map: numbered checkpoints with levels \"3 [9]\", quest pickups \"!2\". Hover to preview",
        "  (yellow), click to choose. Advice list rows with an arrow do the same. /flow map on|off",
        "Right-click a quest, a step or a dungeon anywhere: Only this quest (it's your whole route until it's done; x back, under the Flow Tracker, brings yours back), or Do this first (the rest stays after it; the ^ in the Flow Router does that too). With a custom route on, it says Add to my custom route.",
        "Open in Flow Quest Log (a quest step's card): hold Ctrl to open WoW's own quest log on the quest's full text.",
        "Waypoint: Ctrl- or Alt-click the world map, or /flow way <x> <y> [note]; /flow way clear",
        "/flow nav include all, none, or <kind> on / off - what the route includes (the route menu's ticks); /flow nav quests, optimal and complete still work",
        "/flow nav professions on|off - trainer and skill-up steps; /flow nav why - what the route is made of",
        "/flow training - the spells waiting at your class trainer: each trainer weighed, the way there and back, and whether it's worth a trip",
        "/flow reagents - what each of your spells takes at the rank you have (Rebirth's seed), and what you carry of it",
        "/flow prof plan - how Flow plans to raise your professions (what to make, materials, where from)",
        "/flow test [name | all] - run Flow's self-tests: what this version has left, those with a name, or all again (a developer install also runs some at each /reload)",
        "/flow copy - what Flow said in chat lately, in a box you can copy from (web addresses too)",
        "/flow nav distance - the shortest path; /flow auto on - Auto, and Flow chooses the zones and quests; hover a quest step for its XP",
        "/flow nav steps 1|3|5|10|all - how many of your next steps the map and Flow Tracker show (also in the arrow menu)",
        "Map: the square button above the game's quest log button opens and closes Flow's route list (one or the other, or neither)",
        "/flow nav frame full or ring - the minimap frame's look (with \"Minimap frame\" on)",
        "/flow nav on|off|learn|forget",
    } },
    { "quests", 50, "Quests", {
        "Nameplate marks, with your count: what to kill, loot, talk to or use; the (o) beside it: for the step you're on. On the game's own nameplates skull = kill, diamond = loot, star = talk.",
        "/flow quest (plates turns nameplates on), /flow missed - quests you skipped",
    } },
    { "gear", 60, "Gear", {
        "Tooltips: score per role and +/- vs what each item would replace (or your role's set).",
        "/flow gear sets | set <role> <set name> | save <role> | offspec | on|off",
        "/flow spec - levelling spec advice; /flow spec dps, heal, tank or auto (druids and shamans: caster too)",
        "Bags: green arrow = equip now, spec icons = better for another role, gold coin = sell, AH, DE,",
        "  quest ! = needed for a quest, profession icon = crafting material. Tooltips say why. /flow bags on|off",
        "  4 free slots or fewer: an amber x = worth 10 silver or less, it could go; in a box = drop it first. /flow bagroom",
        "Vendors: Flow lists what to sell; sells 12 at a time on click, buy back any (it learns). /flow sell",
    } },
    { "learning", 70, "Learning from your fights", {
        "/flow fights - best vs worst fights per fight type",
        "/flow log auto - write the combat log file every session, for Claude's reports",
    } },
}
for _, t in ipairs(topics) do
    ns:Register("help", t[1], { order = t[2], title = t[3], lines = t[4] })
end

-- Pure: the part of a line the chat window would garble, or nil. A "|" before c, r, h, t, n, T, A, K or H
-- starts one of the game's codes (a colour, its end, a link, a picture, a line break), so
-- "/flow spec dps|heal|tank" lost letters on screen. What's left once the real codes are taken out
-- (a colour with its |r, a |T picture, a |A one, a |H link, a doubled ||) is a pipe meant as "or":
-- write those with a comma, "/" or "or". (A |n line break counts too: a help line is one line.)
function ns.HelpGarbled(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("||", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1")
    local n = 1
    while n > 0 do s, n = s:gsub("|c%x%x%x%x%x%x%x%x(.-)|r", "%1") end
    local at = s:find("|[crhtnTAKH]")
    if not at then return nil end
    return s:sub(math.max(1, at - 8), at + 8)
end

local function version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ns.name, "Version") or "?"
end
ns.Version = version

-- (26.51.1) Versions are year.week.patch from 2026-12-20 (26.51.1 came after 0.35.1053). Nothing in Flow
-- orders versions yet (every "once a version" check asks only whether it changed), but anything that ever
-- asks "is this one newer" must go through here: number by number, never as text ("0.35.1053" > "26.51.1"
-- as text, and "26.51.10" < "26.51.9"). A missing part counts as 0; a word ("?", "dev") reads as nothing.
function ns.VersionParts(v)
    local parts = {}
    for n in tostring(v or ""):gmatch("%d+") do parts[#parts + 1] = tonumber(n) end
    return parts
end
-- Is version a later than version b? Unknown on either side (no numbers at all): not later.
function ns.VersionAfter(a, b)
    local x, y = ns.VersionParts(a), ns.VersionParts(b)
    if #x == 0 or #y == 0 then return false end
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end

ns.commands.help = function()
    local list = {}
    for _, t in ns:Each("help") do list[#list + 1] = t end
    table.sort(list, function(a, b) return (a.order or 100) < (b.order or 100) end)
    ns:Print("v" .. version() .. " help")
    for _, t in ipairs(list) do
        print("|cffffd200" .. t.title .. "|r")
        for _, l in ipairs(t.lines) do print("   " .. l) end
    end
end

-- The three words Flow uses for places (docs/ARCHITECTURE.md, "Words").
ns:Register("help", "words", { order = 4, title = "Steps, objectives, waypoints", lines = {
    "A step: one place on your route where you do one thing (an objective, a turn-in, a quest to pick up, a trainer, a vendor).",
    "An objective: one line of a quest, as the game writes it (\"0/7 Plainstrider Beak\"). Each unfinished one is a step.",
    "A waypoint: a spot you set yourself (Ctrl + click the map, /flow way). The arrow goes there first; it's not part of the route.",
} })

-- Commands a player may want that no other topic names (0.35.957: an index of every
-- command against this text found 46 of them unlisted). One line a subject; what each
-- does is in docs/FEATURES.md. Printouts for a report (/flow problems, /flow perf and
-- the like) stay out: they're in the README's Commands.
ns:Register("help", "more", { order = 95, title = "More commands", lines = {
    "Buttons: /flow jobs (edit them; swap 2 3, default), /flow action on|off, /flow buffkey2 <key>, /flow newspell on|off, /flow sheen on|off, /flow healthfade on|off",
    "Route: /flow zones, /flow where, /flow hearth on|off, /flow nearfirst on|off, /flow hop on|off, /flow mob <npc id>, /flow way repair|vendor|flight|inn|bank|auction|mail",
    "Map: /flow paths on, off, clean or tidy, /flow cleanmap on|off|defaults, /flow nodes seen <yards>",
    "Quests: /flow accept route|all|off, /flow turnin on|off (hold Ctrl as you click an NPC to do the whole visit yourself), /flow leftovers, /flow questshare on|off",
    "Dungeons: /flow dungeons [name|leave|back|off], /flow dungeon",
    "Bags: /flow find <part of a name>, /flow loot nojunk|junk, /flow lootroom on|off, /flow vendortalk on|off, /flow bagborders on|off, /flow keepsets, /flow gather <profession> sell|keep",
    "Gold: /flow gold (a plan, and what makes you the most an hour), /flow ah (watch <item>, scan), /flow market, /flow posts, /flow pricing (what it has learned to ask), /flow buylog (what Flow did buying at the auction house), /flow book <item>, /flow farming, /flow money on|off",
    "Fights: /flow threat on|off (config to see each bar, bar or badge, solo on|off), /flow combo on|off, /flow invites on|off",
    "Flow Cast Bar, your casts and when your next press already counts: /flow castbar on, off or reset",
    "Flow HUD, one window for your buttons, cooldowns, buffs, cast bar, unit frames and nameplates: /flow hud, and a tab's name after it",
    "Flow's own slim nameplates: /flow plates on|off, /flow plates everyone or enemies (whose), /flow plates config (Flow HUD at Nameplates), /flow plates numbers none, target or all",
    "Flow Unit Frames: /flow frames (Flow HUD at Unit frames: a sample of each, and every choice), /flow frames on|off",
    "Screen: /flow screen fix, /flow reveal all or reset, /flow errorband on|off, /flow bonus on|off",
    "Professions: /flow professions (the same as /flow prof), /flow professions remind",
    "Professions mode (your route is only your professions, no quests, until you stop it): /flow prof focus fishing (or several, or all), /flow prof focus buy, /flow prof focus off",
    "Found a problem, or have an idea? File it at github.com/Perpetuator-LLC/flow-wow/issues: /flow feedback makes the text to paste, /flow report adds Flow's own checks.",
} })
