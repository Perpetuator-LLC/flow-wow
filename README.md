<p align="center"><img src="docs/flow-banner.svg" alt="Flow: World of Warcraft levelling companion" width="720"></p>

# Flow (unfettered) WoW Mod

> **Found a problem, or have an idea?** [Open a GitHub issue](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose):
> there's a short form for a **bug** and one for a **feature idea**. In game, `/flow feedback` makes the
> text to paste from a few lines you type, and `/flow report` adds Flow's version, your class and level
> and its own checks (never your name, realm or gold). Pull requests are welcome too: see
> [CONTRIBUTING.md](CONTRIBUTING.md).

A levelling companion addon for **World of Warcraft: Forever**. It suggests what to press, plans
your route, judges your gear, sorts your bags, plans your professions and learns from how you
play. It started with the paladin and the druid, read from the game, and is built so other classes can
be added without changing existing code. The other seven classes have first guesses (levelling spec and
stat weights, trainer spells, and a rotation that stays off until you turn on "A first rotation for your
class" in Flow HUD, Buttons, Key rules), each marked "not checked in game yet".

Flow for WoW is a separate project from Flow Engine.

## New lately

The newest first; "not checked in game yet" means written and self-tested but not yet tried in the game. Each is
told in full under Features below. [docs/FEATURES.md](docs/FEATURES.md) is the whole list, one line a feature with
where to click and the version it came in; [docs/RELEASE-NOTES.md](docs/RELEASE-NOTES.md) is the summary of each
release, and [CHANGELOG.md](CHANGELOG.md) has every version.

- **A unit frame as large as you like, and its buffs in one row** (26.53.317, not checked in game yet): four sizes to click and a box for a number of your own, or drag the frame's corner in Flow Edit Mode; buffs and debuffs in as many a row as fit, all in one, or as many as you say, never off the screen. Flow HUD, Unit frames. Flow Cast Bar's size too.
- **Eat and drink with two presses, and one picture a spell** (26.53.315, not checked in game yet): start to eat and the key offers the drink at once, then whatever's due next. A spell that's on a button's key is no longer shown a second time on its own small icon, which goes faint and still casts it.
- **Auto picks the dungeon, and asks you first** (26.53.314, not checked in game yet): with Auto on, it has one dungeon in mind, takes its quests from givers you come past, and when it's worth going asks under the Flow Tracker: "Take me there" or "Not now". Yes puts it first on your route, and afterwards Auto goes back to your zone. Rather choose yourself? Click any dungeon in the Dungeons menu: "Let Auto manage dungeons" comes off and Auto stays on.
- **Your walked paths as roads** (26.53.312, not checked in game yet): "Made clean (roads)" turns the tracks you walked side by side into one road each. It works while you play and says how far it is; until then, and wherever there is no road, your paths stay on the map. Every tick for the world map is in the Flow menu's Map too.
- **"Let Auto manage zones"** (26.53.310, not checked in game yet): one tick at the top of the Zones menu while Auto is on. Ticked, the zones are dimmed; click one and it's ticked, the top tick comes off, and Auto stays in the zones you tick. Tick it again and Auto manages them; your ticks are kept for next time.
- **What a dungeon run asks of you, at a glance** (26.53.308, not checked in game yet): point at the gold key above the Flow Tracker, or at the Dungeons button on the minimap: which dungeon and why, how long it takes, what to get first and where; every quest with Ctrl. Click it onto your route, or off again; Ctrl + click opens its map.
- **Flow Look follows your steps** (26.53.304, not checked in game yet): click the eye on the Flow Tracker's title bar and Auto is on: the mobs of the steps where you are come and go by themselves, and one key targets them. Names you typed and eyes you clicked stay, and come first; an eye you click off stays off until its step is done
- **Which enemy is safe to hit** (26.53.300, not checked in game yet): on each enemy's nameplate a gray band grows with the tank's threat, and your own line runs inside it. The longest gray with the most bare gray in front of your line is the safest; where your line reaches the end, the enemy turns on you. While you tank, your line is the length, and the shortest needs you next. `/flow hud nameplates` shows the race.
- **The Flow menu at a glance** (26.53.297, not checked in game yet): short names, everything you can show or hide in one place (Show), and Windows that only opens windows. The line under the arrow comes up when you point at it, and is always there only when something special leads. Auto's menu says what it's doing, which zone comes next if you skip this one, and brings a skipped one back
- **Your buttons show what's of use where you are** (26.53.296, not checked in game yet): the button with Flow Look's key comes up when a mob it looks for is in sight or near, not a thousand yards off; its key works all the same. And a buff of yours that's off is on its key while you ride, too: a press casts it
- **Making ten of something, on one bar** (26.53.290, not checked in game yet): Flow Cast Bar has the count, how long until all are made ("3m 10s left", 26.53.303) and how far the whole is. No second bar under it; with the game's cast bar the second one stays, centred, and can be moved and sized in Flow Edit Mode
- **Your buffs on others, just before they run out** (26.53.283, not checked in game yet): a small icon with the time left at the right of a friend's nameplate, from the moment your Buffs key would cast it again. Or always, so that no icon means they need it, or never: `/flow hud nameplates`, "Your buffs on others"
- **Mark a mob without leaving stealth** (26.53.278, not checked in game yet): hold Ctrl with Flow Look's key and it only targets the mob and marks it, nothing is cast. Flow Top Bar says "(mark only)" while you hold it. And the eye stands beside everyone a step sends you to: a vendor, a trainer, a flight master.
- **Flow Cast Bar: see when your next press already counts** (26.53.272, not checked in game yet): your casts in place of the game's bar, with a blue end. From its line on the game keeps your next press and casts it as soon as it can, so no time is lost between two spells. `/flow castbar on`
- **Your custom route is one list, wherever you change it** (26.53.265, not checked in game yet): move, skip or add one thing in Flow Planner and it's your custom route; "Back to Auto" or "Back to Shortest" gives back what you had. Add a quest from Flow Quest Log and it lights up in the list, where it's the least way round.
- **A step's tooltip, each thing once** (26.53.258, not checked in game yet): what to do, one line of why, what comes after it in its quest and how far, and what the clicks do. Hold Ctrl for the rest: the step you point at stands in its quest's list as "this step".
- **Wider tooltips, wider still with Ctrl** (26.53.257, not checked in game yet): Flow's long tooltips have about 55 letters a line, where they had 35, and about 85 while you hold Ctrl. Short ones stay small.
- **Build a custom route, and see it on the map** (26.53.256, not checked in game yet): one button beside Auto and Shortest opens Flow Planner (Flow Plan until now) on the route you're on, to move, skip, take out and add. Point at a stop or a quest there, and the open map shows its steps and their areas.
- **How full your quest log is, and your bank** (26.53.254, not checked in game yet): on Flow Top Bar, "32/40" quests, amber when nearly full; click it for the quest log. Ctrl-click the free bag slots for your bank's, or both.
- **Buffs that stand still, debuffs beside them** (26.53.247, not checked in game yet): in Flow Buffs a heal over time comes and goes at the end that grows and nothing else moves. Debuffs can stand at the right or the left of your buffs, bigger, in a look of their own. Right-click a buff: Order, Debuffs.
- **Nine fills for your bars, picked by eye** (26.53.252, not checked in game yet): flat, with a soft edge, rounded, polished and more, in a dropdown that shows each. Point at one and the samples show it; click and every bar of Flow's follows. Nameplates and unit frames can have one of their own. Flow HUD, Nameplates, "Bars".
- **Whole names, in the colour of their side** (26.53.260, not checked in game yet): a nameplate's level and name have a line to themselves, with health's numbers inside the health bar. Red is an enemy, yellow neutral, green friendly, blue a player who isn't flagged, by the game's own word. Flow HUD, Nameplates: Words, Name's colour.
- **Every sign has its corner** (26.53.253, not checked in game yet): on a nameplate what to do for your quest, your count and the (o) for your step stand together at the right (26.53.286), and Questie's icon isn't shown a second time; on your target's frame the (o) is at the picture's upper corner next to the bars. The raid mark is at the other upper corner, a player's side and the level at the lower two, all mostly outside the picture (26.53.268). A raid mark on a nameplate never fades. Your target's frame has your quest's count too.
- **See who casts** (26.53.243, not checked in game yet): a casting enemy's nameplate comes forward with a bar for the spell and its seconds, amber when you can interrupt it; your target's lies over all. Names keep their room, and players have a small crest of their side.
- **Nameplates that keep apart** (26.53.238, not checked in game yet): in a big pull the nameplates of enemies push each other away, each with the room it needs, and a thin black line round the bars shows where one ends. Both can be changed in Flow HUD, Nameplates.
- **A dungeon's quests before its entrance** (26.53.236, not checked in game yet): with a dungeon run on your route Flow takes you to the quests you can pick up for it first, across the sea too, whatever you ticked or whichever mode is on, and never to the entrance from half-read quests right after a login. Hover the dungeon to see them: "Before you go: Rig Wars (Nogg, Orgrimmar)".
- **Every gear set's icon, and only those you keep** (26.53.229, not checked in game yet): gear in your bags shows each ticked spec's set it's in, side by side at the top right. Untick a spec and its icon is gone at once, and so is the set if Flow built it for the tick. A set of your own stays in the game until you delete it.
- **Swim it or ride round?** (26.53.225, not checked in game yet): of two ways you've walked, the arrow takes the one that's quicker for you now. Water counts at the speed you swim, a druid's Aquatic Form too, the rest at your usual speed. Flow learns where the water is as you swim, and the arrow's line says "a swim: 260 yd" when it's a good part of the way.
- **Keep someone alive through waves of attackers, and know what to do** (26.53.232, not checked in game yet): the step says whom, what to use and what to kill, and the arrow goes to the cannon and then to the one you protect. Before you accept, the quest's page says what will be asked and the waves seen before. If it fails, the step says why.
- **Unit frames of one height, the cast bar inside** (26.53.250, your party's too since 26.53.261; not checked in game yet): while somebody casts, health and power shrink a little and the cast bar comes in under them; then they fill the frame again. Nothing round it moves, and no empty strip is kept under it. "Cast bar" in Flow HUD, Unit frames: In the frame, Below it, Off.
- **Combo points and mana in numbers on Flow's unit frames** (26.53.245, not checked in game yet): your points stand in a line on your target's frame and turn green when a finisher is ready; WoW's own go while they show. Mana, rage and energy say the amount, the total or the percent, whichever you tick, and a druid keeps a thin line of mana while in a form. `/flow hud`, Unit frames.
- **Lock your frames together, your way** (26.53.230, not checked in game yet): in Flow Edit Mode drag a frame over the one it should lock to (a bold white outline), then put it where you want it: it keeps that distance and goes along from then on. Your party's pets move as one group, and very faint lines show the halves, thirds and quarters of the screen while you drag.
- **The numbers stand in the bars of Flow's nameplates** (26.53.223, not checked in game yet): health as `1.24K/2.01K (62%)`, the spell with its seconds, and your threat as "Threat 82%". Everything in the bars, or thin bars with the words above as before, and three sizes of letters: `/flow hud nameplates`, Words.
- **Auto: Flow manages your zones and your route** (26.53.228, not checked in game yet): one tick at the top of the Zones list, or in the Flow Router beside Shortest and Custom route. Flow picks the zones and quests worth doing at your level, finishes one place before the next, and hands in on the way. Turn it off and your own zones are back as they were. It was called Focus, and Most XP is part of it now.
- **One window for everything on your screen, Flow HUD** (26.53.219, not checked in game yet): a tab each for your buttons, cooldowns, buffs, unit frames and nameplates, with a sample and every choice for each. `/flow hud` opens it, and so do Flow Edit Mode and a right-click on any of them. "Move them" lets you drag things while it's open.
- **Only this quest is a custom route, and one menu for every quest** (26.53.214, not checked in game yet): right-click a quest or a step anywhere: Only this quest, Do this first, or Add to my custom route when you have one. "Only" turns everything custom route orange, and x back, under the Flow Tracker, brings back the route you had, an earlier custom route too.
- **Tell Auto which zones you want** (26.53.216, not checked in game yet): tick two, three or more and Flow takes you through them one at a time, the one you're in first, then the lowest. A finished one unticks itself.
- **Lock your frames together** (26.53.211, not checked in game yet): in Flow Edit Mode put a unit frame, Flow Buffs or Flow Cooldowns against another and it locks there. Move one and all that hangs from it goes along, with room kept for every buff and debuff. The party, the bosses and the pets are locked from the start.
- **Right-click what you see to change it** (26.53.210, not checked in game yet): each option is on the thing it changes: the arrow, the Flow Tracker, the world map, Flow Top Bar, or a window's title bar or cog. Flow's page in the game's Options keeps what's global, and its search box finds the rest and opens it.
- **The clock in the corner, the zone beside it** (26.53.208, not checked in game yet): on Flow Top Bar, whatever order you ticked its items in. Click the zone for the world map, again to close it.
- **Hide the game's own, each by its own tick** (26.53.207, not checked in game yet): its unit frames, its party and raid frames, its buffs and its debuffs, each only while Flow shows the same. Debuffs you get in a fight now show in Flow Buffs at once. And "Edit Flow's frames" is in the menu of a right-click on anybody's frame.
- **See your unit frames while you place them** (26.53.205, not checked in game yet): in Flow Edit Mode each is drawn as it will look, with its name on it, full of buffs or casting if you tick it. Click one for its choices, on the same page `/flow frames` has.
- **Professions mode says it's on where you look** (26.53.204, not checked in game yet): the Flow Tracker's title bar names it and what it raises, also while it's folded, and choosing it again says it's on already.
- **A trainer's step goes once you've been there** (26.53.204, not checked in game yet): it names the recipes to ask about, and it's gone the moment the trainer's window opens.
- **A dot on a profession you can move on right here** (26.53.203, not checked in game yet): a small dot on its icon on Flow Top Bar when its next rank's trainer or quest is close by. Point at it for what and where; right-click, "Take me there", puts it first. Ignore it and it goes when you leave.
- **A quest that starts at once leads your route** (26.53.200, not checked in game yet): take an escort, or people to save, and it goes first until it's done or failed. Its step says what to use on whom ("Use Triage Bandage on the soldiers, critically injured first"), and if it fails beside its giver, taking it again comes first.
- **Your reputation says what it's good for** (26.53.199, not checked in game yet): point at the reputation strip on Flow Top Bar for how far the next standing is, the quests that raise it, and what its vendors sell that you could use. Hold Ctrl for the lists.
- **Which zone has better rewards for you** (26.53.197, not checked in game yet): each zone in the Flow Router's Zones list says how many upgrades its quests give, for the specs you keep a set for. Point at it for the best two, with Ctrl for all of them.
- **A profession at its cap says how to go on** (26.53.196, not checked in game yet): its window and "On your way" in the Flow Router name what to train, who teaches it and where, and "Take me there" puts that first on your route.
- **The Flow Router says what leads your route** (26.53.195, not checked in game yet): in professions mode none of the three orders is lit, the mode's name stands under them, and a click on an order ends the mode and goes there.
- **The quest that teaches your profession is accepted too** (26.53.191, not checked in game yet): with "Accept Flow's route" ticked, every quest the route sends you to take is taken, and professions mode follows it to its hand-in.
- **Food that gives XP is kept while you level** (26.53.190, not checked in game yet): Flow reads it in the food's own tooltip and never sells it. A stack stays with you, the rest goes to the bank, and it's offered before a fight when Well Fed has run out.
- **A profession's materials are bought where your route goes** (26.53.198, not checked in game yet): at an auction house or vendor it passes, never by a trip across the world. Passing none, the step waits and says so.
- **What a step ahead asks for stays in your bags** (26.53.194, not checked in game yet), however you got it: not sold, banked, eaten or used up in a craft. And the bank step comes before the flight out of a town, never before the step you flew in for.
- **Buy what the steps ahead ask for, before you leave town** (26.53.189, not checked in game yet): in a town with an auction house, before a flight to a quest that wants eggs and cheese, the route says "Buy 3 things for Clamlette Surprise (about 95s)" first.
  One switch in the Flow Router's menu: "Buy what my route needs".
- **Flow's nameplates for everyone** (26.53.188, not checked in game yet): friends, other players, the people of a town and pets have the same clean look as your enemies, each with only what fits them. "Enemies only" in `/flow frames` gives the others the game's own back.
- **Crafting stops at your training cap** (26.53.185, not checked in game yet): when your skill can't rise any more, Flow stops the run you started with its Make button, so no materials are wasted,
  and says what to train next and where. What a quest or an upgrade wants goes on.
- **Your specs, in your order** (26.53.181, not checked in game yet): only the specs ticked in "Keep set for" under your bags have an icon on gear. Drag the ticks: the first one's upgrade is picked first, and a quest's reward or a loot roll says which spec it's best for and why.
- **The green arrow says which spec it's for** (26.53.180, not checked in game yet): with several ticked, the spec's small icon stands beside it. On quest rewards, loot rolls, what you can make and Flow Improvements.
- **Balance and Elemental are specs of their own** (26.53.179, not checked in game yet): a druid's and a shaman's second kind of damage has its own gear scores, icon, set and "Keep set for" tick. Until you play or tick it, nothing of it shows.
- **Fishing has an aim too** (26.53.172, not checked in game yet): "Enough for the zone I'm in" (only when the water there asks more than you have: a line in Flow Improvements and an optional step, both with where to fish first), "Keep pace with my level", "Push to the cap" or "Not now", beside the tick for its fish.
  Fishing for it is on your way, never before your quests. Right-click the Fishing tab, or the button beside Fishing in Flow Professions.
- **Mobs that somebody has to call up first** (26.53.166; checked with Mokk, the others not yet): Mokk only comes when Witch Doctor Unbagwa gets his Gorilla Fangs. Flow plans that in order now: get them, hand them in, kill it.
- **Tab finishes every word of a `/flow` command** (26.53.163, not checked in game yet): type `/flow plates`, a space and Tab, and Flow lists what can follow. Nameplates and unit frames have `config` there, the window to choose sizes and looks.
- **One route over both continents** (26.53.154, not checked in game yet): a zeppelin, boat or hearthstone is travel that costs time, and nothing more. The Flow Router shows the whole way in order.
  One setting, "Finish each zone before leaving it" (off until you tick it), where there were three: the route finishes the zone you're in, then goes to the one you can be done with soonest, on either side of the sea.
- **Nameplates that say what you want of a mob** (26.53.153, not checked in game yet): at the left who it is, the level as a plain number, the game's own dragon for an elite or silver star for a rare one and its raid mark; at the right (26.53.161) a small sign to kill, loot,
  talk to or use it, with your count and Flow's (o) when it's for the step you're on. A thin line where Execute starts to work, and casts that grow smoothly. `/flow frames` has every choice, with a sample of each look.
- **Your quests by zone, or one plain list** (26.53.152, not checked in game yet): the tick By zone at the top of Flow Quest Log. On: each zone a block of its own shade, and a bracket round each continent. Off: one list
  in the order your route goes. What can't be done now is folded under Later either way.
- **A small quest log: drop quests for now** (26.53.150, not checked in game yet): a quest that's too high, needs a group, or is for a dungeon or zone you haven't ticked can leave your log. Flow remembers it
  and puts it back on your route when it's time. Flow Drop for Now lists them, with what you'd lose and who gives each again; one click drops the ticked ones (`/flow fornow`). Flow Quest Log opens on what
  you're working on, the rest folded, and a quest that leads you to a new zone no longer starts that zone: tick it when you want to.
- **Unit frames that can stand in for the game's** (26.53.174, not checked in game yet; off until you tick them): you, your target, your focus, their targets, your pet, your party, your raid and bosses (26.53.176), with higher bars, a picture, a cast bar,
  and buffs and debuffs where you want them, as big as you want them. On party and raid you see what you can act on: which of your buffs is missing, and a curse or poison you can take off. `/flow frames` has a page for them: pick one, see it, change it. One style for them and the nameplates.
- **Level, elite, rare and raid mark on Flow's nameplates** (26.53.147; drawn in the game without an error, the signs not looked at yet): at the left, the level in the game's own colours for how hard it is, a dragon for an elite, a star for a rare one, a skull for a boss.
  Your target's picture there instead, round, or moving in a square (26.53.202), with its level in a small bubble at the corner (26.53.161) in a ring of the level's colour, two whole pixels wide (26.53.164, 26.53.213), the (o) at its upper right and its raid mark at its upper left (26.53.253), if you like. Flow's nameplates are on now unless you switch them off: "Use these nameplates" in `/flow frames`, or `/flow plates off`.
- **Point at a quest, see all of it** (26.53.140, not checked in game yet): in the game's quest list, on its objective tracker and before you accept, Flow says where the quest starts, where each objective is or what it costs to buy, and who takes it, where and how far. Ctrl has the rest.
- **A quest's things stay in the bank until you need them** (26.53.137, not checked in game yet): the step to take them out comes at the last bank on the way to the hand-in and says which quest and who takes it. With no bank near your way the hand-in waits and names the nearest one (26.53.217).
  Skip it and neither Flow Banker, the tidy list nor Flow Quest Log asks again; click the quest in Flow Quest Log to bring it back.
- **A quest's objectives are the route's steps** (26.53.134, not checked in game yet): click a quest in Flow Quest Log and it's all beside the list: each objective with the step it is ("step 3") or why
  it waits, a click on one shows it on the map, then its quest line and its text. Flow Quest Line no longer opens as a window more.
- **A quest that can't go on says so** (26.53.130, not checked in game yet): with "Only this quest" on a quest that waits, one step stays on top of the arrow, the Flow Router and the Flow Tracker:
  "Needs 40 Mageweave Cloth, you have 9: gather them, or buy them at the auction house", at the nearest auctioneer. Your usual route comes back only when you press x back.
- **A vendor or the auction house, with the way counted** (26.53.129, not checked in game yet): Flow no longer sends you across a continent to save 2 silver on a recipe. Each thing your professions need is one step, where it costs least in all, and its tooltip says the other place and price.
- **A zone at a time** (26.53.126, not checked in game yet): with "Finish each zone before leaving it" on, one zone is finished at a time, and what you started before new quests
  elsewhere. The Flow Router says how many quests are left there and what comes next, and a line in chat says how many you leave behind.
- **Only this quest** (26.53.125, not checked in game yet): one click makes a quest your whole route, with what must be done first for it, and says where to go. Right-click it in Flow Quest Log
  or on any of its steps, or use the button on Flow Quest Line, Flow Planner's search or the game's own quest text. "x back" under the Flow Tracker brings your route back as it was.
- **Flow Copy says when it's copied** (26.53.120, not checked in game yet): "Selected. Press Ctrl+C.", then "Copied: 42 lines", or that the keyboard has left the
  text and how to get it back. Flow Self-Tests has "View to Copy" at the end of every run, and the results say which run they are.
- **Filled crates count** (26.53.119, not checked in game yet): with enough sealed crates in your bags for "You're Hired!", the route says
  "hand in 2 sealed crates to Dokimi" and stops asking you to fill more.
- **Find a quest by anything in it** (26.53.117, not checked in game yet): Flow Quest Log has a search box that looks through names, objectives, texts, items, people, mobs
  and zones, your quests first, then every other one, with your filters set aside while you type. Flow Planner's box does the same. `/flow findquest <words>`.
- **Flow Planner is your route, and you change it there** (26.53.121 to 26.53.132, not checked in game yet): it opens on the steps the Flow Router has, in the same order, gathered by place, each stop
  with why it comes there; then what you skipped, what waits, and the quests for later or to drop. Move, drag, skip or undo on the right, tick dungeons, zones and quests on the left: the arrow follows
  at once, with nothing to start. `/flow plan`.
- **Flow Click Casting** (26.53.144, not checked in game yet): a tab on your spellbook opens the game's own Click Casting, with a small panel of Flow's beside it: "All your clicks cast your best ranks",
  or only the clicks that don't, each with the macro to put there. In a fight, when the game lets no add-on open it, the panel says so. `/flow clicking` shows the panel.
- **Zoom in on an item's latest prices** (26.53.118, not checked in game yet): Ctrl + scroll over the chart in Flow Prices. The newest look stays at the right edge, where the prices are now too.
- **Both auction houses' prices, each by name** (26.53.111, not checked in game yet): an item's tooltip says "Auction (Horde): ...", with
  "Auction (Neutral): ..." under it in Booty Bay, Gadgetzan and Everlook, and both anywhere with Ctrl. Flow Prices draws a line for each.
- **The (o) on every book and recipe you can read now** (26.53.109, not checked in game yet): in your bags, whichever step is first; its tooltip says why, and
  Flow Banker leaves it with you.
- **The bank first, then the cooking** (26.53.107, not checked in game yet): Flow never tells you to make something whose materials lie in your bank. It names the bank, what to
  take out and what to make then, one visit for all your crafts, and puts it on your route when you pass a bank anyway.
- **Sold by hand is just that once** (26.53.106, not checked in game yet): Flow Seller says so, with "Always sell it" if you do want that; a choice that lasts says
  so as you make it, there and in Flow Banker, with "Undo" beside it.
- **Your potion in time** (26.53.104, not checked in game yet): your healthstone or potion comes before all other advice at the low-health warning, sooner when you're
  alone with three or more on you, and the notes on a death say what you still carried and which press uses it.
- **What your crafting plan counts on is never sold** (26.53.103, not checked in game yet): Flow Seller, the bank and Flow Auctions keep each material by the plan's own count,
  and up to two stacks more while you hold too little of the next one.
- **Button 1 stays while there's something to fight** (26.53.100, not checked in game yet): with an enemy targeted, auto attack on or in a fight, in every form. The auto-attack badge
  beside it can be clicked off and on, the swing line shows only when you're in reach, and the crossed swords in a fight are bigger.
- **Flow's own slim nameplates** (26.53.99, numbers 26.53.101): name, health, threat and combo points as thin lines without borders; a cast takes the name's line, with the seconds left.
  Your target's health ("1.24K/2.01K") and threat in numbers, or none, or every enemy's health in percent.
  Try the sizes and looks in `/flow frames`.
- **What am I aiming at?** (26.53.98, not checked in game yet): each craft has one aim, "Use what I carry", "Keep pace with my level", "Push to the cap" or "Not now", in every profession menu, on the buttons in
  Flow Professions and in the box under Flow Cooking and Flow First Aid; choose it in one and all show it. "Buy what's missing at the auction house" is a tick beside it.
- **Where to fish, and whether a lure is worth it** (26.53.96, not checked in game yet): with Fishing in focus its step's card and the Fishing tab of the Flow Router name the best place to level, the best for the
  catch and one more, each with its reason; click one to go there. A lure is a step only where fish get away and it saves more time than it costs. Flow counts your casts, and until it has enough it says it goes by the first game's rule.
- **Your professions as ticks** (26.53.95, not checked in game yet): "Keep herbs for Alchemy", "Keep fish for Cooking", and "Focus on Fishing" to make your route
  one profession. Your choices from before stay as they were. Under "On your way" a left click has your custom route first.
- **Who sent me this?** (26.53.94, not checked in game yet): an item's tooltip says who sent it, that it came back from the auction house unsold, whom you looted, or the quest, vendor or trade it's from, and how long ago.
  By itself for what a person sent, what the auction house gave back and gear that binds when equipped; hold Ctrl for the rest.
- **What to do at a step, and your custom route in one click** (26.53.91, not checked in game yet): at a step the arrow says "Talk to Nerrist" or "Open the mailbox" where it said "You're here". Your profession step's tab in the Flow Router
  has "Do this first"; with Ctrl it's your whole route. What the step waits for (the bank, the spices) comes with it, first.
- **Buy 32 of something in one click** (26.53.92, not checked in game yet): at a vendor who sells what a step wants, a button in the vendor's window names the number and the price, and buys 20, then 12. Point at it for all your route wants there (26.53.305).
  Shift-click an item there for any other number. It says before the click when your bags, your money or the vendor's stock allow only part.
- **Threat on every enemy from the first hit** (26.53.87, not checked in game yet): a thin bar under each enemy's health bar as soon as anyone in the group fights it. Combo points are small dots
  under it, green when a finisher is ready. `/flow hud nameplates` shows each picture.
- **Better advice for a cat in a group** (26.53.84, not checked in game yet): Rake comes up whenever its bleed is missing, Faerie Fire while your energy comes back, and Flow no longer tells
  you to turn bear because your tank has several enemies on them. If your target turns on you, it says Cower. For every class, "several on you" in a group now means on you.
- **Who takes care of the curses and poisons?** (26.53.83, not checked in game yet): right-click Flow Meters and tick Dispels for how many curses, poisons, diseases and magic effects each person took off, in a fight,
  over all fights or a whole run. Point at the meters for the spells.
- **What to drop when your bags are nearly full** (26.53.82, not checked in game yet): with four slots free or fewer, a small amber x marks each stack worth 10 silver or less in all that
  Flow would sell or auction anyway, and an X in an amber box the cheapest of them. Point at one for what it's worth. Nothing is thrown away by itself.
- **Withdraw is your bank, as a grid** (26.53.76, not checked in game yet): Flow Banker's Withdraw shows what's in your bank the way Deposit shows your bags. Green comes out, grey stays,
  a click switches one, and its button says how many stacks it takes. The Summary has Deposit, Withdraw and Move all. What you chose to sell or keep is behind the Flow Seller's Overrides button.
- **What posting costs, before you post** (26.53.73, not checked in game yet): point at a Post button in Flow Auctions for the price each and in all, what reaches you after the cut, and the deposit with
  how much of it comes back. A line under the list has all of it together. Fees are kept apart for your own auction house and the neutral ones, and one line says which house you're at and what it costs (26.53.173); what only pays at home isn't
  put up there. The Summary shows what's still up at the house you're not at, and the Market view is easier to read.
- **Your professions on Flow Top Bar** (26.53.75, not checked in game yet): each with its icon and level, and what your gear, food or a lure adds beside it ("+8"). Click one to open that very profession, again to close it.
  Orange means there's a next rank to train, and pointing at it says where. Right-click the bar and tick Professions.
- **What still casts an old rank** (26.53.71, not checked in game yet): the game keeps a spell by its rank where you put it. Flow Improvements now has a row for each click, bar button and macro
  that still casts a lower one than you know. Click it: a bar button gets your best rank, and for a click the game's Click Casting opens, with the macro to put there beside it.
- **See what's cast next** (26.53.62, not checked in game yet): press just before a cast ends and the game keeps it; its small icon now stands by the cast bar on your button until it goes off, with a name when the heal is for someone else.
  The cast bar turns blue when a press will be kept, and a press that came too early shows in grey for a moment.
- **Too low to fish here? How to do it now** (26.53.61, not checked in game yet): the Fishing tab of the Flow Router says what in your bags, or at a vendor near you, makes up the points this zone's
  water asks ("7 points short: eat a Bristle Whisker Catfish (+8 for 15 min) and fish here"), and the fishing button offers it before the first cast. Pointing at something Flow knows no place
  for clears the map and says why, in place of leaving your route on it.
- **The next quest is accepted at once, and one left to you says why** (26.53.69, not checked in game yet): the quest that follows a hand-in no longer waits until your route has heard of it. When
  Flow leaves a quest to you, a line on the quest window says why ("3 levels above yours"), and a click on it changes that where one tick or zone is enough.
- **What your bags would bring** (26.53.60, not checked in game yet): a small "+2.4g" beside your gold on Flow Top Bar, about what the things Flow would sell now bring.
  Point at it for how much is the auction house's and how much a vendor's, this session, an hour of farming, and what riding still needs; click it to sell.
- **Flow Look looks for every mob that counts for a step** (26.53.63, not checked in game yet): all eleven kinds that drop a quest's thing are watched, not the first four. Its key looks for the nearest and
  quickest by their whole names and for the others by the word they share; one that shares it but doesn't count is never tagged that way. The step's words name the quickest for you first.
- **Flow Look for everything around you, and "too far" said** (26.53.59, not checked in game yet): the eye on the Flow Tracker's title bar is for every mob to kill or
  loot of the steps it shows where you are (since 26.53.304 it keeps up with them). When Flow Look's key finds one your tag spell can't reach, it says so large on the
  screen, with a sound, and puts an orange circle over its head (which mark, or none, is yours to pick), so you see where it stands.
- **No more short freezes** (26.53.55, 26.53.66 and 26.53.68, not checked in game yet): your route, Flow Improvements and the rest are worked out a few thousandths of a second at a time, and take turns, so a hand-in, a loot, a vendor or the map doesn't stop the game. The route you see stays until the new one is whole, and what you ask for yourself goes first.
- **Your buttons first, also in a fight** (26.53.54, not checked in game yet): after a login or a `/reload` the Flow buttons, their keys and the spells of each form come up in the first frame, as they were, in the middle of a fight too when the game allows it.
  Everything else starts after them, one thing at a time, when the game runs smoothly. Leaving in a fight or in a dungeon group is quicker, and Flow keeps an eye on every pause while you play.
- **A plan for gold, wherever you are** (26.53.53, not checked in game yet): `/flow gold`, or Gold in the Flow menu. What you're saving for, what to list, what's still up, and the best farm you can do
  alone with how long the rest takes there; click it for the arrow. Under it what makes you the most gold an hour, and mobs worth a try for what they drop.
- **Short step tooltips** (26.53.52, not checked in game yet): point at a step and it says what to do, how many and how far, in a few lines. Hold Ctrl for everything else: why it's on your route, every mob with its chance, the quest's text.
- **Where each boss stands** (26.53.47, not checked in game yet): point at a boss in Flow Dungeon Map and a circle shows it on the dungeon's picture; go down the list and see the way through.
  Every boss of the floor is a small skull with the list's number, dimmed once you've beaten it this run. Spots Flow is only roughly sure of say "about here".
- **Hand-ins when your quest log needs room** (26.53.46, not checked in game yet): while the log is nearly full, a place with several finished quests comes earlier on the route, if it's worth
  the walk, and no accept step comes while there's no slot for it. The Flow Router says so in one line.
- **A leaner quest log** (26.53.44, not checked in game yet): with 10 free slots or fewer Flow finishes what you have before it takes new quests, and it fetches the quests of one dungeon at a time, the
  one nearest to ready. It says so in the Flow Router, on the quest window and in Flow Quest Log; you can always accept a quest yourself.
- **Train before you leave town, and right-click any profession step** (26.53.42, not checked in game yet): training you can do now goes before the zeppelin, boat, flight or long ride, with one trainer named. A
  right-click on a profession's tab, line, arrow or mark opens that step's menu: point the arrow there or at the trainer, put it on your custom route, skip it, or do only that profession for now.
- **A missing buff stays on screen until you cast it** (26.53.41, not checked in game yet): out of a fight, out in the world, the button with Buffs has it on its plain key,
  before a quest's item, loot, a snack or an elixir. Two off: one press each, then what was there before.
- **A gear set clicked in a fight goes on as soon as it ends** (26.53.40, not checked in game yet): its icon glows gold with a small clock while it waits; click again to cancel. "Wear it" on an
  upgrade and a bag dropped on Flow Top Bar's bag slots wait the same way.
- **A step says what to do first** (26.53.38, not checked in game yet): "Use Fresh Carcass at the Flame of Uzel, then kill Frostmaw", with the arrow at the flame until you've done it, and
  whether you have the item or where it is.
- **What you do on your way, under one heading, and whole regions on the map** (26.53.37, not checked in game yet): the Flow Tracker and the Flow Router list kills, items and
  professions done in passing under "On your way". Point at any step and the world map lights its whole region, not a pile of circles.
- **Pause or stop the price read, and it goes on when you're back** (26.53.36, not checked in game yet): two small buttons on the auction house's reading bar. Each item is looked up again only after 15 minutes, a read you left
  goes on next time, and the bar no longer waits for a list that never comes. Posting makes less stutter too.
- **Ctrl makes the whole visit yours** (26.53.35, not checked in game yet): hold it as you click an NPC and Flow accepts, hands in and picks nothing there until you're done, the key let go or not. Their tooltip and a line over the quest
  window say so. Click them again without Ctrl and Flow is back.
- **Nobody misses the escort** (26.53.35, not checked in game yet): when someone in your group starts one, Flow answers the game's "Join?" with yes at once, whatever you're doing. Start one yourself and a line in your chat names who isn't on it.
- **In a dungeon Flow tells you what's done, and looks only after a boss or a quest** (26.53.81, not checked in game yet): the panel in the arrow's place says how many bosses are beaten and the last one, your quests in there done of how many,
  what's still yours and the next boss. It, the Flow Tracker and Flow Dungeon Reminder are brought up to date when a boss is beaten, when a quest of yours in there moves on, in another wing and as you come in or out; never in a fight, and never in between.
- **"What's next?" inside a dungeon** (26.53.33, not checked in game yet): on the small panel in the arrow's place. One press names your next step outside and
  the ways to it, the quickest first: run out, your hearthstone, a travel spell, a portal to ask your group's mage for, with the quests you can hand in where each one lands.
- **Next to nothing runs in a dungeon but what you use there** (26.53.32, not checked in game yet): your route, trails, profession plans and improvements wait until you're out, and your bags are judged only for
  what you loot. Buttons, heals, threat bars and meters are as they were. Out of a fight with no enemy targeted, there and everywhere, the buttons look once a second and at once when something happens (26.53.88).
- **Escorts wait for you** (26.53.31, not checked in game yet): a quest that starts an escort or a fight the moment it's accepted is never accepted for you. Its page stays open,
  with a line saying why, until you press Accept. The NPC's other quests are taken first, as before.
- **Tanks keep tanking** (26.53.30, not checked in game yet): in a fight with a healer of your group near, Flow suggests your tanking spells, not a heal of yours that
  would end your form or take time to cast. Without a healer it tells you to heal, as before.
- **Walks counted by the ground you've walked** (26.53.25, not checked in game yet): how far it is to the next zone is the way along your own trails, not straight lines over the hills, so the choice
  between walking, a flight and another flight is right more often. A spot where the map only changes its name is no way through.
  Trips are weighed at the speed of your long walks (26.53.26), so a few steps in another form don't change the flight.
- **Post anything you pick** (26.53.24, not checked in game yet): with Flow Auctions open, right-click an item in your bags or drag it onto the
  window, and it's the first thing to post, at Flow's price, even if Flow would have kept it. Outgrown reagents in your profession pouch are offered too.
- **Quick fingers get the right spell** (26.53.23, not checked in game yet): the keys you hold as you press a button's key
  decide the spell, however fast you let go. Ctrl + Shift + F could cast plain F's.
- **What makes you the most gold an hour** (26.53.16, not checked in game yet): in Flow Auctions' Gold view. Your zones and dungeons, the beasts you
  skin, and the herbs and ore you can gather, tried or not, best first, with how much time is behind each number.
- **A trip across the sea does the town too** (26.53.15, not checked in game yet): trained in Moonglade and flown on to Thunder Bluff, the route has your bank and hand-in there before
  the hearthstone home. Only what's in that city or a short walk away; the rest waits until you're back.
- **Nothing kept for quests you won't be sent to** (26.53.70, not checked in game yet): your bags held stacks of cloth for quests you could take but that are far too high for you. They go by
  your route's own rules now, and the item says which quest it was. What can't be had again stays.
- **Tidier bags and crafting** (26.53.11, not checked in game yet): one food instead of four, the one that heals and makes you Well Fed; gear and bombs for a
  profession you don't have go; cheap things aren't kept for a quest twenty levels away; and a stack of silk waits for the recipe that levels you, which is
  named with who sells it.
- **See what a dungeon still wants from you** (26.53.10, not checked in game yet): click a quest in Flow Dungeon Map for its quest line, what to do now and the way there. The list says how far
  below or above you each dungeon is, and a low one you pick is planned like any other.
- **Training trips go there and back** (26.53.9, not checked in game yet): when your class trainer is across the sea and worth it, the route has the teleport, the
  trainer and the hearthstone home as its next steps, then your steps here. It's no longer held behind everything on this side.
- **Tick the dungeons you're doing** (26.53.7, not checked in game yet): each dungeon in Flow Dungeon Map's list has a box that puts it on your route, and
  two filters over the list show only your dungeons, or only those at your level.
- **Rare things from every mob are one step** (26.53.5, not checked in game yet): the fifteen Green Hills pages are one line, "on the way", and one step to
  buy them when they're cheap. The Flow Tracker has three things on the way at most, the others behind one row. Flow Seller keeps, and buys back, what a quest you can take wants.
- **One key for every missing buff** (26.53.4, not checked in game yet): out of a fight, press your buffs button again and again: your own buffs, then
  each one somebody in your group lacks, on them, then the food or elixir you used last, then back into your form. Its edge pulses while something's missing.
- **A mob's tooltip is short** (26.53.2, not checked in game yet): what it drops for you in three lines at most, fifteen pages of one book as
  one line with the chance of any of them. Hold Ctrl for which ones, and for its rare drops.
- **Build sets keeps your sets apart** (26.53.1, not checked in game yet): each spec's own set goes on before it's saved, nothing is saved when a
  piece is missing, and a set's right-click menu has "Back to how it was before ...".
- **Warns about places full of elites** (26.52.127, not checked in game yet): a step in the middle of elites waits while you're alone, and
  says "(elites)" and warns you on the way when you go. A quest you keep dying at waits a level, says so, and
  is back when you go back and fight (26.53.299).
- **A gear set's click takes every upgrade** (26.52.126, not checked in game yet): both better rings and trinkets go on at once, and what
  stays in your bags is named with why, with "sell it or wear it" to click. A yellow arrow marks an upgrade that waits.
- **Your professions in one row** (26.52.125, not checked in game yet): the top of the Flow Router has a tab for your profession step and one for each gathering
  profession, icon and skill, in place of a line each. Rest on one to look, click to keep it open, click again to close.
- **Tooltips say what gear changes** (26.52.124, not checked in game yet): each spec's icon with a green plus, a red minus or a yellow
  0 against what you have, instead of the item's own score.
- **An upgrade for any set you keep** (26.52.123, not checked in game yet): a quest reward that's better for your bear gets
  the green arrow too, and says so; loot rolls, vendors, crafts and boss drops go by the same specs.
- **What's left before you leave a dungeon** (26.52.120, not checked in game yet): when the wing's last boss is dead, or you begin your
  hearthstone, Flow Dungeon Reminder names each thing of yours still in there, the ones to pick up first.
- **Bigger bags for your bank** (26.52.119, not checked in game yet): a bag bigger than one in your bank isn't sold any more. One click on Flow
  Banker's Summary swaps it in, and the smaller one goes instead.
- **Emergency heals on your heal button** (26.52.117, not checked in game yet): in Bear Form its key is Frenzied
  Regeneration, and in a fight your healthstone, potion or bandage takes a press whose spell can't be cast then.
- **Your heals, cures and buffs stay on one press** (26.52.115, not checked in game yet): the same in every form, in a fight and out. Change form in a fight and the small icons
  show the new form's spells, and a press with nothing on it keeps its place.
- **One visit for two quests** (26.52.114, not checked in game yet): when a hand-in opens a quest that's done where another
  step of yours is, the route hands it in first and does both together, instead of sending you back to a place you just left.
- **Flow's pieces line up with each other** (26.52.111, not checked in game yet): in Flow Edit Mode drag Flow Cooldowns near Flow Buffs, or any piece near any other: a line shows
  when edges or middles are level, and it settles exactly there when you let go. And choose where the icons stand: Flow Buffs' left, center or right and top,
  middle or bottom; Flow Cooldowns from the first icon or centered. Right-click either for it.
- **Collapse always-on buffs, in Flow Buffs** (26.52.107, off until you tick it; not checked in game yet): forms, tracking and auras become a line of
  plain icons at the bottom, under the buffs with a timer. Right-click a buff to tick it.
- **All your gathering professions at the top of the Flow Router** (26.52.108, not checked in game yet): point at Herbalism, Mining, Skinning or Fishing and a
  drawer lists what this zone has for it. Point at a herb or a beast and the map shows where it is; a beast's tooltip has the leather it gave you and the skill it needs.
- **An eye beside the people you go to talk to** (26.52.106, not checked in game yet): click it on the Flow Tracker and Flow Look's key targets the quest giver and
  puts a star over their head. And your "Out in the world" button does Flow Look too, so it needs no key of its own.
- **Flow Look's key goes to the closest one** (26.52.105, not checked in game yet): a far mob targeted and another right beside you: the next press
  switches to the near one and tags it.
- **Flow Look borrows its key** (26.52.103, not checked in game yet): give it any key, also one your action bar has. While Flow Look looks for a mob
  the key targets it; when it doesn't, or in a dungeon with what you set outside, the key does what your action bar says.
- **The ^ and "Do this first" are one action** (26.52.101, not checked in game yet): a click puts the step at the top, everything else
  stays after it, and the route says Custom route until it's done; then it's Auto or Shortest again by itself. Hold Ctrl (the ^ gets a line under it) and
  the step's quest is all of it.
- **Point at an area on the minimap** (26.52.96, not checked in game yet) and it says what to look for there: the quest, the count, who drops it, and
  which step it is. Areas over each other are each named, in their own colours, which the world map, the Flow Tracker and the Flow Router share.
- **Quests spread over a whole zone are done on the way** (26.52.95, not checked in game yet): the arrow goes by the steps that have one place, and the
  spiders that are everywhere come along: "Surgical Spidersilk 5/12" under "On your way". What's left of them comes last, before the hand-in.
- **An eye beside your step's mobs** (26.52.94, not checked in game yet): click the eye on a row in the Flow Tracker and Flow Look's key targets those
  mobs, with a sound when a named one shows. Click again: off. Several can be on at once (26.52.100): one key then
  targets the nearest free mob of any of them. Ctrl + click: only that one; right-click: every mob of its quest.
- **How long a drop takes you** (26.52.92, not checked in game yet): hold Ctrl over a mob your quest needs something from. Each mob that drops it says its
  chance, your time a kill and so how long one takes, the quickest first; the step says which to go for when it matters.
- **Your quests here, and what to drop** (26.52.91, not checked in game yet): Flow Quest Log opens on the zone you're in; one click on "This
  zone" shows them all. "Worth dropping (3)" beside it lists only the quests Flow would drop, wherever they are.
- **Ctrl over a mob** (26.52.90, not checked in game yet): the skill it needs to be skinned and how likely a point is, and what its kind has dropped for you
  so far. It learns both from your own skinning and looting.
- **Auto** (26.52.85, called Focus until 26.53.228, not checked in game yet): one tick and Flow picks the zone worth the most XP a minute at your level, finishes it before it
  leaves, skips quests far below you unless something needs them or you tick Low-level quests, and says why. Everything else in your log is parked with its reason, or
  safe to drop. The first row under Order and under Zones in the Flow menu.
- **Class training when it's worth the trip** (26.52.82, not checked in game yet): one row for all the spells waiting, with the best trainer, the way
  there and back and the minutes. Not worth a trip, it stays quiet and joins your route when you pass a trainer.
- **The Flow menu says what a click does** (26.52.81, not checked in game yet): a box to tick on each dungeon's row and its name for its menu, Map
  for how many zones zoomed out and steps zoomed in, what's really left in each zone you ticked, and a Flow Dungeon Map tab on the world map.
- **Gear sets you can see and change from your bags** (26.52.83, not checked in game yet): point at a set's icon and what it would put on lights
  up in your bags, with a list of what replaces what. Drag the icons into your order; right-click one for its pieces, name and more.
- **Reagents by the rank you have** (26.52.79, not checked in game yet): Flow reads what each spell takes from the spell itself. The seed your
  Rebirth has outgrown is sold, the one it takes now is kept, and with none left you're told what to buy, for how much and from whom.
- **Locked boxes** (26.52.79, not checked in game yet): your Flow key leaves them alone, and Flow says what opens each one.
- **A "!" you can trust** (26.52.77, not checked in game yet): the yellow "!" over a mob means it drops something that starts a quest, and now only
  when that's likely enough to kill for. Point at the mob for what, which quest and how likely. Questie's own line for the hopeless ones is
  gone from the mobs' tooltips too (26.53.65), with its "!" for drops off.
- **An upgrade you'd rather sell** (26.52.76, not checked in game yet): "Sell it, don't wear it" on a right-click in Flow Improvements, and it's
  listed on the auction house instead of put on. An upgrade worth 5g or more to you (2g while you save for riding) waits for that choice by itself.
- **The pouch, the keyring, and the cooldowns' own menu** (26.52.75, not checked in game yet): Flow Top Bar's bag slots have your
  profession pouch and keyring too. Right-click a cooldown icon for which way the row grows, its size and Flow Edit Mode, whose box now
  lies exactly over the icons.
- **One dungeon window** (26.52.74, not checked in game yet): Flow Dungeon Map has every dungeon at the left, its picture in the middle, and its
  quests or its bosses and loot at the right. Point at a boss or quest and the picture turns to its wing. A quest you take inside and
  finish outside says who has what you need, and where.
- **Prices that learn** (26.52.69, not checked in game yet): Flow Auctions asks what has earned you most, by what sold and what came
  back, instead of always going under the cheapest. A few of each stack go up a little dearer to find out if buyers pay it, and when a
  price stops working Flow comes down by itself. Point at a row's icon for why; `/flow pricing` for all of it.
- **Hand in before you leave** (26.52.66, not checked in game yet): the route no longer flies you out of a camp with finished
  quests to hand in there. They go first, with a stop at a merchant while your bags are nearly full, and the flight comes
  straight after. Your own pick and an open flight map still stay first.
- **Why it's here** (26.52.63, not checked in game yet): every step's card, and its tooltip with Ctrl, says why it's on your route and names
  each choice of yours it matches (a dungeon run, your zones, your quest log, Flow Planner ...). A step outside your zones says so,
  and how to change it. Click or point at a step.
- **Flow Buttons, a tab for each button** (26.52.57, not checked in game yet): its jobs with Flow's own marked, each job's options
  under it, what each press casts, its keys and when it shows, with a reset for that button; and *All buttons* for how many, where
  they go and how they look. The long right-click menu is a short one. Right-click a Flow button, or `/flow jobs`.
- **Hearthstone suggestions** (26.52.40, not checked in game yet): Flow works out which inn saves you the most travelling for
  the steps ahead of you, and says so on the boat's or zeppelin's step ("Set your hearthstone in Booty Bay when you get
  there") or with a step when you're there. One tick in the route menu turns it off.
- **Dungeon quests before the boat** (26.52.39, not checked in game yet): quests given close by for dungeons over the sea are
  taken before you go. (What else comes before a crossing is the order of the zones since 26.53.154.)
- **Dungeon quests over several wings** (26.52.39, not checked in game yet) show under each wing, with what's there.
- **Your quests by where you do them next** (26.52.37, not checked in game yet): Flow Quest Log puts each quest under the
  continent and zone of its next step, not where you took it, with a count on each heading ("Undercity: 3 (2 to hand in,
  1 later)"), its quests in from it. Click a heading to fold it.

- **What's on your weapon, in Flow Buffs** (26.52.28, off until you tick it; not checked in game yet): a stone, oil or poison
  gets a row of its own, with its name, the time left and its charges. Point at it for the weapon's tooltip.
- **A thin ring for the minimap, and a menu on it** (26.52.28, each off until you tick it; not checked in game yet): one line
  round the map in place of Flow's full frame, and Shift+right-click for the markers, the frame and its style.
- **Boss drops for your class only** (26.52.28, off until you tick it; not checked in game yet): in Flow Boss Drops, drops for
  your specs first, another spec's faded, and nothing your class can't use. All three from YourBIMpossible's pull request 80.

- **The route and Flow Auctions agree on what to buy** (26.52.30, not checked in game yet): everything your route sends you
  to the auction house for is on its list, "Buy 9 [Rockscale Cod]"; what you've bought comes off the step, which then
  sends you to the mailbox.

- **Read a quest in Flow Quest Log** (26.52.26, not checked in game yet): Text on a quest's row, or a step card's "Open in
  Flow Quest Log", shows the giver's whole text, what to do with your progress and the rewards beside the list. It
  follows the row you click and stays open until you close it.

- **Quests beside you first, and why one isn't on your route** (26.52.17, not checked in game yet): when the next step is a
  long way off, quests right where you stand go before it if leaving them would mean walking back; a trip you're already on
  isn't turned round. Open a quest Flow left off and one line says why and what changes it ("Mulgore isn't one of your
  zones"), once a quest. A zone you tick has its quests on the route within seconds.

- **Bags that stay clean** (26.52.11, not checked in game yet): Flow keeps a stack of your best potion of each kind,
  your best bandage (a stack with you, a stack in the bank), one food (26.53.11) and your best drink, and lets the weaker ones go;
  food that gives XP is kept while you level, whatever else you carry (26.53.190);
  quest items no quest of yours needs, spare quest starters and reagents nothing of yours uses go too, and library
  books become a step to the librarian. Nothing you can buy again is kept for a quest your route won't send you to (26.53.70). Each is a tick in Flow Seller's or Flow Banker's own menu (the cog); your own keep or sell choice still wins.

- **See Flow read prices, and post at this visit's** (26.52.9, not checked in game yet): at the auction house a bar shows
  at once how far Flow is reading prices, your bags' things to post first (green), then the market; each Sell row in Flow
  Auctions says "reading price..." with Post greyed until its price is read, then shows it. Chat says when Flow skips a
  read it did minutes ago; Read prices (or `/flow ah scan`) reads now.

- **Professions mode** (26.52.3, not checked in game yet): in the Flow menu, Professions, tick Fishing, any others or
  All my professions, and your whole route is raising them, up to 300, with no quests until you stop it: the nearest water
  your skill can fish, the trainer when you can train, what to gather, make and (if you tick it) buy. A violet bar under
  the Flow Tracker says it's on. And your usual route now tells you when a profession can be trained.
- **What a buff does, when you point at it** (26.52.18, not checked in game yet): Flow Buffs and the aura icons of Flow Unit
  Frames show the game's own tooltip, with the time left counting down.
- **Flow Buffs, your way** (26.52.2, not checked in game yet): right-click a buff for how many to show (4 to 32, or all),
  a list or icons in rows and how many to a row, the list's width, the icon size, which way it grows, your debuffs with
  your buffs or apart, and sort by time left; it changes at once, in a fight too, and the same options are in Flow Settings.
- **Flow windows open and work in a fight** (26.51.47, not checked in game yet): Flow Settings, Flow Buttons, Flow Edit
  Mode, every right-click menu and every Flow window open, move and take your changes while you're being hit; what the
  game locks in a fight (a key, a button's set-up, a game setting) is applied when it ends, and the window says so.
- **Buying for your route at the auction house, without the loop** (26.51.41, not checked in game yet): what you bought
  comes off the list at once (it counts while it's on its way by mail), a step never buys past what it needs ("You
  already have 2 of 2"), your press goes first in line even while Flow reads prices, and the button names the next
  step (Buy, Buy 2, Pay), greyed with its reason when it can't. Flow keeps a log of what it did there
  (`/flow buylog`, the diagnostics), and a loop or a stale row goes on its problems list by itself.
- **Picked zones that are done for now drop off the line of zones** (26.51.21, not checked in game yet): with
  "Finish each zone before leaving it" on, the Flow Router names the zone being finished and what comes next ("Finishing Desolace: 4 quests to go, then
  Thousand Needles": one at a time since 26.53.126). A picked zone with nothing left at your level is marked "done for now" in
  the Zones list and keeps its tick; it comes back by itself when there's a quest there for your level again.
- **Click-cast macros kept up to date** (26.51.20, not checked in game yet): Flow makes one character macro per heal,
  cure, buff you give others and resurrection ("F Thorns"), cast by name so it always casts your best rank, and keeps
  them right by itself out of a fight. Put each on its click in Key Bindings > Click Casting once; Flow tells you
  of each new one, and Flow Click Casting (a tab on your spellbook, 26.53.144) opens the game's window with them beside it. Flow Click Casting's cog: "Keep click-cast macros up to date".
- **"Add to my custom route" everywhere, and Ctrl for only this** (26.51.19, not checked in game yet): every place
  that adds to your custom route (a step's right-click menu, the step card, Flow Improvements, a dungeon's menu, Flow
  Quest Line) says the same, "Do this first" or "Add to my custom route". Hold Ctrl and it reads "Only this quest"
  (26.53.214): that's all of your route, and what you had waits behind it. The same with Ctrl+click on a Flow
  Router ^. And a step can be skipped for 2 levels ("Skip this step", then "For 2 levels"): it's back on the route by
  itself at that level.
- **Flow Look targets the rare by its whole name, and sets up its own macro and key** (26.51.11, not checked in game
  yet): type part of a name ("shadowstalker") and Flow puts the whole one ("Hatefury Shadowstalker") into the macro
  the first time it sees one. `/flow look` opens the Flow Look window: pick the mob, the spell and the key, then two
  steps (each ticked when done; since 26.52.97 one: click the Key box and press a key or mouse button) make the macro "Flow Look" and give it your key while it looks for something (26.52.103), so
  spamming the key targets the mob the moment it's in reach and casts. Flow says when your target is already someone
  else's. Flow Top Bar has a Look item: a shut eye when it looks for nothing, else who and the key.
- **Waylaid Crates, weighed in numbers** (26.51.10, not checked in game yet): a crate is sold empty unless a quest
  wants it or you'd spend its Merchant's Favor on recipes for your professions, and then the cheapest crates are filled
  first. Its reason says what it fetches empty, what filling it costs and what each Favor costs.
- **Kept things worth selling** (26.51.10, not checked in game yet): Flow Improvements names food, potions and things
  vendors won't buy that the auction house pays well for (Deviate Fish). You decide; Flow never sells them.
- **Caravans and other walking quest givers: when and where, from what you saw** (26.51.26, not checked in game yet):
  Flow notes each time you see a giver who walks a road, and which way they're heading. Their step says where they
  offer the quest ("offers it at 66.6, 37.4, heading south"), when they were last seen, and how long they took to come
  back by last time. A failed escort says why, when Flow can tell, and where to take it again.
- **Caravans and other walking quest givers: the right end, said plainly** (26.51.7, not checked in game yet): each
  quest's step names which end of the path it's offered at. If you find the group at the other end, the step says so
  and what's offered there. Once Flow has seen them go round, it says when they're next at your end. Two escorts on
  one road come in one trip.
- **A window's cog opens its own settings** (26.51.6, not checked in game yet): the cog beside Flow Router's title
  opens its settings there and then; every window's cog alike (since 26.53.210 in a menu on the window; before, in the game's Options).
- **Flow Top Bar items with options of their own** (26.51.5, not checked in game yet): right-click any item. Bag slots
  to drag bags on and off, and the game's bag bar hidden; click the hearthstone's icon to hearth; durability lists
  each item with a repair estimate; click Friends online or Guild online for those windows.
- **Where to send a problem, everywhere** (26.51.4, not checked in game yet): `/flow report`, Flow Feedback,
  `/flow help` and the end of Flow Settings all point at [the issue forms](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose).
- **Your bag marks and Flow Auctions' Sell list agree on what to post** (26.51.2, not checked in game yet): one rule,
  what one sold leaves after the cut and the deposit must beat a vendor by a tenth; the Sell list scrolls. Post waits
  for a fresh price before it posts (0.35.1053). What's held for a look at its price is listed or a vendor's after it
  (26.53.8).
- **New version numbers** (26.51.1): the year, the week and a count within the week. 26.51.1 follows 0.35.1053.
- **Flow Top Bar's clock** shows server time, local time or both (0.35.1052, not checked in game yet).
- **Flow's settings as sub-pages in the game's Options** (0.35.1046, not checked in game yet; thanks, YourBIMpossible):
  under Flow in Options > AddOns, a page for each subject. `/flow settings travel` opens one.
- **Buttons 2 to 4 change with your form in a fight**, and a **swing timer** runs along every press (0.35.1044, not
  checked in game yet).
- **Get my XP bonuses** (0.35.1030, not checked in game yet): one tick in the route menu puts the Cozy Sleeping Bag's
  quest chain, Well Fed food to cook or buy, and a quiet reminder to lie in the bag on your route. What it has you cook
  or buy is kept from Flow Seller, as is anything a route step makes or buys for you (26.52.4).
- **Buying your way up a craft** (0.35.1026, not checked in game yet): with "Push to the cap" and Buy what's
  missing at the auction house, Flow plans what to learn, buy and make, and the cost. Button 1 opens your Cooking window when the route asks (0.35.1029).
- **Flow Price Ladder** (0.35.1027, not checked in game yet): post a herb in stacks at stepped prices, one press a
  rung, and Flow learns the price it sells at. Bind-on-equip greens go to the auction house when it pays (0.35.1015).
- **One Flow Edit Mode** (0.35.1018 to 0.35.1023, not checked in game yet): right-click a Flow button, Flow Edit
  Mode, and drag anything Flow shows; Ctrl + wheel sizes it; click one for its options.
- **Flow Top Bar and Flow Unit Frames** (0.35.979 to 0.35.1022, each off until you tick it, not checked in game yet):
  XP and reputation strips, one bag button, the minimap in the bar with mail, calendar and add-on buttons; unit
  frames you set up from Flow Edit Mode.
- **A bank that's sometimes an auctioneer** (0.35.1012, not checked in game yet): bank steps go on to a real bank;
  right-click a bank, trainer or repair step for "Not here: use another".
- **Choose what any press casts, for any situation** (0.35.990 to 0.35.996, not checked in game yet): Flow Buttons
  shows every press for Cat Form in a fight, Bear Form out of one and the rest; a chosen spell swaps with what the
  press had. Your fight spells stand in order, each kind in its place (0.35.983, 0.35.988).
- **Every place a quest's mob can be, and the path it walks** (0.35.986, not checked in game yet), and a collect
  step names who drops it (0.35.984).
- **Dungeons** (0.35.928 to 0.35.972): Flow Dungeon Quests shows how far you are with every dungeon and puts one on
  your route; Flow Dungeon Map opens in one press on the quest you need next; levels are the game's own.
- **The route keeps its word** over a flight, a crossing, a `/reload` and a logout; a quicker way is taken by itself
  after a 5-second countdown you can cancel (0.35.852 to 0.35.1033).

Older news (Flow Quest Log and Flow Quest Line, escorts, rival quests, the recipe book, Flow Auctions' Market view,
`/flow feedback`, a first rotation for every class, and the rest) is under Features below and in
[docs/FEATURES.md](docs/FEATURES.md), each with its version.

## Features

### Combat
- **Rotation helper**: an icon shows the spell to press next, and the matching action bar or
  stance bar button glows. The border colour says why: green attack, light blue buff, gold heal,
  fast gold pulse heal now. A big cooldown timer sits on the icon (and, when it suggests
  re-casting a buff, the buff's last 30 seconds in light blue), and a crossed-swords badge on
  its right shows auto attack is on. A line by the icon always names the spell the press casts
  ("Wrath", "Regrowth on Beryl").
- **Auto attack at the pull**: with a new enemy targeted and no fight yet, the first press of
  your key turns auto attack on (the game's own Start Attack: on, never off), and your opener
  comes with the next press. WoW: Forever doesn't start it when you cast, and the key can't
  change once the fight is on. A switch in the settings; one enemy can be left out
  (`noAutoAttack`).
- **The queue: four things on one key.** Left of the icon, each a little smaller, sit the
  three things your key casts with a modifier held, the modifier written above each: **CTRL**
  your second attack (Moonfire beside Wrath; between fights the next way to heal up, or the
  shown heal or buff on your friendly target), **SHIFT** your quickest heal on you, **ALT** your
  healthstone or healing potion (without one, the spell that holds or stops your target), and
  **C+S** (Ctrl and Shift together) another spell Flow may ask for in the fight, so its
  advice is on a key and not only on your bar. Hold
  a modifier and its small icon is ringed green, on every Flow button (with "Show the modifier's
  spell on the big button" ticked, the big icon becomes that spell too). In a fight they are all set at the pull;
  the one Flow advises pulses gold. A class says what its fights use (`fightKeys`). Each small
  icon shows its cooldown (the game's own sweep and countdown, so it works in a fight), goes
  grey when it can't be cast and red when out of range. Point at one (26.53.302, not checked in game yet) for the spell's or
  item's own tooltip, then the press by its key, who it goes on and why; hold Ctrl for the rest.
- **Cast button and key**: click the icon or press your Flow key to cast the suggestion. Set the
  key in `/flow settings`; it warns you about conflicts and never changes your own key bindings.
  In combat WoW freezes what a key casts, so at the pull Flow locks it to a real attack (a seal
  if none is up, then Judgement or Crusader Strike), never a heal. Ctrl, Shift and Alt + key cast the queue's three (above), in fights too.
  To move it: right-click it, Edit buttons, and drag it; the mouse wheel over it resizes it. While a swing spell
  waits for your next swing (a druid's Maul), the button blinks red, as the action bar does.
- **The auto-attack badge** beside the target button shows the game's own Attack picture for
  your form, edged in your weapon's quality colour, and glows inside while you're swinging.
  Click it to turn auto attack off: it stays off until your next attack. It's there as long as an enemy is targeted,
  auto attack is on or you fight, and so is button 1 (26.53.100).
- **Flow Meters** also count damage taken, interrupts, dispels (curses, poisons, diseases and magic taken off, and with which spells) and deaths (right-click the meters). **Flow
  Deaths** shows who died and, for each, the game's own record of the death as a table (what hit
  them, who, how much, the health left) and a health graph; hovering one lights up the other
  (`/flow deaths`).
- **Flow Whispers**: every whisper you get or send (Battle.net ones too) is kept for that
  character, the newest 300, through reloads and logouts. After a reload the last few from the
  past day go back into your chat window under a grey line; `/flow whispers` lists them all.
- **From stealth** (druid, Cat Form): out of a fight with an enemy targeted, Flow suggests
  Prowl; in stealth the target button opens with your best opener (Ravage, Pounce, Shred or
  Rake), then goes on to your usual attacks.
- **Combo points on the nameplate**: small dots under your target's health bar, green when a finisher is ready, else in the
  game's own combo colour (`/flow combo`).
- **Flow Cast Bar** (26.53.272, not checked in game yet; off until you tick it: `/flow castbar on`): your casts and channels in place of the
  game's own bar. Its blue end is when your next press already counts: from the line on the game keeps a press and casts it as soon as it can,
  the whole bar turns blue, and the spell that waits stands at its end (in grey: pressed too early). Right-click it for its choices, drag it
  in Flow Edit Mode. An error, or switching it off, brings the game's bar back.
- **A whole batch on one bar** (26.53.290, not checked in game yet): make ten of something and Flow Cast Bar says "Charred Wolf Meat 3/10" and "21s left"
  for all of them (26.53.303), with a thin line along its foot for how far the whole is. It stays up between two and says "Stopped at 3/10" if you move.
  Its choices are a tab of Flow HUD (`/flow hud castbar`, 26.53.292), with a sample that runs by itself. With the game's cast bar, or "Whole batch" unticked in its right-click menu, **Flow Crafting Bar** says the same under your cast bar; drag and size it in Flow Edit Mode.
- **Flow Cooldowns** (on unless you untick it, under Your easy key): your one cooldown display. It
  stands by itself, wherever you drag it, with a face for each of your spells on a cooldown of its own,
  soonest ready first, with the seconds left (`/flow cooldowns`). A spell whose effect is on you (Prowl
  while you're hidden, Evasion while its buff is up) shows "on" with a green edge instead, chosen for
  every class by what the spell is for (`/flow comingback` lists them). Right-click a face for its
  options (26.52.75): show or hide, which way it grows, its size, Flow Edit Mode. To move it when nothing is
  cooling, right-click a Flow button and choose Flow Edit Mode: it shows greyed, ready to drag. Point at a face for the spell's tooltip and the time left; left-clicks go through it. (Until 0.35.847 a second display, Spells coming back, hung beside button 1.)
- **Which spells take you out of a form** (druid): Flow watches your casts and learns, for each
  spell, whether it kept you in Bear or Cat Form or took you out. The spell's tooltip says so
  ("Flow: takes you out of Bear Form", "Flow: keeps you in Bear Form and Cat Form", or not seen
  yet); a form's own abilities say so from the start. `/flow forms` lists them.
- **Target button and self button**: Flow's icon is the target button (attacks on an enemy;
  heals, buffs and cures on a friendly target and your group). The self button
  (`/flow selfbutton on`, a key with `/flow selfkey Q`) is a second, blue button for you: your
  heals, food, bandage, cures, buffs, weapon stones and oils. By default it's docked under the
  target button as one block, with Shift, Ctrl, Alt and C+S written once between the two rows;
  in edit mode the mouse wheel over it gives it a size of its own, and dragging either one moves the
  pair. Both have the same edge and size, and a cast bar along the bottom. With nothing due the
  self button goes away, like the others (its key still casts what it would show). Tick "Button 2
  always shows its key" (or Always show on its right-click menu, the same thing) and it stays, dim: your stealth spell where your form allows it (a
  rogue's Stealth, a druid's Prowl in Cat Form; its cooldown counting down on
  it), else its own spell. Every Flow button and small icon shows the cooldown sweep and the time
  left of what it casts.
  After a kill, with nothing to fight, button 1's key rests you: the first of what's due about you (the
  drink when your mana is low, food or a bandage when you're hurt, your heal, a buff that's off), and button
  2 the next, so the top buttons fill first ("Button 1 rests you after a fight"). Where the game hides your
  mana, Flow counts the spells you cast; low on mana, food and drink come before a heal spell.
- **Fight tuning from your own fights** (Flow Settings, Your easy key: "Tune heals from your own fights"):
  Flow keeps slow averages of your fights against 1, 2 and 3+ enemies (how often they got dangerous, how
  often a heal with a cast time got cut off, how a heal after War Stomp went). Where fights go badly it asks
  for heals sooner; where cast heals get cut off, an instant heal first (and War Stomp first while that
  works). Nothing changes until 5 fights or casts say so. `/flow adapt` shows the numbers, `/flow adapt reset`.
- **Set up your buttons in one place, Flow Buttons** (0.35.843; a tab for each button since 26.52.57, not checked in game yet):
  right-click any Flow button, *Set up this button*, or `/flow jobs`. Its tab ticks its jobs, Flow's own marked "Flow suggests",
  each job's options opening under it: Fight (attacks, interrupts, stuns, roots: anything you use in a
  fight), Heal (each Heal button on a friendly target, else you, or on whoever your mouse is over), Cures, Buffs, Rest (eat, drink, bandage) and Out in the world
  (your route's things to use, looting and skinning, gathering, fishing and reeling in). Any job on any button; one job on two buttons splits
  its spells, the easiest press first: button 1's key, button 2's key, then each one's Shift, Ctrl,
  Ctrl + Shift and Alt (rare ones like Rebirth or a potion on the last two; what you fight with goes on Alt before Ctrl, below). A tick, off at first, keeps a job
  on one button instead ("A job is on one button only", 0.35.977: ticking it on another button moves it there;
  Fight, and Heal on whoever your mouse is over, can always be on several). A class's own buffs (a paladin's blessings, seals,
  aura, Righteous Fury) belong to the Buffs job. Button 3 or 4 can take "Flow Look's key" as a job (0.35.978,
  not checked in game yet): its key targets the mob your step names, its other spells stay on Shift, Ctrl and Alt. "Only these jobs" keeps a
  button's empty presses empty; off, they take the next most useful spell of another job (never a
  fight spell on a button that doesn't fight). Button 1 is the Flow key: it always fights, and its key
  is Flow's own pick unless you choose. Under the jobs are what its key and its Shift, Ctrl, Alt and Ctrl + Shift cast, in any
  form, its two keys, Swap with another button and when it shows; "Reset to Flow's" puts back this button's jobs only. The last tab,
  *All buttons*, has how many, where they go, the same buttons on every character, how they look, and "Reset every button to
  Flow's": Flow's own for your count and role (a healer's second button heals the group). Each number
  of buttons keeps its own set-up. A right-click on a button is a short menu: its jobs, the reset, and the way there. Also `/flow jobs`, `/flow jobs swap 2 3`,
  `/flow jobs buffs 3 on`, `/flow jobs default`, `/flow jobs print`.
- **Buttons that stay while you use them, and go when you don't** (0.35.948, not checked in game yet):
  food, a bandage or a drink after a fight is on the key of the button with the Rest job (it was a small
  Alt icon on a button that didn't come up for it; the key's own spell waits on a free press meanwhile).
  A button up for something that's due goes away when it has been shown 30 seconds and you haven't pressed
  it, and comes back at a fight, when you leave a city or inn, when something else is due, or when you press
  its key. A buff of yours that's off out in the world, and a quest's item where you use it, keep it up for as long as they're due (26.53.41,
  not checked in game yet). Every press of buttons 2 to 4 keeps the button 7 seconds from that press. Each of buttons 2 to 4 has one choice on its
  tab in Flow HUD, Buttons: hide with nothing to do (as it comes), stay while something is due, or
  always show
  (`Modules/Rotation/ButtonsStay.lua`). The diagnostics say after every fight whether food was offered, on
  which press, or why not ("rest after a fight", `Modules/Rotation/RestWhy.lua`).
  A buff of yours that's off is on its button's key while it's off, each one in turn (Mark of the Wild, then
  Thorns), and so is one that someone in your group near you lacks, cast on them; a cure for what's on you
  keeps the key first (0.35.956; the diagnostics' "your buffs" say what was read). Food and drink are
  offered on a class whose rotation isn't in use too.
- **Buttons you can count on after a fight** (0.35.875 to 0.35.879): a click on any small icon casts its
  press (a heal on a friendly target, else you). A button whose job is healing or curing keeps its key in a
  form ("In a form, a heal button's key waits until your health is critical" brings back the wait). When a
  fight ends, every button stays up for a few seconds with its small icons, and each heal or bandage you cast
  keeps them up and starts the time again from when it lands ("Keep the buttons up after a fight while you
  heal"; AfterFight.lua). Each spell keeps its press (button 1's presses are your class's own for your form;
  the others go back where they first were). Flow Buttons has a Casts column: click a press to give it the spell
  you want for the situation you're in: your form (the game's own: Cat Form, Bear Form, a stance, No form; hidden by
  Prowl or Stealth is its own) and in a fight or out of one. A press casts your choice for that situation, else
  Flow's default, nothing else (0.35.990; docs/BUTTONS.md); right-click for Flow's default again (per character;
  /flow buttons pins, /flow buttons situations). A change of form in a fight swaps button 1's presses to yours, and since 0.35.1044 buttons 2 to 4's too ("Change the key with your form in a fight"; before, they kept what they
  had at the pull, 0.35.910). A **swing timer** runs along the top of every press while you fight in reach of your target (Flow Settings, Your easy key: "Swing timer on every press", 0.35.1044). The thin **cast bar** along a press's bottom turns blue when the
  game will keep a press and cast it next, also at the end of the global cooldown, and the kept spell's small icon
  stands beside it; in grey, the press came too early ("Show what's queued to cast next", 26.53.62). In a fight no press holds
  a spell the game won't cast there (Prowl, Stealth, and any it answers "You are in combat"; NoFight.lua). In a form
  Flow has no spell list for (Aquatic Form, Travel Form, Ghost Wolf) no press holds a spell that would take you
  out of it, unless it's that button's own heal or cure or you pinned it (FormsNoList.lua).
- **Edit buttons, as the game's Edit Mode does it** (0.35.858): right-click any Flow button and choose
  Edit buttons (also in Flow Edit Mode, the Flow menu's Buttons and `/flow jobs`). Every button shows, an
  empty one too, with its number, key and jobs under it; the small Shift, Ctrl, Alt icons and the cooldown
  row show greyed; drag any of them, and the mouse wheel over a button sizes it. **Flow Buttons** opens
  with it: how many buttons, where they go, the small icons' tick, each button's two keys (click and press
  one: it's proposed, and saved when you click Save; right-click clears it), Swap, Back to the default
  (asks once more) and Done. Right-click a button for its jobs and Only these jobs. Closing Flow Buttons
  (Done, its X or Escape) ends edit mode and the empty buttons go: no separate switch. Not in a fight (the
  game won't let the buttons move then); a fight starting ends it, any drag finished where it is. Flow
  Settings' Easy keys has the same two keys for buttons 1 to 4, with "Add a button".
- **Fight presses by kind, kept where they are** (0.35.988, not checked in game yet): every fight spell has a
  kind (opener, builder, finisher, debuff, filler, cooldown, hold, interrupt, gap closer, escape, defensive),
  the same for every class. Button 1's key: the opener, then the builder; its Shift and Alt: the debuffs to
  keep up; button 2's key, Shift and Alt: the finishers; the rare kinds on Ctrl and Ctrl + Shift, never Alt
  (26.53.313: your thumb lands on Alt; before, Ctrl and Alt were the other way round).
  Each keeps its press (saved per character and form) until you untick "Keep my fight presses where they
  are"; each press's tooltip names its kind. A spell your form can't cast (Feral Charge needs Bear Form) is
  on that form's presses only.
- **Fight spells best first on the easiest presses** (0.35.983, not checked in game yet): with Fight on
  several buttons your fight spells go Q, E, Shift + Q, Shift + E, then Alt, Ctrl + Shift and Ctrl, the
  highest priority on the easiest press; button 1's key holds the first for the fight, for every class
  (from the class's own list where its first rotation is off). The one to press next is ringed in orange:
  a damage over time still on the target steps aside. Warlocks and hunters can have button 1's key send
  the pet as the cast starts (a macro of the game's, off until ticked). All three in Flow HUD, Buttons, with Fight.
- **A third and fourth button**: where they sit: a row under the target button (the self button beside
  them), a column, beside the target button, two pairs, or free (dragged in edit mode). Like the first two, the key
  casts the first of its jobs' steps and Shift, Ctrl, Alt and Ctrl + Shift with it the next ones, shown
  as small icons beside the button.
- **Hold Ctrl, Shift or Alt to see every Flow button**: out of a fight every button shows, each with what that press casts, the real ones, even
  one with nothing to do now (button 1 with what its key casts at the pull); let go and the idle ones go
  again a moment later, every button's small icons with them (button 1's too, since 0.35.858). Moving
  them is edit mode's (above).
- **Flow Edit Mode** (`/flow edit`, or the arrow's right-click menu, Show): everything Flow can
  show turns on at once with a box over each; click Hide on what you don't want. Done keeps it, Put back
  returns everything to how it was. It also shows a sample where the game's roll window comes up, to
  drag (below, "Move the roll window"). Its Edit buttons ends it and opens the buttons' own edit mode, where
  a right-drag pulls the self button out of the Flow button (and dropping it back in puts it away).
- **Heals go where you'd expect**: every heal on every button (the self button's presses, the target
  button's Shift heal, button 3's heal) goes on a friendly player you have targeted, else on you. Tick
  "Heals on whoever your mouse is over" on a button's right-click and its heals go there instead.
- **Right-click any of Flow's buttons** (out of a fight) to set it up (above); Free undocks every
  button, the self button too. A right-click never casts.
- **First time with Flow**: you start with one button. When it first appears (your first enemy targeted
  or fight), Flow Buttons asks how many buttons you'd like (one, two or three), then has you press a key
  for each, one after another (Escape skips one). Once per account.
- **Buffs for your group**: out of a fight, the button with the Buffs job casts your buffs straight on
  whoever in your party lacks one: Mark of the Wild for everyone, then Thorns for everyone (26.53.4), one person a
  press, their name under the button. Low on mana it stops and says who's left. When the game refuses one as weaker than what they have, Flow moves on to the
  next buff or person.
- **Craft the right amount**: on the profession window, Flow says how many to make to reach your
  target, with a Make N button for exactly that many, and tells you when to stop.
  When your bags hold less than that, the line under it says why ("4 now; 3 more Tangy Clam Meat are in your bank."). In a
  form that forbids crafting, a click on Make takes you out of it first (26.53.90, not checked in game yet); bandages are made in your form.
- **Past your goal**: once a crafting profession is right for your level, the profession window still
  says what your bags make for more points (to your training cap), what that costs a point and what
  else wants those materials. Its Aim button picks per profession: keep pace with your level, use what
  you carry (the default), or push to the training cap (the route then plans the materials).
- **`/flow report`**: a short problem report to copy out of the game (version, class and level,
  Flow's checks on itself, failed self-tests). Nothing is sent, and it never has your name or realm.
- **`/flow feedback`** (Flow Feedback): pick a problem, a suggestion or an idea, type a few lines, and get one block
  of text in Flow Copy to paste into an issue. Nothing is sent; your name, emails and file paths are taken out.
- **Flow Copy**, the window every text to copy opens in, selects it all and says under it how copying stands: "Selected. Press Ctrl+C.",
  then "Copied: 42 lines" once it saw you press it. If the keyboard or the selection is gone it says so; a click on the text or
  "Select all" puts it right (26.53.120, not checked in game yet).
- **Copy chat text**: `/flow chat copy [n]` puts the main chat window's last lines in Flow Copy. A Copy button on
  the chat window and clickable web addresses in chat are in Flow Settings, On your screen (off at first, not
  checked in game yet). From YourBIMpossible's pull request 61.
- **Dungeon levels from the game** (0.35.957, not checked in game yet): a dungeon's level range is the one the
  game's group finder lists, kept for when it doesn't list it and shared between players; Flow's guess from the
  dungeon's quests only when the game never has. `/flow dungeonlevels` shows each with where it came from.
- **Last run and bosses beaten** (dungeon entry): walking into a dungeon, Flow says how long your last run there
  took and, coming back mid-run, which bosses this visit has beaten. **Flow Boss Drops** (off at first, not
  tested yet: Flow Dungeon Map's cog) shows a boss's drops during its fight, from the game's boss event or as you target the
  boss in a fight; a second tick keeps to what your class can use (26.52.28). From YourBIMpossible's pull requests 60 and 80.
- **A plan of the dungeon, and its guide**: where the game has no map of a dungeon (on WoW: Forever,
  none), Flow Dungeon Map draws a plan from where things stand inside: the bosses as numbered skulls in
  the order you meet them, gold marks for what your quests need, ! for who gives a quest inside. Under
  it: the bosses in order and your quests there with what each needs.
- **A dungeon's bosses and their loot**: beside the picture, Flow Dungeon Map lists the dungeon's bosses in
  the order you beat them (learned each run), each with what it drops: the game's names, icons and
  tooltips, your spec marks (better or worse than what you wear), "Quest" for what a quest of yours needs,
  how many you carry, and drops the game gave you that the list didn't have.
- **Where the bosses stand** (26.53.47): pointing at a boss of that list, one of its drops or a quest that needs it turns the
  picture to its floor and circles the spot; a click keeps it. The floor's bosses are small skulls with the list's numbers: point
  at one and its line lights up, click it for its loot. Beaten this run: dimmed. A rough spot has a wide, faint circle and says
  "about here"; a boss that can stand in several places has a circle at each; one Flow has no spot for says so. 193 bosses in 19
  dungeons, from EzWoW Dungeon Route Guide ([THIRD_PARTY.md](THIRD_PARTY.md)); not Scholomance (the game's picture is of another
  building) nor WoW: Forever's new dungeons (no picture).
- **Boss tables, notes and drop chances** (0.35.874): each boss on Flow Dungeon Map is a small table: its name,
  Flow's own short note on how to beat it (click to copy it with Ctrl+C, Party / Raid to say it in your group's
  chat, right-click to edit it: your words are kept for the account), then its drops indented under it in
  columns: item, slot, drop chance and how much better it is than what you wear. "For:" ticks the specs
  it's judged for (a tick box for each of your class's, any number, at least one; it starts at your role; the
  Upgrade column says for which spec, 0.35.962), "Upgrades only" hides what's better for none of them. Drop
  chances are learned from the corpses you loot (a count until there's enough, never a made-up number; off by
  default, not tested yet: Flow Dungeon Map's cog). Notes so far for the dungeons up to Maraudon.
- **A dungeon drawn as you walk it**: where the game has no picture of a dungeon, Flow Dungeon Map
  draws the squares you've walked through in it (kept for all your characters, more each run),
  with you and the bosses you beat marked. It needs the game to say where you are inside.
- **The Flow Tracker inside a dungeon** (0.35.916): one group under the dungeon's name: every quest in your log
  done there with its objectives' counts (done ones tick off), the next boss, and drops of the bosses ahead that
  are better for you or that a quest of yours needs. Click it for Flow Dungeon Quests, Shift-click or click the
  boss for Flow Dungeon Map: in a fight too. Leaving with one of its quests not done, Flow says so
  ("Blueleaf Tubers isn't done: 3/6 Blueleaf Tuber"). Off with a right-click on the Flow Tracker's title, In a dungeon. `/flow dungeontracker`.
- **What's left before you leave a dungeon** (26.52.120, not checked in game yet): going in, Flow says once in chat what your
  quests want in this wing, the things that lie there to pick up first. When the wing's last boss is dead, when you begin your
  hearthstone or a teleport, when your group breaks up or you come out, and something of yours is still in there, **Flow Dungeon
  Reminder** says what, and where when that's known. It waits for a fight's end and stays until it's done or you close it. The Flow
  Tracker marks the same rows. A wing with something left stays on your route. Flow learns where things lie in there by the
  game's own name for the place, and shares it if you share places. `/flow dungeonleft` shows it again; off with a right-click on the Flow Tracker's title, In a dungeon.
- **Flow Dungeon Map in one press, on the quest you need next** (0.35.928): inside a dungeon, the map button on
  the Flow Tracker's title bar and on the dungeon's line (or your key: "Flow Dungeon Map" in Flow Key Bindings,
  `/flow bind`, or the game's Key Bindings under Flow) opens Flow Dungeon Map, and again closes it, in a fight too.
  It opens on your next quest there: a bar across the map says what's left and the boss that drops it or that it
  asks you to kill, when Flow knows; its marks and that boss are lit. Boss on a quest in Flow Dungeon Quests, or
  Shift-click on its line in the Flow Tracker, shows that one.
- **Flow's windows in a fight** (0.35.916): the Flow Tracker's rows, Flow Dungeon Quests and Flow Dungeon Map
  open, scroll and click in a fight. Right-click menus still wait until the fight is over (said in the tooltip);
  "Flow's menus open in a fight" (On your screen) lets the windows' menus open in one. The buttons' never do.
- **Flow Dungeon Quests**, part of Flow Dungeon Map's window (26.52.74): every dungeon on the left, and every quest Flow knows for the one you pick: in
  your log, to pick up before you go, starting inside (one that starts from a drop in there says not to
  leave without it), later, not for you. Each dungeon says how far you are with it ("2 of 4 quests done", how many
  are in your log, how many you could get now) and has a box that puts it on your route (26.53.7), and says how far below or above you it is (26.53.10). A click on a quest opens its quest line. Two filters over
  the list, My dungeons and My level, show only those; with neither it's every dungeon. The one
  you pick says this run's count on its own line and has the same tick, "Add this dungeon to my custom route"
  (hold Ctrl: only this dungeon), and a waypoint to its entrance
  (`/flow dungeonwindow`, or the Dungeons section of the arrow's menu). From YourBIMpossible's pull request 48.
  It also shows this visit and your runs (0.35.972): the bosses you've beaten this visit, your last run there
  and how long your runs take; nothing for a dungeon you've never run. A Flow Dungeon Map tab stands on the
  game's group finder (0.35.968) and on the world map (26.52.81).
- **Flow Dungeon Map**: the game's own map of a dungeon in a Flow window (`/flow dungeonmap`, the world map's Flow button menu, or a
  dungeon's menu): each floor on a button, the bosses the game places on it as skulls, and you when
  the game says where you are inside. It says in words what the game doesn't give. Where the map list
  has no dungeons (WoW: Forever), Flow looks for each dungeon's picture in the game's own files once a
  version and shows what it finds, every floor whose picture is whole (up to 20); the diagnostics say which it found, and for a dungeon without one, the names it tried.
- **Professions mode** (26.52.3, not checked in game yet): the Flow menu's Professions section, right after Route. Tick one
  profession, several or All, and the route is a plan to raise them and nothing else, for this character, until you stop
  it (the bar under the Flow Tracker, the top of the Flow menu, `/flow prof focus off`). Steps go where the profession
  needs, whatever your level, marked "(High Level Area)" when a zone is well above you. When one is capped until a
  level, Flow tells you. Your custom route and your usual ticks wait untouched. Below it in the same section: how
  profession steps fit into your usual route (off, or on the minimap only, the route, a needle, a small arrow, an echo).
- **How to fish here when your skill is too low** (26.53.61, not checked in game yet): a food or potion you carry, a lure you carry,
  or one sold near you, with how much it gives and for how long, on the Flow Router's Fishing tab;
  the fishing button offers the food before the first cast. Whether this game counts such a bonus isn't seen yet: Flow says
  so, and learns it from your catches.
- **Where to fish** (26.53.96, not checked in game yet): the best place to level is the one where your next points come soonest, the
  trip, the casts and what gets away counted; the best catch is what an hour there brings, by your own catch or, as a guess, the first
  game's records at today's prices. A lure is bought on the way only when it saves more time than it takes. When the next tier can be
  learned nearer than the water, that comes first. Flow
  remembers each place you catch something, for all your characters; before that it goes by where fishing trainers stand
  (said to be a guess) or names a zone where any water does.
- **Flow Crafting Plan**: your crafting professions in the order to work on them, each step set
  against what you've saved in your bags and bank: ready, ready in part, short, or a recipe to
  learn first (the "Crafting plan" button in Flow Professions, `/flow craftplan`). A recipe to learn says who
  teaches it, its price and the skill it needs, once you've opened that trainer (pull request 59). Materials are
  kept only as far as the plan and the guide need them; the rest is sold.
- **Flow Batch**: a tab on any profession window (smelting, curing hides, bandages...) lists
  everything your bags hold the materials for, with how many you can make. Tick the ones you
  want, leave the count empty for all you can or type a number, and press Make once per recipe.
  Under Make, "Almost: what you're missing" (0.35.973) lists recipes at most two kinds of material short, or
  short only of things a vendor sells, with how many and who sells it. A tick (off; not checked in game yet)
  adds "Used in" lines to a material's tooltip.
- **Recipe book**: every profession window you open, your own or one another player linked in
  chat, teaches Flow what each recipe is made from, for all your characters. Someone else's
  window is never taken for your own recipes. Flow also comes with a shared book of what other
  Flow players have seen (`Learned/Recipes.lua`), and you can add yours (docs/SHARE-PLACES.md).
- **Flow Actions** (same key, out of combat, at your route step): at a fishing spot it equips
  your Fishing Pole, puts on your best lure, casts, then reels in when the bobber splashes; at a
  mining or herb step it turns on Find Minerals / Find Herbs and gathers; when you leave it puts
  your weapons back. A tauren's Cultivation (a cast on WoW: Forever) is watched first: `/flow cultivation`
  says what the game tells of it (its words, cast and cooldown) and what each use did; with a herb in front of you and it ready, the key casts it (a copy to gather too, every 15 minutes, once per herb). Upgrades in your bags: it equips them (first, when you target an enemy).
  A kill you have targeted: it loots it, then skins it when the game says it's skinnable and
  you have Skinning (or gathers from it, where Herbalism, Mining or Engineering can). A dead
  friend targeted: it casts your resurrection. A quest's item at its step: it uses it.
  A living friendly player targeted (in your group or not): your buffs for others, then a
  heal when they're hurt or in a fight, with mana to spare.
  Click healing (the game's Click Bindings): hold Shift, Ctrl or Alt over a party frame and a
  card by the cursor says what each mouse button casts ("LMB Regrowth", "RMB Rejuvenation"). A click binding keeps
  the rank it was given, so Flow keeps a macro for each heal, cure, buff for others and resurrection ("F Healing Touch")
  that always casts your best rank, to put there once (made and kept up to date by itself out of a fight; `/flow clicks
  macros` makes them now). What still casts an old rank has a row in Flow Improvements: a click on it puts it right, or opens
  the game's Click Casting with the macro to put there beside it. Flow Click Casting, a tab on your spellbook, opens the same: the game's window, and a
  small panel that says whether every click casts your best rank. `/flow clicking` shows the panel by itself.
  Crafting: campfire, open the profession, make exactly enough; by an anvil, forge or cooking
  fire with something to make, it opens Blacksmithing, Smelting or Cooking. Things to learn in your bags
  (recipes, scrolls): it learns them. About to fight (a kill step, or just
  after a fight): elixirs and scrolls, a stone or oil on your weapon, then food that makes you Well
  Fed. By a WoW: Forever campfire: place the camp objects you carry (a tent, a lute...), then sit
  for the camp buffs (the key sits you down; stay a minute); party members running Flow say which
  objects they could add. One press per step.
  `/flow action` shows what it would do.
- **Healing items**: low in a fight, Flow's icon shows your healthstone, then your best healing
  potion, when it's on one of your action bars (press it there: it glows). After a fight the key
  recovers you: bandage (the smallest that fills you), then food, then a heal spell by default,
  and drinks when you're at half mana or less (also while you eat). With fights ahead and no
  Well Fed, Well Fed food comes first. Right-click the Flow key to change that order, turn steps
  off, or use your lowest bandages first.
- **Status icons** above the Flow key, between fights only, instead of chat lines: by a campfire,
  what your group can add to the camp. Hover for details.
- **Auto-repair** at vendors who repair (Options, on by default), after Flow sells your junk.
- **Worn gear**: under 20% durability an anvil shows above the Flow key (hover: the item and the
  nearest repair vendor Flow knows) and the route gets a Repair step. When a service is far away,
  Flow says if your hearthstone then a run looks clearly quicker (an estimate; it never uses it
  for you).
- **Buffs while questing**: keeps your seal, blessing and aura up; quiet in cities and inns. A buff that's off is on the plain key of the
  button with Buffs, on screen, until you cast it, before a quest's item, loot, a snack or an elixir (26.53.41, not checked in game yet).
  Remembers what you cast when the game hides your auras.
- **Heals when your health is hidden** (WoW: Forever hides it from add-ons): the game's own
  red low-health warning triggers your fastest heal; after any fight of 6 s or more a heal is
  offered for 15 s. Where health is readable, heals are timed so none of it is wasted, with an
  emergency heal when you'd die before you could react.
  Out of a fight the prompt clears as soon as your health is full: the game still says when
  your health changes, and six seconds without a change mean a full bar.
- **Break free**: stunned, feared or rooted, Flow suggests the spell that gets you out (Will to
  Survive / Every Man for Himself, Will of the Forsaken, Escape Artist, Blessing of Freedom).
- **Stop a cast**: your target starts casting within 8 yards, Flow suggests War Stomp (tauren).
  Classes add their own interrupts to `ns.rotation.INTERRUPTS`.
- **Druid: Entangling Roots** opens on a melee mob (the key casts it before the pull), and shows
  again when the mob comes for you mid-fight.
- **Fight types**: boss, several enemies, elite or normal mob, each with its own priorities.
- **Fight profiler**: records every fight and compares your best with your worst per fight
  type. It leans the rotation towards what worked (`/flow fights`).
- **Combat log reports**: `/flow log auto` writes the game's combat log file.
  `tools/analyze-combatlog.ps1` turns it into DPS, healing and tanking reports with
  recommendations, and feeds what it learned back into Flow.

### Questing and navigation
- **Route planner and arrow**: plans the whole trip (quest objectives, turn-ins after their
  objectives, quests to pick up, trainers you can afford, and profession steps) and points you
  along it. It learns trails as you walk, follows them around hills and rivers, and learns cave
  entrances so it sends you in through the door, not over the top. A quest step says when it's
  an escort (waiting where an escort's path starts, and until you're strong enough for it) or when the
  giver is deep in a cave (The Longwalkers). A quest in your log is always on the route: where
  the quest data has no place for an objective, the step goes to the game's own marker for the
  quest, or is listed with a lock and the reason. A class quest that teaches a spell (Bear Form)
  is always a step, whatever zone it starts in. Kills and collects done in the same camp, from
  any of your quests, are one row ("Kill Hatefury: Rogue 3/7, Felsworn 1/2 + 0/7"), every count
  on it and every objective in its tooltip. Profession trainers are read when you open
  them, so the next tier is only on the route once that trainer says you can learn it. Distances come with a travel time (by air when a
  flight is quicker; Flow learns flight masters as you fly). Optional, off by default: a faint
  profession arrow (profession steps on a route of their own, behind the main arrow; as a faint needle, a
  small arrow beside the main one, or, 0.35.975 and not checked in game yet, a violet see-through echo of the
  main arrow: `/flow nav profarrow echo`), and
  "Finish each zone before leaving it". Profession plans use what's in your bags and bank and smelt
  ore into bars. A step that needs something first goes after the
  step that provides it ("after Bear Form"), or waits with the reason: training Demoralizing
  Roar and Maul comes after the class quest that teaches Bear Form. A quest that needs you to
  bring something (a bauble from a lake, half a pendant) gets a "get it first" step where it's
  found; when that's on another continent, the steps that need it wait and say where it is and
  how to cross. Of two ways you've walked the arrow takes the one that's
  quicker for you now, a swim counted at the speed you swim (26.53.225, not checked in game yet); a nearly full trail network thins its straight runs, and a full one forgets its least-walked tracks so it keeps learning.
- **Ways between maps**: Flow learns where you cross from one map into another on foot or by
  lift (up Thunder Bluff, through a pass into the next zone). How far it is that way is counted along
  the trails you've walked, where they join it up, and a spot where the map only changes its name, with
  no way on from it, is set aside. A step in another part of the
  map goes by the way you've used: the arrow leads to the lift, the route counts the ride (so
  steps on the bluff are done together), and the map's dotted path bends through it. Capital
  cities are walled: where Flow knows no way in yet, it says so. `/flow gates`. Flight paths
  count as ways too (`/flow gates` lists them): with no way known on foot, the arrow leads to
  the flight master and says where to fly. A druid's
  Teleport: Moonglade counts as travel too: a step in Moonglade is one cast away.
  And the way back is a person: in Moonglade a druid's arrow leads to Bunthen Plainswind
  (Horde) or Silva Fil'naveth (Alliance), who fly druids home for free, and says who to talk
  to. `/flow rides`.
  On any flight the arrow says where you're flying, when you land and what comes after.
  On the flight map, the flight master that lands you nearest your next step has a ring of
  dots in the route's colour and the step's name under it.
  With your next step on another map, the world map's dotted line still leaves from you,
  through the gate, to the map's edge; "Show on map" for a step elsewhere says which zone it's in.
- **Auto**: Flow manages your zones and picks what's worth doing. It weighs every zone at your level (XP, the way there, how close givers and mobs stand, what's
  in your log there), works the best one until it's done and then the next, and says why each time. Or tick the zones you want in the
  Flow menu's Zones (26.53.216): it takes you through those one at a time, the one you're in first, then the lowest level, and each unticks itself when
  nothing is left there. One tick at the top of Zones, "Let Auto manage zones", says which it is (26.53.310, not checked in game yet): ticked, the zones are dimmed;
  a click on one ticks it and takes the top tick off, and your ticks are kept when you tick that again. The route doesn't leave an
  area while there's something to do in it. A quest far below you is skipped unless your class, a dungeon you ticked, an XP bonus, a
  profession or a quest at your level needs it; the step says which. With Low-level quests ticked (the Flow menu, Route; 26.53.306) those in the zone it
  works are done too, before it moves on, and wait first when your quest log is nearly full. Hand-ins and errands elsewhere are done when they're on the way.
  It manages dungeons too (26.53.314, not checked in game yet; "Let Auto manage dungeons", at the top of the Flow menu's Dungeons): one in mind at a time, at most 5 of its quests taken where you
  are anyway, never a trip for one. When it's worth going it asks once, under the Flow Tracker; nothing of a dungeon is on your route without your yes. "Not now" holds for two levels, and a right-click on
  its row takes that back. With dungeons of your own ticked you choose, until you tick that row.
  Flow Quest Log says what's parked and why, and what nothing needs. Click its line for other zones or to turn it
  off; your own zones, runs and custom route are never changed. The Flow menu, Order or Zones; Auto in the Flow Router; `/flow auto`.
- **Flow Planner**: your route as a few stops, a place each, in the route's own order, with why each comes there and what isn't on it. Move a stop or a step, skip it, bring it back, undo:
  the route follows at once. On the left are the route's own ticks: which quests, Auto, the dungeons at your level and your zones, each saying how much there is for you; or type a part of
  a name in Find. What has to come first stays first. The first thing you move, skip, add or take out makes it your custom route, and "Back to Auto" or "Back to Shortest" gives back what you had.
  What you add, skip or put first anywhere else (Flow Quest Log, a step's menu, the Flow Router's ^) is in its list at once, lit for a moment. `/flow plan`, the Flow menu,
  "Build a custom route" in the Flow Router, or the button in Flow Quest Log; `/flow planner why` tells it in chat (not checked in game yet).
- **Hearthstone suggestions**: Flow weighs every inn you can use by the travelling your hearthstone would save from it over
  the steps ahead of you, going by what you really have to get about: your flights, boats and teleports. An inn your own
  teleport gets you to is worth little; a town with a bank and a boat goes before a village about as good. When the best one
  is across the sea, the crossing's step says so in one line. Once you're at an inn that's clearly better than your home, the
  route gets a "Set hearthstone" step: why this inn, what it saves, what's left round the old one. A step that's a teleport
  away waits until you've set your home. Leave without setting it and it stays away until your zones or your steps change a
  lot. **Hearthstone suggestions** in the Flow menu, Route; `/flow hearth on|off`.
- **Three ways to go, and the route's colour says which** (arrow, route and waypoints): **Auto**
  (epic purple): Flow chooses the zones and the quests; **Shortest path** (rare blue, the default): the nearest
  first in the zones you ticked, and quests 3 or more levels above you wait; **Custom route** (legendary orange) means you changed it: click a step's ^ in the Flow Router, or right-click it, "Do this first",
  and it goes first with everything else after it; "Only this quest" (or Ctrl on the ^) makes that quest all of it.
  Once what you put first is done the route is Auto or Shortest again; choosing either undoes the change at once. The top row's (o) is where you're heading (a white ring on the map). Tooltips show
  each step's XP.
- **Trade ledger**: Flow keeps what Flow Trader buys and what Flow Auctions posts, and reads the
  auction house's letters when your mailbox is open (sales and what each paid, auctions that came
  back unsold). `/flow trades` first answers "is the auction house earning me more than a vendor?":
  what your sales paid after the house's cut, what a vendor would have paid for the same, the
  deposits lost on unsold auctions, item by item. Then Flow Trader's purchases against what of
  them sold: bought, sold, still unsold, ahead or behind. The house's cut Flow plans with is the
  one your sale letters show. Posts made in the game's own auction window are kept too.
- **Fees by auction house** (26.53.73, not checked in game yet): the cut and the deposit are learned for your own side's house and the neutral ones apart, from your letters and
  posts, and every rule goes by the house you're at. Each Post button's tooltip has the total, what reaches you and the deposit (Ctrl: more); a deposit bigger than what the sale leaves is in red.
  One line on every view says which house you're at, what it keeps of a sale and the deposit in money; point at it for both houses side by side (26.53.173).
  Flow also reads your gold before and after a post: `/flow posts` shows the deposit quoted against what was paid.
- **Prices learned from your sales** (26.52.69): each row in Flow Auctions' Sell view asks the price that has earned you most after the
  house's cut and lost deposits, read from where your posts stood in the listings and what became of them. The bulk of a stack goes up
  first, then a few a step dearer ("a try"). Your own price always wins; off in Flow Settings, Auctions and Prices.
- **Flow Price Ladder** (Flow Auctions, Sell, a row's Ladder button; `/flow ladder`): post an item in stacks at
  stepped prices, one press a rung; once all are back, the highest that sold becomes Flow's price for it. Flow
  also reads your own auctions at each visit, so a post shows "still up" or "seen sold" before the mail comes.
- **An upgrade you'd rather sell** (26.52.76, not checked in game yet): right-click its Flow Improvements row, or its row in Flow Auctions' Sell
  list, for "Sell it, don't wear it" or "Wear it after all" (in Flow Banker, Shift-click it in Deposit). Sold means the auction house, never
  a vendor, and nothing of Flow's puts it on meanwhile. Without a choice, an upgrade that isn't bound yet and would leave you 5g or more
  after the cut (2g while you save for riding) isn't put on by a key press: Flow Improvements asks which.
- **Bind-on-equip greens worth listing** are kept for the auction house (a green "BoE" mark, "list it") from
  about 1.8 times their vendor price after the cut and deposit, instead of going to a vendor.
- **Flow Price Experiments** (developer mode, `/flow priceexp`): whether Flow is running pricing experiments
  (only the ones you start), each item's price and where it came from, the data behind it, the latest posts.
- **Each post and what became of it**: `/flow posts` lists your posts, each with how the listings
  stood when you posted (the cheapest, the price at 10%, 25% and 50% of the units, how many were
  under yours), how old Flow's price was, which auction house, when the game said it sold, and
  what the letters brought (one letter can be several posts). `/flow book <item>` shows how an
  item's listings stood at the last reads and this visit's search. A neutral town's auction house
  (Booty Bay, Gadgetzan, Everlook) keeps its prices apart from your faction's, and Flow Auctions
  posts only from a price it read at this visit.
- **What sells, and how fast**: `/flow market` lists, item by item, how many units went an hour between
  Flow's looks at the auction house (bought or taken down; looks minutes apart are nearly all
  purchases), how many sellers sit at the cheapest price, and for your own posts how many sold within a
  day, how soon the first one sold and how soon someone listed under you. While the auction house is
  open Flow looks up what you sell again every 5 minutes for this (a tick in Flow Auctions' own menu, its cog).
- **What an hour of farming brings in**: `/flow farming` lists, zone by zone, the hours you were out
  (not resting in a town, on a flight, dead or away from the keys), what you looted there at today's
  prices and per hour, split into kills, skinning, herbs, mining, fishing, chests and coin, with the
  things that brought most. `/flow farming 30` for 30 days. From 26.53.16 it also says how long you spent on kills,
  skinning, herbs, ore and fishing there.
- **A plan for gold**: Flow Auctions' Gold view, which opens anywhere (`/flow gold`, the Flow menu's Gold, a right-click on "Learn riding", its line in Flow Improvements). At its top, in order: what you're
  saving for, sold auctions in your mailbox, what to list and what it should bring, your auctions still up, the best farm you can do alone, and how long the rest would take there, if everything sells and if
  nothing does. Click a farm, a mob, a zone or a herb and your waypoint is set there. Away from an auction house it says how old the prices are. At the bottom, mobs worth a try: they drop something that
  sells, and since nobody has counted how often, Flow says so and what one is worth, never a gold an hour.
- **What makes you the most gold an hour**: under that plan (and the end of `/flow farming`) answers it for
  this character, best first: each zone or dungeon of your last 7 days, lucky drops left out and named; each mob you've looted or skinned,
  what its corpse (and skin) are worth over what a kill of it takes you; and the herbs and ore your skill can gather, tried or not, with
  what one is worth and where it grows (from Questie, when you have it). Little time says "only 0.6 h" or "only 9 skinned"; a herb you
  never picked says "not tried" and gets no gold an hour. Prices are today's listings after the cut, not sales.
- **Lasting bonuses, as the game says them**: `/flow boons` gathers what the game itself says about the Cozy
  Sleeping Bag and Well Fed (the buff's own text and time, food in your bags, the bag's quest chain and where
  you are in it, what kills paid with and without each buff). It only gathers for now; nothing is added to your
  route. A quest chain you're in the middle of stays on your route even when its next part is low level for you.
- **The market in one table**: Flow Auctions has a fourth view, Market, after Summary, Sell and Buy: one
  row an item you sell, post or farm, with how many you hold, its price, what that is over a vendor, how
  many go an hour, the gold buyers pay an hour for it (the list is sorted by this), the sellers at the
  cheapest and how soon your posts are undercut, and what an hour of farming it brought you. Point at a
  row for where each number comes from; Shift-click puts the item in chat; the wheel scrolls. It only
  lists: nothing is posted or bought from it.
- **Share what Flow learns (opt-in)**: Flow asks once whether to share. If you say yes, each
  session's records are left in Flow's saved data for Flow Hub's uploader (`flowup`, on your PC)
  to send: a WoW add-on can't send anything itself. They are your quests and where they're done,
  the route, flight paths, the NPCs and trainer facts Flow learned, the auction house's prices at
  your last two whole reads, what vendors sell and for how much, and your own trades, keyed by the
  game's own IDs and map spots (x, y in percent). No player names, no chat. What the hub learns
  comes back inside Flow releases. Also what went wrong in Flow (a Lua error's file and line, a
  blocked action, a frame off the screen), scrubbed: no names, links, IDs or folders on your PC, and
  a party route's steps and your group's names are left out of everything. `/flow share on | off | reset`. Combat logs are asked apart
  (`/flow share logs on | off`): every player's and pet's name is taken out before they leave your PC.
- **Auction experiments**: `/flow exp start <name> | <hypothesis>`, then `/flow exp add <name>
  test|control <item>`. Every post of its items is kept with the experiment, as an anchor (three
  times the item's cheapest post or more) or an offer, with what came of it: sold (and how many
  hours it took), back unsold, still up, and what the sales brought. Its items' listings are
  watched at each read of the auction house (how many at each price, from how many sellers), and
  what went between two reads is listed. `/flow exp watch <item>` watches any item. `/flow exp`
  shows it all; so do the diagnostics.
- **The route from far out**: on a continent's map (or the world's) the route is one numbered mark
  for each zone, in the order you visit them ("1 Stonetalon Mountains: 12 steps"), joined by lines;
  point at a mark for its steps. A zone's own map shows every step. Flow Settings switches it off.
- **Tab completes /flow commands**: type `/flow dun` and press Tab in the chat line: one command
  that fits is written out, several are listed. (26.53.163) So is every word after it: `/flow plates`, a space and Tab
  lists what can follow, `/flow plates c` and Tab writes `config`. Where a name or a number of your own goes, or nothing
  more, a short line says so.
- **Lower level and finished dungeons**: the last row of the menu's Dungeons section opens the
  dungeons whose quests are all more than 5 levels below you, and under Finished every dungeon
  whose quests you've all done; each opens the same menu as any dungeon (its quests, its
  entrance, onto your route, its map).
- **Dungeon runs** (with Questie): the arrow menu's Dungeons section lists the dungeon runs at
  your level (one wing, the quests you can do this trip; later parts wait for the next run) and
  how each compares to your questing XP per hour: every one, each with its level range and
  where its entrance is ("Tirisfal Glades, northeast of Brill"); a dungeon or wing at your level
  with no quest for you is listed too, says so, and can still go on your route (its entrance is
  the step). Each row has a box: click it (or Ctrl + click the row) to put the run on your route or take it off; click the name for
  its menu. "Only those I have quests for" unticks the rest. Prepare a run and the pickups and short
  lead-in quests go on the route (plus any breadcrumb whose giver is next to one of those
  steps), then the entrance; inside, the route shows only that dungeon's quests. Wings are
  told apart by their bosses, and a quest with something in several wings is under each, saying what's there. In a group, "Share quests" shares the run quests party members
  lack. `/flow dungeons` lists the runs with each quest and what you still have to pick up
  ("Quests: 2/5", and what you've done before); `/flow dungeons <name>` puts you on that run's
  dungeon route, `leave` and `back` step off and on it, `off` cancels it. While you're on
  a run's dungeon route a line under the arrow says so (a run that's just part of your route has none) ("Dungeon route: Ragefire Chasm · Quests: 2/5"): click
  it for the run's quests. The dungeon route keeps your errands on the way (training that's
  waiting, selling and repairs, your bank), and "Ask my group in chat who has its quests" says
  one line in party chat. Every dungeon step ends in "(D)": a run's pickups and entrance, and
  any step for a quest done inside a dungeon.
- **Why a step is on your route**: "Why it's here:" on a step's card and tooltip names every choice of yours it matches,
  the strongest first: "Hillsbrad Foothills isn't one of your zones. It's for City of Dalaran, a dungeon run you picked: it comes
  before Heart of Disruption, one of its quests." An errand says what set it off ("Your bags are full."), and a flight or zeppelin
  names the step it leads to. Ctrl says what changes it; for a step outside your zones that's there without Ctrl. An area's row
  says it for each quest, and Flow Quest Line and Flow Quest Text say the same words. (26.52.63, not checked in game yet)
- **Why a step isn't on your route**: `/flow nav why` gives each one's reason, and quests in your log keep a place when many new
  ones come up. (26.52.84, not checked in game yet)
- **Your questing zones**: you pick them, Flow doesn't. The Flow Router's Zones section (Route)
  lists your zones and every zone with quests for your level, each with its levels and how many
  steps, quests to pick up now and quests for later ("Ashenvale 18-30: 5 to pick up, 8 wait for another quest, 4 above your level"). Hover one
  for what it holds: your steps there, quests to pick up and their XP, where the quest givers
  stand (all in one place, or spread over several), how far apart the quests' mobs are, mob
  levels, elite quests, class quests and what you could gather. A few are marked "suggested"
  (good XP for your level, quests in one place, mobs close together). Tick a zone to quest there:
  the route only takes quests in your zones (per character; a trainer or vendor is wherever it
  is). "Every zone, by continent" lists every zone with quests you haven't done, whatever their
  levels, so you can pick the zone you're heading for (its quests come onto your route as you
  reach them; a picked zone stays in the list). A flight path to learn never waits behind your
  zones. Under a line: Quest in the zone you're in, Select all zones, Select no zones and Current
  zone only. (With Auto on, the row at the top, none is ticked until you click one; your own ticks wait and come back.) With "Finish selected zones" (Order) on, the route finishes one ticked zone at a time (the one you're in, else the
  one with the most of your quests to do for the way) and what you started before new quests elsewhere (26.53.126), and an unticked zone isn't left out:
  its quests come after your zones'. `/flow zones` (`all`, `none`, `here`, `on <zone>`,
  `off <zone>`, `first`). A ticked zone with nothing for you now says what's left ("done: 3 left, all far below you"; its tooltip names
  the quest that opens the waiting ones), and one row above them unticks all such zones. Cities aren't picked: from every city Flow brings in your class quests, a
  quest that leads into one of your zones ("leads to Hillsbrad Foothills"), and a chain's next part or
  a profession quest while you're there anyway. It accepts only those for you there.
- **A note when you're in a zone you haven't picked**: a bar at the top of the screen, its edge
  pulsing orange, says so and what the zone holds, with **Quest here** (it becomes one of your
  zones) and **No thanks** (Flow never asks about that zone again). It waits until you have been in the zone half a minute. Not on a flight, in a dungeon or in a
  fight; Ctrl-drag moves it. Off in the Flow menu, Planner.
- **Ready and out of range on the target button** (since 0.35.992 the sparks are on the one fight spell to press next, on any button): sparks run round the button while its spell can be
  pressed now; a red wash and edge pulse over it, on top of any cooldown, while your target is out of
  range. Each has a tick in Flow Settings.
- **Alignment lines**: drag anything of Flow's in Flow Edit Mode (a button, Flow Buffs, Flow Cooldowns, a unit
  frame, the Flow Tracker, Flow Meters) and a line shows when it is level with the middle of the screen or with any
  other piece of Flow's on it: edge with edge, middle with middle, or set right against it with a small gap; let go
  and it settles on the line (26.52.111; before, only the first two buttons and the arrow). Unit frames, Flow Buffs and
  Flow Cooldowns lock together (26.53.211): the one you move the mouse over while you drag is the one it locks to (a bold
  white outline; 26.53.230), at the distance you leave, whatever it lines up with meanwhile; none picked, the one it
  stands right beside. The handle says so before you let go, one moves all that hangs from it, and dragging a piece away
  frees it. Very faint lines show the halves, thirds and quarters of the screen while you drag. The
  arrow itself is a magnet: while you drag it, it jumps onto the middle of the screen (either
  way) or the middle of another piece and stays until you pull it away.
- **Combo points on the nameplate**: small dots under your target's health bar for a rogue or a druid in
  Cat Form, in the game's combo point colour, green when a finisher is ready (`/flow combo`).
- **From group to group**: in a kill or collect step's area the arrow doesn't stop at the ring.
  When you leave a group of spots, or stand in one with nothing to do, it points to the nearest
  group you haven't just worked, of any such step near the front of your route (`/flow hop`).
  The minimap dot and the world map go there with it, and for one named mob seen at a few places it
  says "Not here: the next place it's seen" (0.35.984). A collect step names the mobs that drop its item
  ("Kill Rok'Alim the Pounder (elite) for Fragments of Rok'Alim 0/1"; the quest log's words in its tooltip).
  Something to do first comes first (26.53.38, not checked in game yet): "Use Fresh Carcass at the Flame of Uzel, then kill
  Frostmaw", the arrow at the flame until it's done, and in the tooltip whether you have the item or where it is. The
  thing's own tooltip says which of your quests uses it. A key or a bait it needs first is a step of its own, and once you have
  it Flow goes on to what it's for: "Loot Fuel Regulator Blueprints from Cozzle's Footlocker (you have the key)" (26.53.56).
- **Buy what my route needs** (26.53.189, not checked in game yet; it was "Offer the auction house for a quest's materials"): what the steps ahead ask
  you to bring, less what's in your bags, bank and mail, is bought at the last good place on the way: an auction house with a fair price, or a vendor.
  One stop for all of it, before the flight or the ship. For a profession you're raising with buying on, whenever you can spare the gold; for any other quest
  only when that costs less than gathering it. Leave without buying and you aren't asked again in that town. *The Flow Router's menu, Route; Flow Settings.*
- **The arrow's words stack** above it, the longest line on top (below it in the lower half of
  your screen), and a button's small icons run toward the side of the screen it's on. Moving a
  Flow button shows alignment lines to what's on screen and snaps to them on release.
- **Above or below you**: the game gives add-ons no height. Flow logs what the game's own
  world marker answers while you play (`/flow height`), to find out whether an up or down
  arrow can be built; nothing is shown yet.
- **Trips Flow learns**: each trip from one step to the next is timed, your quickest is kept, and
  the route is ordered by those times instead of the straight line (`/flow legs`).
- **Zone info on the world map**: hover a zone on a continent map for its name, level range (coloured
  against your level) and the fishing skill its waters need, with its city's beside it; point at a city, there or on its
  zone's map, for the city's own. The Fishing line is green when nothing gets away at your skill, yellow when some does,
  red when you'd catch nothing (26.52.60, not checked in game yet). Hold Ctrl for the fish and how often.
- **Clean trail on the world map** (on; untick it with a right-click on the Flow button there, for the dots and labels): the route as
  still dashes, each step a numbered disc, a gold ring on the step you're heading to.
- **Quest areas on the world map** (on; 26.52.109, whole regions since 26.53.37, not checked in game yet): the step you're on shows the region its mobs or things
  are in, with a dot at each spot, and so does any step you point at, in either look. Where many stand close together it's thicker. Tick "Quest areas" in the Flow menu, under Map.
- **Hard and elite quests wait while you're solo**: a quest 3 or more levels above you, or an elite
  one, is held off the route (listed, locked) until you can do it or you're in a group.
- **Steps among elites** (26.52.127, not checked in game yet): a step to pick something up, use something or talk to somebody where at least half
  the hostile mobs within 60 yards are elite waits the same way, with their names and levels. Right-click it, "Do this first", to go anyway: then
  "Elites ahead" comes once on the way. A step you died at to an elite waits until your next level: after two deaths
  where you're three levels above its mobs, after one below that (26.53.299). Chat says so once, with "Keep it on my route" to click; going back and
  fighting there does the same.
- **Quest levels beside steps** follow the game's own map filter (Show quest levels, Quest difficulty
  color): red and orange above you, yellow full XP, green easy, olive when the XP drops, grey for none.
- **Quests** (was Quest levels): in the Flow menu, how far above you a quest may be (your level, +1, +2 as it comes, +3,
  +4, any). Quests above it aren't offered, and solo, one in your log waits off the route until you're within it.
  A dungeon's quest goes by the dungeon's levels instead, and comes with that dungeon's run (26.52.44).
- **Pick up quests I'll grow into** (the Flow menu's Quests, off as it comes): a quest one level past your limit
  is offered when its giver is on your way and Flow expects you to reach your limit before you leave the zone
  (the quests on your route there, and the kills you get with quests, as you've levelled so far). It waits in
  your log, locked, until then.
- **A cast across the sea**: when your hearthstone (ready, set over there) or Teleport: Moonglade gets you
  nearer your steps than the zeppelin, the crossing step is that cast, on your Flow key. Nearer by the way
  you can really travel on from where it lands (on foot, flights the game has shown you, the druids'
  flight out of Moonglade), and the step says which: "Cast Teleport: Moonglade, then the druids' flight
  to Thunder Bluff".
- **A trip there and back** (26.53.9, not checked in game yet): class training across the sea that's worth it is three steps in a row: the cast,
  zeppelin or boat, the trainer, and the way home. It goes first, or right after the step you're on your way to, put first or that's urgent. Over
  there the route is that, a quest to accept or hand in right beside the way, and (26.53.15) what's to do in the town you're in or a short walk from
  where you stand, without a fight: first what the trip is for, then the town, then home. The rest waits until you're back, and so does the move to that continent.
- **Only flights you can take**: a flight is planned between two flight paths of yours only where a flight
  map has shown a route (a flight path can be yours with nothing joining it yet, as Moonglade's).
- **No "Set hearthstone" where you're passing through**: only in a zone ticked under the Flow Router's Zones.
- **A trip you spent your hearthstone on stays the trip**: the step a hearthstone or flight the arrow
  suggested was for stays first until it's done. If a quicker order turns up meanwhile, a bar under the
  Flow Tracker offers it: Show (on the world map, beside yours), Take it, Keep mine. The bar counts down
  5 seconds and then takes the quicker way by itself; Keep mine cancels it. It doesn't count down in a
  fight, while your mouse is over the bar or while Show has it on your map. Flow Settings, Finding your
  way, "Take a quicker way by itself after 5 seconds": off, and it waits for your click.
- **The route keeps its word over a logout**: holds count only time in game, so a step you hearthed for
  is still first when you log in the next day, and the step first when you logged out stays first at login
  unless another is clearly quicker (the same rule as while you play) or something urgent comes up.
- **A bank that's sometimes an auctioneer** (0.35.1012, not checked in game yet): where a bank and an auctioneer take
  turns on one spot (the Crossroads), bank steps go to the next real bank unless the bank was there lately, and seeing the
  auctioneer there moves the step on. Right-click a bank, trainer or repair step for "Not here: use another": the next
  one is planned for this session.
- **A trainer's empty window is an answer** (0.35.1049, not checked in game yet): a profession trainer with nothing to
  teach you clears the "ask about ..." step until your skill rises 25 points or your cap goes up, and the step names the
  recipes it means. A class spell that needs a talent (Insect Swarm, Lacerate) stays off the class trainer step and Flow
  Improvements until you take the talent (0.35.1043).
- **The minimap shows what your next step needs**: while it's at a banker, auctioneer, trainer, flight
  master, repairer, innkeeper or mailbox, Flow ticks that kind in the game's minimap tracking and unticks it
  after. A kind you ticked yourself stays on. The tick to turn it off is at the bottom of the game's
  tracking menu and in Flow Settings.
- **Clean map** (Flow Setup, Flow Settings): Questie's townsfolk icons off, so the map shows only what your
  step needs. Your Questie choices are kept and come back when you turn it off (`/flow cleanmap`,
  `/flow cleanmap defaults` for Questie's own).
- **Where your hearthstone goes**: point at your Hearthstone with the map open and a red dot marks the inn
  it's set to; its tooltip names the place.
- **Quest journal**: Flow notes every quest you take and hand in and every level, with the time, the
  place and what the route had as its next step then. `/flow journal` shows it. It stays on your computer.
- **Crossing to another continent**: steps across the sea are on the route in their place, and each trip over is a step
  at the zeppelin tower or dock that gets you there by the shortest trip (`/flow crossings`). It comes when the next zone to do is
  over there: nothing waits only because it's on the other continent (26.53.154, not checked in game yet).
- **Flights on the route**: when flying gets you to your next step quicker, the walk to the flight master
  is a step of its own ("Fly from Freewind Post to Thunder Bluff"): a dot on the flight master, the arrow
  and the world map take you there, and the Flow Tracker and Flow Router list it. It leaves the route once
  you've taken off. Under **Flight paths** in the Flow menu, Route, with
  two ticks: **Ones to learn** (flight paths you pass and don't have) and **Add flights to the route**. Untick
  Flight paths for nothing about flight paths on the route at all.
- **Errands on a custom route**: a custom route is your quest lines in place of the quest kinds, plus the
  errands ticked under Route: class trainer, weapon skills and riding; repair, selling and
  hearthstone; the bank; flight paths to learn; crossings. Professions start off. These ticks are the
  custom route's own, so your usual route's come back when you clear it.
- **A dungeon's menu**: under Dungeons in the Flow menu each dungeon opens one menu: its name (point at it
  for its quests and who gives them), On my route, Do this dungeon first (Ctrl: Only this dungeon), Straight to the
  entrance, and its quest choices, each with a line saying what it does.
- **The game's selected quest in the Flow Router**: a gold square round the ^ of the quest you
  selected on the game's own map; click the ^ to make it Flow's next step.
- **A custom route of what you pick**: "Only this quest" in the right-click menu of a quest or a step (Ctrl on its quest line's entry, on a dungeon's or on a step's ^
  does the same) and your route shows only that; "Add to my custom route" then adds quests, quest lines (to the spell, for a class quest), dungeons and steps, planned
  together. Right-click a step to take it or what follows it off; the bar under the Flow Tracker says what you're on and "x back" brings back the route you had
  (`/flow focus`), and a line under the arrow ("Custom route: ...  (click: change)") takes out one of them or goes back.
- **Tidy up** (0.35.950): `/flow tidy` (the ones to drop alone: Flow Quest Log's **Worth dropping** tick): the quests ready to hand in
  (who takes each, where, and what to take out of your bank first, unless you skipped that step), the ones Flow can't place (with what
  your quest log says), the ones you could drop (why, and what dropping frees: the log slot, and the bag
  and bank slots its things hold) and every quest thing you hold in your bags and bank with the quest it
  waits for. Finished quests that wait for a crossing are named under it, and on the crossing's step.
  Flow Improvements carries a line only for a finished quest with no way onto your route (and why), and,
  while your quest log is nearly full, one for the unfinished quests you could drop. A finished quest is
  always handed in, however little XP it gives, and never one to drop. Flow never drops a quest by itself.
- **A lean quest log** (26.53.44, not checked in game yet): with 10 of 40 slots free or fewer, no new quest is a step and Flow
  accepts none for you, until 13 are free again. Still taken: the next part of a chain you're doing, class quests, what you
  put on the route yourself or were walking to, and what your next dungeon needs. Of several ticked dungeons one is next: the
  one with most of its quests held or done, then the one at your level, then the nearest. It stays next until it's done or
  you put another first, go in, or join a group for it; the others say "after" it and keep the quests you hold for them.
  The route counts your quests as it goes (26.53.46): an accept with no slot comes after the hand-ins that make one, your own
  picks too, and while room is short a place with several hand-ins comes earlier, by the slots it frees against the extra walk.
- **Shared quests are chosen** (0.35.950): a quest your party shares is accepted when it's on your route,
  or it's about your level (3 above to 5 below), your log keeps more than 10 slots free, and it's a dungeon's
  quest or is done in a zone you've picked or the one you're in. Any other stays on its window for you,
  and a chat line says which were left and why. "Accept everything my party shares" (Flow Settings, In
  a group; `/flow questshare all`) takes them all, as before.
- **Flow Quest Log**: **Find** at its top (26.53.117, not checked in game yet) finds a quest by two letters or more of anything in it: its name,
  objectives, text, items, people, mobs or zone. Your quests come first, then the others Flow knows of, each with where it matched; your
  filters are set aside until the box is empty ("With my filters" keeps them on). It opens on what you're working on (26.53.150, not checked in game yet): the zone being
  finished, what else you could do now and what's ready to hand in, then **Later** and **Dropped for now**, folded. **By zone** at the top (26.53.152, not checked in game yet) puts them under their continents and zones, in two shades
  and with a bracket round each continent; untick it for one list in the order your route goes. The Quest header has the other orders. **Drop for now (3)** at the bottom opens
  Flow Drop for Now: the quests that can wait, which Flow remembers and brings back. **This zone** at the top (the Zones tab opens with it ticked) lists the
  quests with a step here, handed in here, or for a dungeon whose entrance is here, and follows you into the next zone; untick it for
  every zone. A line says how many are elsewhere ("12 here, 18 elsewhere"), and a click on it shows them. With none here (a city) all
  are shown, and the tick says so. **Worth dropping (3)** beside it lists only the quests Flow would drop, from every zone, each with its
  Drop button; untick it and the list is as it was. In the Zones tab unticking This zone shows all your questing zones. A link to a
  quest somewhere else opens with every zone. The list: every quest in your log with one word for what to do with it: Do now (on your
  route), Later (held until a level, on the other continent, outside your zones; the reason says),
  Run (a dungeon's or a battleground's), or Could drop (it stands on its own and is held for your level
  or 4+ levels above you: it names who gives it again). A Drop button asks first, then abandons it;
  nothing is dropped by itself. When you come out on another continent, a chat line names the quests
  you left behind that could be dropped (`/flow questlog left`). Its tab is on the game's quest log;
  `/flow questlog`. A quest step's card opens it on that quest ("Open in Flow Quest Log"); hold Ctrl and the link
  reads "Open in WoW's quest log" and opens the game's own on the quest's full text (26.52.22, not checked in game
  yet; in a fight it says which key to press). **Text** on a quest's row opens Flow Quest Text beside the list: the
  quest's title and level, what to do with your progress, the giver's whole text and the rewards, long ones scrolling
  (26.52.26, not checked in game yet). The step card's link opens it too, it follows the row you click, and it stays as
  you left it, open or closed. For a quest you don't have it shows what Questie says it asks.
  (26.53.134, not checked in game yet) A click on the quest itself opens it too. After each objective it says which step of your route it is, with the
  Flow Router's number, or what it waits for; pointing at it says the whole reason and a click shows it on the map. "Only this quest" is at the top,
  and its quest line is there: a click on another quest of the line reads that one. Flow Quest Line opens from the link under it, from a quest's
  right-click menu and from the badges.
  (26.53.140, not checked in game yet) Pointing at a quest in the game's own quest list or on its objective tracker shows a Flow tooltip beside
  the game's: start, objectives and hand-in, a line each, with the place or the price, what's done, what's next and the step's number. A
  quest that's offered has "Hand in: who, where, how far" over the game's quest window; point at it for all its steps. Flow Quest Log's
  panel, Flow Quest Line and a step's tooltip with Ctrl have the same lines. Quests far above your level have them too.
  Your quests are grouped by
  where you do each one next (26.52.37, not checked in game yet): the continent, then the zone or the dungeon (with where
  its entrance is), your own first, then in your route's order, each heading with its count. A finished quest stands
  where it's handed in, and one Flow can't place under "Place not known". Click a heading to fold it, kept for this
  character; the Quest header has the flat sorts (what to do, level, name, zone). In a flat list a Zone column
  says where each quest is (or the dungeon it's for; in the groups the headings say it), and a header over each column (What, Log, Quest, Zone,
  Line, Lv) shows only the ones you tick: Show all starts ticked, ticking one shows only it, more ticks add to
  it, and Show all again shows everything (the menu stays open while you tick). Line says how far along its
  quest line you are (done, the one you're on, the next one). Its **Zones** tab answers "am I done here?": every quest Flow knows
  of in the zone you're in (or the zones you pick in the Zone header), with a line a zone ("Thousand
  Needles: 3 left for you, 2 above your level, 14 done"): in your log (marked "In log"), to pick up (on your route or not,
  and why not: not one of your zones, grey, your log is full, started from an item you carry or one a mob drops),
  held (with the reason), too high, after another quest (it names it), for a dungeon, done. A quest is listed where
  you'd do it and where you'd take it, not where the quest data files it. Point at a quest and the panel at the
  foot says why, where it's taken and done, and (for one that could drop) what it's part of and whether anything
  you're doing needs it. "Show on map" (a zone) and "Map" (a quest) open the world map there; pointing at a quest
  with the map open marks where you'd take it, do it and hand it in (`/flow questlog zones`).
- **Holidays come and go cleanly**: Flow reads each event's dates itself (Winter Veil, Hallow's End...)
  and looks every five minutes, so when one ends while you play its quests leave your route at once,
  the ones in your log read "Could drop" in Flow Quest Log, and a chat line says so. No reload needed.
- **Quests the quest data doesn't have**: when an NPC offers a quest Flow's data doesn't know (WoW:
  Forever's own, its holiday ones too), Flow keeps it with its NPC and spot, makes it a step to pick
  up, and drops it when its NPC stops offering it. Shared with `/flow places share` like the rest.
- **Rival quests**: when two quests can't both be finished because each one's work undoes the other's
  standing (Gelkis Alliance and Magram Alliance in Desolace), Flow doesn't take the second one for you and
  says why, plans only the side you're furthest along (and says why on its steps), and Flow Quest Log and
  Flow Improvements say to drop the other, or that it can't be finished once one side is handed in. Worked
  out from the quest data and what the game says when you kill, not from a list.
- **Only what you're heading to**: click the dot (o) on the Flow Router's top row and your custom route is only that step's quest
  (a trainer, a vendor: only that step). Click it again to go back. Add more with a right-click on a step: "Add to my custom route", or "Add
  its quest line to my custom route", which adds what's left of its line without making it next.
- **Only this quest** (26.53.125, not checked in game yet): makes one quest your whole route, with the quests that must be done before it and what they need, and nothing else. It says at once
  where to go first. It's in the right-click menu of a Flow Quest Log row and of any quest step (Flow Router, Flow Tracker, arrow, map), a button on Flow Quest Line, a line under
  a quest found in Flow Planner, a tab on the game's quest text and an entry in the game's own quest menu; Focus there does the same. Your custom route, zones, what you put first, your waypoint and Flow Planner wait
  untouched: "x back" on the bar under the Flow Tracker, or handing the quest in, brings them back.
  When it can't go on right now, one step on top says what it waits for and what to do (26.53.130).
- **Flow Quest Line**: a quest step in the Flow Router wears a badge: D for a dungeon's quest (a click
  opens the dungeon's quests), or 2/10 for where it stands in its chain (a click opens Flow Quest
  Line: the chain in order, what each quest is for you, who gives it, what to do now and the way there (26.53.10), a button for your waypoint and one that adds what's
  left to your custom route; `/flow questline <quest number>`). A quest on its own has no badge.
- **Battlegrounds in Route**: battleground quests (in your log and to pick up) are a tick
  of their own, off until you want them. Hover any quest step for the XP it gives at your level.
- **A mob that only comes once you've handed something in** (26.53.166, not checked in game yet): Flow reads in the quest data which repeatable
  hand-in calls it up, and makes the steps in order: get the things, hand them in, kill it. The kill waits with "(after it's called up)", unless the
  mob is in sight. If it gets away, the steps start again. Your bags keep the things for the quest. You do the hand-in yourself.
- **Repeatable hand-ins in Route**: the one step for an NPC's repeatable hand-ins
  (Mangletooth's Blood Shard blessings) is a tick of its own, on until you untick it.
- **A dungeon's quests, one by one**: a dungeon's menu (Flow menu, Dungeons) lists every quest Flow
  knows for it with an icon (done, in your log, to pick up, after other quests, starts inside, not
  yet, not for you); point at one for what it asks and the next thing to do to get it, click one
  to go to its giver. A tick puts it on your route with your questing (its steps are planned with everything else, in the order's own way); "Do this dungeon first" puts it at the top ("Add this dungeon to my custom route" when you have one), and with Ctrl held it's "Only this dungeon", longer quest chains included.
- **Quests done in the same place are picked up first**: when a quest you could pick up is done
  where a step of your route is (the same mobs, the same field) and its giver is close, Flow has
  you take it before that step, so one visit does both (`/flow overlap`).
- **A quest that starts the moment it's accepted leads the route** until it's done or failed (an escort, a fight, people to
  save), for half an hour at most, unless you put another step first. Where the quest log names neither the item it gave you nor
  whom it's for, the step does. Failed with its giver within 150 yards: taking it again comes first (26.53.200, not checked in game yet).
- **Where you keep someone alive through waves of attackers** ("Protect ...", "Defend ..."), the step says whom, what to use and
  what to kill, in that order. The arrow is at the thing to use until you've used it, and at the one you protect once they're
  attacked; the step's row has their health, where the game tells it, and the wave. The quest's page says before you accept what
  will be asked, how far the thing is and which waves came before. Failed: the step says why, when Flow saw it. What Flow sees of the
  waves is shared with `/flow places share` (26.53.232, not checked in game yet).
- **Escorts first, the steps along their path on the way**: an escort, or a caravan you travel
  with, comes before the steps of your quests that lie along its path (its NPC's walk in the quest
  data, else from the giver to where it ends), so you do them while you walk with it. A timed one
  (the game says so once you've had it) is done on its own. The Flow menu, Planner; `/flow escorts`.
  An escort waits, solo, until you're within 2 levels of the strongest enemy that attacked it (learned in
  the fight, shared); its giver's step is where the escort's path starts, and names anyone else walking
  that path with a quest of their own (a caravan's other giver). If they aren't there within 2 minutes, the route
  goes on and brings the step back in 10 minutes, or as soon as you see them. On the way there the arrow leads
  along their path when it's on your way, so you may meet them on it. The quest window says when the quest on
  offer isn't on the route, and names Flow's step.
- **Every Accept step starts with who gives it, every hand-in with who takes it**, and the quest's name is
  in quotes (`Cork Gizelton: accept "Bodyguard for Hire"`, `Azore Aldamort: turn in "Sceptre of Light"`),
  so a quest named after someone (`Sovik: accept "Chief Engineer Scooty"`) can't be read as the person to
  find, and a row cut short still names them. A giver who walks a path is a step along that path,
  marked "walks a path" with where you last saw them; a giver who showed you no quests, or a list
  without yours, says so on the step instead of the route quietly moving on.
- **Things that drop rarely from nearly everything are one step** (26.53.5): the Green Hills pages, about 1 in 100 each from a hundred kinds of mob, are "Green Hills
  pages, 15 to get" under "On your way". Nobody is walked to for them. Its card has what's missing by quest, with the price of each, and when they cost little against what the quests pay, buying them is one step
  at the auction house whose prices they are.
- **How fast you kill** (`/flow speed`): your time per kill for each mob near your level, and by how many levels the
  mob was above you, from your own fights (one mob, killed). The start of routing by quest speed.
- **A mob's tooltip says what it drops for your quests**: "Flow: Hardened Tortoise Shell (Hardened Shells, 0 -> 9): 18% from it",
  the quest data's chance for that very mob; hold Ctrl for what your looting has shown and which other mobs drop it.
  Never more than three lines without Ctrl (26.53.2): several things for one quest, or fifteen pages of one book, are one line
  ("Flow: Green Hills pages: 15 you need, about 1 in 8 kills drops one"), what your next step wants stands first, and what you
  have enough of isn't listed.
- **How long a drop takes you from each mob**: under Ctrl, each mob that drops it says its chance, your time a kill (the fight, then looting and
  healing up) and so how long one takes: "14 s a kill, about 35 s each". The quickest stands first, and "fastest for you" appears once
  your kills tell them apart. The step then says how long what's left takes from each. `/flow speed` has the numbers.
- **What a mob is worth to you**: hold Ctrl over one for the skill it needs to be skinned, how likely a point is at your
  skill and when that ends, and what its kind has dropped for you, best first, with its skin's loot apart. From your own
  skinning and looting (corpses you loot alone); what's still assumed says "probably" and "about".
- **Reputation a kill**: a creature that counts for a step on your route says what a kill gives and costs
  ("Flow: a kill gives +5 Gelkis Clan Centaur, -25 Magram Clan Centaur"); a reputation step's tooltip with Ctrl
  lists every kind with its levels and amounts, says whether they all give the same, and about how many more
  kills to your next standing. Learned from the game's own messages at your first kill of each kind, and
  shared like the other game facts so every Flow player has it before theirs (`/flow rep`).
- **A mob Flow holds off your route says so**: an elite or a quest too far above you, marked on its nameplate but
  not on your route yet, gets a line in its tooltip: "Flow isn't recommending this yet: level 33 elite, you're 32.
  Back on your route at level 36 or in a group. Some are fine solo: your call."
- **Clear quality borders in your bags**: a solid edge round every bag item in its quality's colour,
  grey and white too (`/flow bagborders`).
- **What a kept thing is for, marked in your bags**: library books (who takes them: WoW: Forever's
  librarians reward every 10, 20 and 25), your class's reagents (Maple Seed: Rebirth's icon), gear that
  raises a profession you have (+2 Herbalism), food, drink, bandages and potions, each with a small mark,
  and anything else you use says what using it does.
- **Bags full at a corpse**: a red button by the loot window destroys the cheapest grey stack you
  carry (it names it) and takes what's on the corpse, so it can be skinned. With Skinning, junk is
  taken from a corpse you can skin even with "Leave junk behind" on.
- **Everything in an area together**: steps of your quests done in the same place are one group. The
  route does all of a group before going on, and the Flow Tracker and the map show the whole group
  while it's next (`/flow areas`).
- **A dark band behind the game's red messages** ("Inventory is full") at the top of the screen, so
  they read over any ground (`/flow errorband`).
- **Several enemies on you**: with three or more on you the target button's icon shows your class's
  way out before more heals (a druid: War Stomp, Rejuvenation, Bear Form, then Demoralizing Roar and
  Swipe). In a group, unless you tank, only the enemies on you count, not all your tank holds, and with a
  tank there a druid isn't told to turn bear (26.53.84). A class adds its own with `overwhelmed` in its rotation.
- **Training is on your route** (26.53.42): the Trainers tick decides, not how profession steps show. In a town with a trainer it
  comes before you leave; elsewhere it waits until the route passes one, unless the profession is at its cap.
- **What you want with each profession** (0.35.1025, 26.53.98): in the menu of a profession's step or tab and on its row's
  button in Flow Professions. A craft has an aim, the one in the box under its window too: **Use what I carry** (past your
  level's skill only from your bags; nothing is bought), **Keep pace with my level**, **Push to the cap**, or **Not now** (its
  materials are sold and it has no steps). **Buy what's missing at the auction house** is a tick beside it: steps with their
  price, for keeping pace or for the cap; off, only what you gather or loot. Without the profession that gathers for it, a
  line says that those two buy its materials. A gathering profession has a tick for each craft that uses what it brings: **Keep herbs for Alchemy**, Keep ore for
  Engineering; the rest is sold, also for a craft you don't have yet ("for later": what its first points take). Fish can
  be sold while Cooking goes on with meat. Fishing has an aim too (26.53.172): **Enough for the zone I'm in** (only when its water asks more than you have: a line in Flow Improvements and an optional step close to your way), **Keep pace with my
  level**, **Push to the cap** or **Not now**; fishing for it is on your way, never before your quests. **Focus on Fishing** makes your route that profession alone until you click it
  again. A line says what a tick does ("Alchemy: not now: 38 materials will be sold, worth about 4g").
  `/flow profchoice alchemy carry | pace | cap | off | buy | nobuy`. With buying on, pointing at its button with Ctrl held (or `/flow profchoice alchemy plan`)
  shows the plan from your skill, in order: the recipes to learn and where, what to buy and where it's cheaper, what to
  make, and the total (0.35.1026).
- **The game's own marker on your next step**: Flow hands the game your step as its map pin, so the
  game draws its marker for it, with its up and down arrows (right-click the arrow, More;
  `/flow gamepin off`). A pin of your own is never replaced.
- **Flights on the way**: when flying is quicker than walking to your next step, the arrow leads
  to the flight master and says where to fly (`/flow transit` shows the way it worked out).
- **Where next**: `/flow where` lists the same zones in chat, the most XP first, with the upgrades their quests give (26.53.197).
- **Flow Look** (`/flow look`, then right-click it for a name, exact or a part of it, and its key): watch for a rare, a boss or a quest NPC. When its
  nameplate or the game's rare mark on your minimap shows: a raid-warning sound, a line in chat, and the
  arrow points at it. A button under the arrow (or `/flow look key <KEY>`) targets it and casts your tag
  spell on it, in a fight too (26.52.99, not checked in game yet: someone else's is left alone out of a fight, and since 26.53.282 it never casts on anyone it isn't looking for, and a press that casts nothing says why; one too far away is said, and marked by the macro, 26.53.59). Its key shows beside it; Ctrl over it says more; Ctrl + drag moves it. `/flow look off` puts it away.
  **Ctrl with its key only targets and marks** (26.53.278, not checked in game yet): nothing is cast, so stealth holds; near or far, in a group too. With Ctrl in the key
  itself it is Shift, then Alt. Flow Top Bar and the button say "(mark only)" while you hold it, and the Flow Look window what each press does.
  **Auto: follow my steps** (26.53.304, not checked in game yet; off until you switch it on: the eye on the Flow Tracker's title bar, or the tick in Flow Look's
  menu and window): Flow Look looks for the mobs to kill or loot of the steps you're shown where you are, and whoever your next step sends you to, and keeps that up to
  date. What you typed, picked or clicked stays beside them and comes first. An eye you click off stays off until its step is done. "What it looks for" in its menu
  says which are yours and which Auto's, and takes one out with a click. None in a dungeon or a battleground. It began as YourBIMpossible's pull request 48 (a target
  button for a named kill, "The mob your step names"), which a button 3 or 4 with the job "Flow Look's key" still does with Auto off.
  **The eye on the Flow Tracker** (26.52.93, not checked in game yet): a step for a mob, or someone you go to (since 26.53.278 also to buy,
  train, fly or talk), has an eye at its row's end. Click: Flow Look watches for it until the step is done; click again: off. The eyes are
  switches (26.52.100): several can be on, Ctrl + click is only that one, a right click has every mob of its quest; names you
  typed yourself come back when the last goes off. Common mobs (26.52.94) make no sound. Every mob that counts for the step is watched, however many
  (26.53.63); the eye's tooltip says how many of them the key finds.
- **Your own waypoint** (Ctrl or Alt-click the map, `/way 45.2 63.1`, or "Point the arrow
  here") isn't a step on the route: the arrow turns green and points there along a green line
  on the map, then goes back to the route when you arrive or clear it.
- **Looks ahead** (26.52.114, not checked in game yet): the route knows which quest a hand-in opens and where it's done. When
  that's the place of another step of yours, the hand-in goes first and one visit does both, if the trip is shorter or about
  as long. The new quest isn't shown until you have it; the two steps say why they're in that order. The Flow menu, Planner.
- **Near first**: the route finishes the steps around you before it sends you far; far steps
  and item drops whose mobs are spread out wait (`/flow nearfirst on|off`).
- **Hub business first**: in a quest hub the route turns in every finished quest there and
  picks up the quests on offer before heading out, like a walkthrough.
- **Quest areas**: in an objective area the arrow shows a glowing ring, a beam of light and
  ripples (they speed up when you're right on the spot); hover it to see every quest there. A
  "do it here" step (crafting, a recipe to learn) shows its own icon bouncing in the ring.
- **Arrow**: a glossy metal chevron that glides as it turns and floats over its own shadow. Its
  colour says how close you are: grey while the step is in another zone, then orange (far) through
  yellow to green (close), and blue once you're in its area (`/flow nav arrowcolor route` gives
  it the route's colour instead). Right-click it to pick Modern, 3D (pillars) or Flat lines
  (`/flow nav arrow modern|3d|flat`). It turns with your character. (The game doesn't tell
  add-ons where the camera points, so it can't follow the camera.) After a login or a `/reload`
  there's no arrow until your first step is known, only a line saying what Flow is waiting for.
- **Corpse arrow**: when you die the arrow turns red and points to your corpse.
- **Milestones**: class training and your mount always make the route and fit around the
  quests on the way. Flow tells you to start saving for your mount 5 levels early: what's left, and
  the zone that paid you best this week.
- **Route** (was Route includes): one tick per kind of step, in the route menu (the Flow Router's "Route:"
  dropdown, or right-click the arrow): current quests, new quests, low-level quests (every
  quest in the zones you're questing in, any level), class trainer / weapon skills / riding,
  professions (off by default: herbs and ore near you show on the minimap and above your top step in the
  Flow Tracker; or on the route, or on their own faint arrow under or beside the main one), repair and selling
  steps, and hearthstone suggestions. "Select all" and "Clear all" set them in one click; the ticks stay open while you
  choose. Right under them: send the arrow to the nearest repairer, vendor, flight master,
  innkeeper, mailbox or banker.
- **Get my XP bonuses** (route menu, off as it comes; not checked in game yet): the Cozy Sleeping Bag's quest chain
  is let onto the route though its quests are low level for you (that chain only; its object pickups placed from the
  quest data, and a leg in the other faction's land says so), a "Cook 7 Big Bear Steak" step when you have fewer
  than 5 Well Fed dishes and hold the materials for a recipe whose dish makes you Well Fed, else "Buy 8 ..." from a
  vendor who sells it or the auction house (0.35.1036; the Flow key still offers one before a pull), and a status icon above the key to lie in your bag a minute when it's ready and you're in a
  city or on a flight. Every line says "about" until Flow has read the buff's own text on you (`/flow boons`).
- **Along the way**: optional farming (meat for Cooking) is never a detour; loot it as you go.
- **Blocked steps**: steps you can't do yet stay listed, greyed, with the reason ("needs
  1g 20s", "needs a Mining Pick"), and come back by themselves when you can.
- **Flow Router** (the square button above the world map's quest log button, a little route
  list with an arrow that points the way the quest log button's does): the route list,
  just right of the map (and so of the quest log; either or both can be open),
  with a "Route:" dropdown (what the route includes, and the order). Hover a step for details, click it for its step card, use the
  `^` handle to route from that step (it stays marked red), right-click to skip it (until you clear the skip, for 30 minutes or for 2 levels) or "Point
  the arrow here".
- **One Flow button on the world map** (top left, a round button in the game's ring, as
  Questie's; point at it for Flow's version): click it to hide everything Flow draws on the map, click again to bring it back
  (remembered; also `/flow map off` and `on`). Right-click it for a tick for each thing Flow draws
  (route, steps and quest areas; one mark a zone when zoomed out; clean trail; flight masters;
  paths you've walked; the zone info card) and to open Flow Dungeon Map, Flow Quest Log or Flow
  Router. Any part of Flow that draws on the map adds its own tick (registry `mapLayer`). A Flow Dungeon Map
  tab stands beside Flow Quest Log's on top of the map: one click opens it, another closes it. An optional **Dungeons button** (off until
  ticked, there or in Flow Settings, Show) goes on the minimap's rim. It has the gold dungeon key's tooltip and clicks: the run worth doing now
  or the one on your route; click to put it on your route or take it off, Ctrl + click for its map, right-click for another dungeon's. With no run
  it says why, and a click opens Flow Dungeon Map.
- **Flight masters on the world map** (a tick in the Flow button's menu): green rings for the flight paths you have, light blue for the
  ones you don't have yet (free: talk to them once), and the flight your next step is quicker by
  in the route's colour, joined by a line. Hover one for who and what. Click one for where you
  can fly from it (green lines) and can't yet (red); point at a line, or near it, for that
  flight's time; click again to clear. Right-click one to point the arrow there, and again to
  take the waypoint off.
- **Markers in the minimap frame's groove** (0.35.976; each off until you tick it: Flow Settings, Finding your
  way; not checked in game yet): with Flow's minimap frame on, a small marker toward your step, your profession
  step, a party member, or the entrance of a dungeon you prepared. Dots, or small arrows
  (`/flow nav markers dots` or `arrows`). (26.52.28) "Minimap frame is a thin ring" (or `/flow nav frame ring`, `full`)
  makes the frame one line, and a tick opens these choices with Shift+right-click on the minimap; while you hold Shift the
  map takes no pings.
- **World map and minimap**: the route as a faint dotted trail, like a treasure map (the stretch
  to your next step, and that step's dot, in the arrow's colour). The dots drift slowly toward
  the next step, so you see which way the route goes, and "Path opacity" in the settings makes
  the trail stronger or fainter. The stretch from you follows the way the arrow takes (a
  trail you've walked, a gate, a cave's entrance), not a straight line; numbered waypoints with quest levels (`3 [9]`) and pickups
  (`!2`); labels push each other apart so they don't overlap. Point at a step to light it and the trail in and out of it red; hold Ctrl over it for every mob and its drop rate; Shift-click it to share the spot in chat. Quest areas are drawn as clouds
  with borders; the minimap shows your current step's area the same way. On the minimap the
  step in view is ringed with small dots, the middle left clear for the game's own icon and its
  above/below arrow. Hover a step in the Flow Router and the map shows that step alone. Every mark
  says what it's for when you point at it, the game's own map pin on your step included: the step's
  words, its number on the route and how far, why it's there, and every other step at the same spot.
- **Step card**: Flow's view of a step (drag it by its title). Its "Show on map" and "Select in
  quest log" links open the map when it's closed (the game opens its own window: Flow passes
  your click to the game's own button, so its code never runs the map). The arrow's own panel is a drawer
  beside the arrow: click the arrow to open it, click again or its X to close it.
- **Flow Tracker**: the route under Questie's tracker, opening downward (a faint rail shows the
  order). It and Questie's tracker open and fold on their own: either or both. Click a row for
  its step card; hover it to see its area on the minimap; Ctrl-drag the header to move it.
  A quest that gives you an item to use shows it at the right end of its row: click the icon
  to use it (it's placed out of a fight; `/flow questitems`). Standing at that quest's step,
  your Flow key uses the item too.
  Its right-click menu (and Flow Settings) shows or hides the other two quest lists: Questie's
  tracker and WoW's own (which comes back at a /reload once Questie's is off).
- **Steps**: the route plans up to 30 steps ahead. Map in the arrow's right-click menu (and Flow Settings) says how much of it
  the world map draws: zoomed out, a mark on your next zone, the next 3, 5 or 10, or all; zoomed in, and in the Flow Tracker, your next
  step and its area, the next 3, 5 or 10, or all (`/flow nav steps 1|3|5|10|all`). The Flow Router always lists
  the whole route.
- **Lite mode**: in dungeons, raids and boss fights Flow eases off route planning and map
  updates so it never adds lag; the rotation and the Flow key run as normal. Inside a dungeon or a raid your route
  waits altogether (26.53.32) and is worked out once when you come out, with the step you were heading for kept.
- **In a dungeon the arrow is a panel** (26.53.33): bosses beaten, your quests done, what's still yours, the next boss and "What's next?", which weighs running out, the
  hearthstone, your travel spells and a mage's portal once, when you ask. Flow Dungeon Reminder has the same button. Under Flow Top Bar it ends above the game's red messages (26.53.89).
- **Light on your computer**: while you play, Flow does as little as it can. The arrow works
  out the route twice a second and only turns between those looks; in a fight the route waits
  until the fight ends and the background jobs pause. Heavy work waits for something you
  asked for, like opening a window or the auction house. `/flow perf` shows what each part costs.
- **The Flow menu**: right-click the arrow, the Flow Tracker or a step. The thing you clicked
  is shown open; under it the same sections everywhere, in one order, each a row that pops
  out when you point at it or click it ("Order  Shortest path"): Order, Route, Go to
  the nearest..., Your waypoint, Dungeons, Party, Zones, Steps, Buttons (the self
  button on or off, docked or not), Flow windows. The arrow's look and the key bindings are in
  Flow Settings.
- **Party routes**: share your quests as a party route if you want one; your own route stays
  separate. Anyone following it can edit it; nobody owns it.
- **Your own waypoint**: `/flow way repair` or `vendor` (or right-click the arrow) for the nearest one; Ctrl- or Alt-click the world map, paste coordinates (`/way Elwynn Forest
  45.2 63.1`, or right-click the arrow: Set a waypoint), or `/flow way x y`; it clears when you
  arrive.
- **Only quests you can get**: holiday quests drop out when the event ends, and quests an NPC
  doesn't offer are skipped.
- **Quest markers on nameplates**: what to do with a mob and your count. On Flow's own nameplates a small sign at the right (kill, loot, talk, use; 26.53.161); on the
  game's a skull with your kill count, a diamond with the count of an item it drops, a star for NPCs to talk to, over the plate. Flow's (o) beside it: it's for the step you're on. A mob that drops what one of your
  professions wants (Kodo Meat for Cooking) gets that profession's icon with your count, and a
  line in its tooltip: "Flow: loot Kodo Meat for Cooking, 0 -> 8".
- **Missed quests**: quests you skipped in zones you've quested in (`/flow missed`).

### Professions
- **Crafting for skill stops at your training cap** (26.53.185): the run you started with Flow's Make button or Flow Batch ends when the skill can't rise any more, and Flow names the next tier and who
  teaches it. Before you craft it says if that tier can be learned already; at the cap the button is off, with the reason. Dishes for a quest, a writ or an upgrade go on, and so does anything you start yourself.
- **What this zone has for each gathering profession** (26.52.108, tabs since 26.52.125, not checked in game yet): one row of tabs at the top of the Flow Router,
  your profession step first, then Herbalism, Mining, Skinning and Fishing. Rest the mouse on one and a drawer opens over the steps: herbs and ore, the beasts
  you've skinned with their levels and leather, the beasts you've met and not tried, the zone's fish. Pointing at one lights its places on the map.
- **Skill plans**: for each profession, the cheapest path to the next skill cap: buy, learn,
  smelt, craft, gather or farm, with prices from vendors you've visited. These go into the route
  (`/flow prof plan`).
- **Guides** for Blacksmithing, Mining, First Aid, Cooking, Fishing and Herbalism, plus the
  recipes Flow has seen in your profession windows.
- **Gathering keeps up with the zone**: when a herb grows where you are that your skill can't
  pick, the route gets a step that names what to gather ("Pick Earthroot, Peacebloom or
  Silverleaf: Herbalism 35 -> 50 (Mageroyal here needs 50)"), taken in on the way behind your
  quests and shown as an area on the map; an empty spot is passed over after a few seconds.
  When your route is about to take you to a zone whose herbs are beyond you, that step comes
  before you leave.
- **Materials from the auction house**: a material nothing drops or sells becomes a step at an
  auctioneer, on a price Flow has seen ("Buy 57 Wool Cloth at the auction house (about 58s)").
- **Tools**: reminds you to buy the Mining Pick, Blacksmith Hammer or Fishing Pole (and a lure),
  and knows when you have one.
- **Chained professions**: fish you'll catch levelling Fishing count toward Cooking, so there's
  less meat to farm. Cooking goes to a real fire unless you can make a campfire.
- **Exactly enough**: the profession window gets a Flow panel with a Make N button for exactly
  what reaches your target, and a "that's enough" notice when you get there.
- **The professions card** pops up only for a main profession you've still to learn (with fewer
  than two) or when Flow's suggestion changes, never to train a tier: that's on your route and
  in Flow Improvements.

### Gear and items
- **How you got it** (26.53.94, not checked in game yet): on the tooltip of an item in your bags, your bank or worn: "Sent by Bagz, 2 days ago", "Came back from the auction house
  unsold, today (sent by Bagz)", "Looted from Mosh'Ogg Brute, today", "Quest reward: Raptor Mastery", "Bought from Nerrist". By itself for what a person sent, what the auction
  house gave back and gear that binds when equipped; hold Ctrl for everything else. Two of the same boots each have their own line; of things that stack it names the parts
  ("12 looted, 20 sent by Bagz"). No line when Flow didn't see it come. The names stay with this character and are never shared.
- **What gear changes for each spec** you ticked in "Keep set for" (26.53.181; the others with Ctrl), in every tooltip: their icons (Retribution, Holy, Protection), each with a green
  plus, a red minus or a yellow 0 (hold Ctrl for the item's whole score). On its icon a mark above each spec says the
  same (green arrow up better, red arrow down worse, grey dash about the same), compared with what the item would
  replace (two one-handers are judged as a pair against a two-hander), or with your gear set
  for that role (Equipment Manager or `/flow gear save`). With one spec ticked there's only the mark, no icon. Weapon speed counts for each spec. Balance and Elemental, a druid's and
  a shaman's second kind of damage, are there once you play them or tick "Keep set for" (26.53.179, not checked in game yet; their
  weights are a first guess).
- **Upgrades are said as they land in your bags**: once in chat, and the "!" button pulses.
  `/flow upgrades` lists what Flow finds now.
- **Make money at the auction house (experimental, off until you tick it)**: your Flow key takes out at the bank
  what's for the auction house, and at the auction house posts the next thing, one press an auction.
  `/flow money on | off` (also in Flow Auctions' own menu, its cog).
- **Your own trades of an item**: under Ctrl on its tooltip and at the bottom of Flow Prices: what you bought it
  at, what it sold for, what you posted, and how far ahead or behind you are on it. `/flow mail` says what was
  waiting in your mailbox when you last opened it.
- **Keep a number of something for later**: `/flow goal add <item> <count>` holds that many back from selling,
  from Flow Banker's sell rows and from a quest's leftovers (in the bank first); `/flow goal list`, `/flow goal
  remove <item>`. Each character has its own list.
- **Your materials in one plan**: `/flow materials` lists every material in your bags and bank, how many Flow keeps
  and for which profession (one you've only ticked "Keep for" keeps enough to skill 75), and where the spare goes.
- **What you hold comes first** (0.35.952): the skill plan makes what gives skill from the materials already in
  your bags and bank before it buys or farms anything ("Cook 12 Soothing Turtle Bisque (Cooking 130 to 142)", the
  bank fetch before it, the spices bought on the way), and has you learn at the trainer, at its price, the recipes
  you hold the materials for. Flow reads a profession trainer's list when you talk to one; until it has, one step
  asks you to. A material is no longer kept just because some recipe takes it: one you haven't learned keeps 20
  crafts' worth while a trainer can teach it, and nothing when no trainer you've seen does or it would be grey;
  the rest is sold or posted and the reason says why. `/flow held` lists each material, its recipes, whether you
  know them or where to learn them, and what was decided.
- **Waylaid Crates**: the Flow key reads a crate's label, fills it, and reads its Shipping Label, for a hand-in that
  pays Merchant's Favor. Flow weighs each crate (26.51.10): sold empty at the auction house unless a quest wants it
  or you'd spend its Favor on recipes for your professions (worked out from the Favor vendor's list and the Favor you
  hold), and then the cheapest crates are filled first, with the numbers in its reason. "Fill every Waylaid Crate you
  have spare materials for" (Flow Banker's cog, Making room) keeps the old way.
- **Kept things worth selling**: Flow Improvements names food, potions and things vendors won't buy that Flow keeps
  but the auction house pays well for, with what they'd fetch. Flow never sells them for you.
  A quest that asks for crates delivered ("You're Hired!") gets steps to get the materials and fill each crate
  first; delivering it and handing the quest in wait until they're filled. What your crafting plan counts on isn't used for
  one: the step says how many are to spare and what the rest are for (26.53.122, not checked in game yet). A crate you've filled is known in your bags
  (26.53.119, not checked in game yet): with enough of them the step says "hand in 2 sealed crates to Dokimi" and no more are
  asked for, they're kept with the quest's name in the reason, and with auto turn-in on each hand-in is pressed through until
  the quest has enough.
- **Craftsman's Writs are left to you** ("Special Deliveries", 26.53.139, not checked in game yet): each is handed in to a customer of its own,
  often zones away, and pays reputation and Favor, so neither they nor the quest that counts them are on your route by themselves, unless one can be
  done now and its customer stands beside a step of yours. The locked step says what each costs and where it goes. "Do this first" or
  "Only this quest" plans it: the cheapest writs to buy with what they ask for, each customer, then the hand-in. A writ's tooltip says its customer,
  what it asks for and what it sells for; reading one leaves its quest for you to take, and one you don't want is for sale when that pays.
- **Room in your bags before you need it**: the Flow key opens clams, crates and boxes early, while a slot
  is free for what comes out; with four slots free or fewer, an amber x marks the
  stacks that cost least to throw away (10 silver a stack at most, of what Flow would part with anyway: outgrown food, other
  classes' reagents), the cheapest in an amber box, and Flow Improvements names the same ones. `/flow bagroom`. A locked box isn't opened: Flow
  says what opens it (your Pick Lock or key, else a rogue) and what it fetches as it is.
- **Spell reagents by rank**: what each of your spells takes is read from its own tooltip, every class. The one it takes
  now is kept, an outgrown one sold; with none left, a line in Flow Improvements and a stop when a vendor of it is on
  your way. `/flow reagents`.
- **Herbs and ore on the minimap**: a thin ring on each spot near you that you can gather (the game's own
  yellow dot shows inside when one is up; grey while too far to tell, `/flow nodes seen <yd>`); the one the
  profession pointer aims at gets a ring of eight violet dots.
- **Quest reward badges**: the same spec icons and arrows on quest rewards: the big green arrow
  on the best upgrade for the spec you're levelling, else for another you ticked, or for the first in your own order of the ticks (26.53.181), with the spec's
  icon beside it; when none is one, a gold coin on the one that sells for most (wearable or not). The reward's tooltip and the chat line say which and why:
  "Best for Bear: +6 (you put Bear first)".
- **A number of something at a vendor** (26.53.92): the game takes one stack a purchase at most. With a step such as "Buy 32 Hot Spices",
  a button under the vendor's items buys the number you still need in one click, a stack at a time, each once the last is in your bags. Shift-click an
  item for a box that takes any number. The button names the item and the price, and the number where there's room (always when only part can be bought).
  Point at it (26.53.305, not checked in game yet) for the item's own tooltip, what this click buys and what for, what's in the way, and what the
  next clicks would buy when your route wants more there.
  Only for plain money, never without your click; it stops at the first error. The item's tooltip says "Flow needs 32: buy 20, then 12".
  Off: Flow Seller's cog.
- **Upgrades at vendors**: the same badge on gear a vendor sells, and one line in chat when
  something for sale is better for the spec you level as, or another whose set you keep, with its price.
- **Bag icons**: top left, what Flow will do with it: the (o) marker on what to read or use now (the
  step you're on uses it, or another you can do where you stand, or you can learn what it teaches;
  the tooltip says which), a bank icon on what Flow Banker will put in your bank at your next
  visit, the gold coin to sell, the auctioneer's mark for the auction house, DE to disenchant.
  Top right, what it is: a quest "!" for items your quests need, a profession's icon for its
  materials and tools. Along the bottom, spec marks per role. The tooltip lists every reason to keep an item (e.g. "Linen for
  First Aid"). A material your skill has moved past is let go ("your First Aid is past it"), a
  spare bag no bigger than the ones you wear or have in your bank is marked to sell, and something only another
  class can use ("Classes: Mage") goes to the auction house or a vendor.
- **Leftover quest items**: a quest item no quest in your log uses is looked up in the quest
  data: kept, with the quest named, when one you can still do uses it; sold or "destroy it"
  when its quest is done, or you can't finish it any more: you dropped it, its holiday is
  over, the game won't give it again, or you've outgrown it ("for Encrusted Tail Fins, which
  you dropped"). An item that starts a quest, or that a profession uses, is kept. An item a
  quest handed you counts too, whatever its kind. The bags and Flow Improvements say the same
  thing. Flow Seller's cog: "Sell a quest item you chose to sell".
- **Loot rolls**: the item on the roll window gets the same marks as your bags: the big green
  arrow and its figure for an upgrade, or what Flow would do with it (the gold coin to vendor,
  the auctioneer's mark, DE), and the spec marks along the bottom; with "Flow: Need, best for
  Cat: +2, the spec you play" or "Flow: no upgrade for your sets: Greed, then vendor it" above it. Flow never rolls for you.
- **Move the roll window** (0.35.941, not checked in game yet): Flow Edit Mode (`/flow edit`) and
  `/flow roll window` show a sample of Flow's own where the game's Need / Greed window comes up. Drag
  it and the game's roll windows come up there from then on, for every character (several rolls still
  stack upward as the game stacks them). "Game's place" on the sample (or `/flow roll window back`)
  forgets the spot. Until you drag the sample Flow touches nothing of the roll window.
- **Weapon skills**: Flow knows which weapon skills you've trained; an upgrade that needs one
  puts a weapon master step on the route. Weapons your class can never use are marked to sell.
- **Inventory** (`/flow inventory`): every item in your bags with what Flow would do (sell,
  auction house, keep), why and which rule said so, the vendor price and the last auction
  price. Saved with the diagnostics.
- **A second key for heals and potions**: turn on the self button and give it a key
  (`/flow selfbutton on`, `/flow selfkey <key>`). In a fight that key is your quickest heal;
  Shift, Ctrl, Alt and Ctrl + Shift with it cast your heal over time, your other heal, your
  healthstone or potion, and your bandage (`/flow carekeys`). Out of a fight the two keys
  split the same way: the self button's key is for **you** (heal up, eat, drink, bandage, a
  cure for yourself, your buffs, fishing), Flow's key is for **your target** (attacks on an
  enemy; heals, buffs and cures on a friendly player you target) and for **your group** (their
  buffs, cast straight on whoever is missing one). With your fishing pole on, the self button
  casts and reels in wherever you face water, and Flow's key puts your weapon back, whatever
  you have targeted (Flow HUD, Buttons, Key rules, turns it round). With an enemy in sight, it
  suggests your hiding spell before food or drink when eating doesn't undo it (Shadowmeld,
  Stealth); a druid's Prowl isn't, since eating takes you out of Cat Form. Flow learns from the
  game whether eating kept you hidden (`/flow hideeat`).
- **What your buttons held at the pull** (`/flow buttons pull`): at the start of every fight Flow
  notes what each of your easy buttons and each Shift, Ctrl, Alt and Ctrl + Shift press was set to
  cast for that fight, and why (the class's spell for the fight, the plan's pick and its score, your
  form's spell, a key held back because it would drop your form), with your form, stealth and
  target. The last 20 fights are kept with the diagnostics, and a death report says what was on
  your keys.
- **Flow Meters**: small lists from the game's own counts. Right-click them to choose:
  - **Show**: in combat, in group (the usual; a training dummy counts), always, or **Hide**. Hidden,
    they come back with the Meters tick (Flow menu, Flow windows: unticked exactly when hidden) or
    `/flow meters on`.
  - **Meters**: any of threat on your target (pets too), damage per second, total damage, healing per
    second, total healing, damage taken, interrupts, dispels and deaths; one or several.
  - **Rows of meters**: 1 (side by side) up to one above the other; 4 meters in 2 rows are a square.
  - **People in each meter**: 2, 5 or 10 (the group's row on top).
  - When they show (in combat, in a group, always), and this fight or all fights since a reset.
  - **A whole dungeon run** (not yet checked in a dungeon): inside a dungeon or raid a small
    **Fight / All / Run** switch stands above the meters. **Run** shows each member's total damage,
    healing and interrupts for your whole stay. Tick **Taking part** in its right-click (off at first, 0.35.993) and each name reads "Ana (3/10)": in 3 of the
    run's 10 fights (its heading's tooltip says so); the meters' tooltip has each one's share of the time in combat, red under 60% of the
    fights. So someone with high DPS who joins few fights stands out. Hover the meters for the full
    lines. A run survives a death, a `/reload` and a step outside (the same dungeon within 30
    minutes); the last 5 are kept, to pick from in the right-click menu. `/flow meters runs`.
- **A threat bar on enemy nameplates**: in a group, a thin bar under each enemy's health bar from the moment anyone
  of you fights it (26.53.300, not checked in game yet). The gray band is the other player's threat: the tank's, or while you tank the closest one's. The thinner
  line in its middle is yours. Whoever has the enemy sets the length, by how much threat they have, on one scale for every enemy; where the other one's end
  meets it, it turns. So the longest gray is the one the tank has most on, and while you tank the shortest is the one to hit next. Your line is green when
  all is well, yellow from 75%, red from 90% or when it's on somebody it shouldn't be on. It works where the game hides threat numbers
  (dungeons), and turns round at once when a druid changes form. `/flow threat on|off`, `/flow hud nameplates` to see each picture,
  `/flow threat badge` for a small number at the side instead.
- **Flow's own slim nameplates** (on unless you switch them off): each enemy as a few flat bars: name, health, threat, and
  your combo points on your target. While it casts, the spell with the seconds left: amber
  you can interrupt, grey you can't. Combo points as dashes or dots. Numbers (26.53.101) for none, your target or all enemies.
  Words (26.53.223, not checked in game yet) says where they stand: health in its bar with the level and name alone over it and the rest as thin lines (26.53.260, the first choice), the numbers in the bars with the level and name above, everything in the bars, or all above thin bars; Letters how large they are, and the bars with them.
  The threat bar says "Threat 82%", always yours: at 100% you have it. Health as (26.53.237, not checked in game yet) is three ticks, amount, total and percent, each on its own; where there isn't the room the total goes first, then the percent, and the page says so. Line round bars: none, or a black line of 1 or 2 of your screen's pixels round every bar.
  At the left (26.53.153, not checked in game yet) the level in the game's own colours for how hard it is for you, a skull for a boss, the game's dragon for an elite or silver star
  for a rare one, and the raid mark. At the right (26.53.161) what a quest of yours wants of it, with your count. Your target's picture right beside the bars, still and round, in a ring of its level's colour or its dragon frame, or moving, in a square with a thin line of that colour and the dragon or star small at its corner (26.53.202), if you choose one. Each sign keeps its corner (26.53.253): the (o) upper right, the raid mark upper left, Horde or Alliance lower left, the level lower right in a bubble; the same, mirrored, on your target's frame, which has your quest's count in the name's line too.
  The gaps between the bars clear, black or none; a thin line on your target's health where Execute or
  Hammer of Wrath starts to work. Your debuffs stay as they are; the threat line has a tick of its own.
  Friends, other players, the people of a town and pets have the same look with only what fits them (26.53.188, not checked in game yet): health by class or green, heals on their way and shields, a red name for a player you can fight,
  a level and a name alone for the people of a town until they're hurt. "Enemies only" gives all of those the game's own back; whether friends have nameplates at all is the game's setting, which Flow leaves alone.
  Try them in `/flow frames`; `/flow plates on|off|everyone|enemies`, or Flow HUD, Nameplates.
- **How many you have**: every item's tooltip says how many you have, split between your bags
  and your bank.
- **Your buffs on a player's tooltip**: hover a friendly player and see, for each buff you give
  others, whether they have it (from anyone, a group or stronger version too) or it's missing.
- **A form's new spells on that form's bar**: a spell the game drops on your bars that needs
  Bear Form, Cat Form or a stance is moved to that form's bar.
- **Flow Improvements in colour**: white for worth doing, yellow for close to a limit or important,
  red when you're losing something until it's done (a profession at its cap, full bags). It stays on unless
  you turn it off (0.35.967: a tick in Flow Settings, Show, and in the ! button's menu, or
  `/flow advice off`); off, nothing is said in chat by itself either, and `/flow advice` still lists it.
- **Quest items in your bags** (`/flow questbags`): what clears each one. With nearly full bags a
  finished quest's hand-in always stays on the route, comes early and says how many slots it frees;
  Flow Banker puts away what waits for another continent or another quest, and offers it back when
  a quest here needs it.
- **Gear set icons on your bags**: an icon for each of the game's equipment sets beside the Flow Banker
  tab, click to put it on. In a fight (26.53.40, not checked in game yet) the click waits: the icon glows gold with a small clock, and the set goes on
  as soon as the fight ends; click again to cancel. The one you're wearing has a gold edge. Point at one (26.52.83, not checked in game yet) and the pieces
  it would take from your bags light up, and its tooltip lists what goes on, what that replaces, and what's in your bank or gone.
  Drag an icon to put your sets in another order. Right-click one to leave a slot alone or put in what you're wearing there, save
  what you wear into the set, move, rename or delete it, or open the game's Equipment Manager.
- **A deleted gear set can come back**: Flow keeps a copy of each of your sets. When one is
  deleted, its pieces aren't sold, auctioned or banked away while the copy is kept, and a gear set
  icon's right-click menu (Deleted sets) restores it in the game under its old name and picture, or
  lets it go. `/flow sets`.
- **Sets Flow builds**: a spec's set gets its spec's icon, and Flow can build a Fishing set (your
  pole): one click on its icon and you're fishing. Right-click a set's icon for its picture, the
  icons' size and the sets Flow can build. Every set has a default picture (its spec's, or Fishing's):
  "Reset to the default" puts it back, in the game's Equipment Manager too, and "Make this the
  default" makes the picture you chose the default for sets of that name on all your characters.
- **Sets keep up with your upgrades**: clicking a spec's set icon also puts on everything in your bags that's
  better for that spec and saves the set; an upgrade you put on while in a spec's set is saved into it. What's better
  but stays behind (worth real gold unbound, too high a level, a weapon skill, a slot left alone, in your bank) is named on the
  icon's tooltip and once in chat, and has a yellow arrow in your bags.
- **Keep set for**: a tick for each of your specs under your bags (below the money line). Ticked, its gear is kept, has its icon and counts as an
  upgrade; unticked, gear that's only good for that spec is sold like any other you don't need. Gear shows the icon of each ticked spec's set it's in, side
  by side. A set Flow built for a tick leaves the game when you take the tick off; one you made or changed stays, and a right-click on the tick offers to
  delete it (26.53.229, not checked in game yet). Drag the ticks (or right-click one) to say whose upgrade
  is picked first (26.53.181, not checked in game yet). Build sets makes the game's own
  equipment sets for the ticked ones (`/flow keepsets`): each spec's own set goes on, then what's better for it, it's saved,
  and your own gear goes back on. If a piece is missing or a fight starts, that set stays as it was and Flow says why. What a set was
  before it was saved over is in its icon's right-click menu ("Back to how it was before ...").
- **What to sell and what to keep** (26.53.76, not checked in game yet): click a thing in the Flow Seller to keep it,
  Shift-click one on Flow Banker's Deposit to sell it. Every such choice, also for things you don't have now, is behind
  the Flow Seller's Overrides button (and Seller overrides in the Flow menu, Windows), with what Flow sells from your
  bags under it: click a line to flip it between sell and keep, Shift-click to mark it to destroy, right-click for
  Flow's own choice; "Reset all" drops all your choices. Alt-click a thing on Deposit you once bought back to let Flow
  sell it again.
  A step that has you fetch something ("Get from your bank: 5 Mild Spices") comes out with Flow Banker's
  Withdraw, and the window opens on it at the bank. Flow never moves a thing one way and then
  back: what's parked for a quest across the sea stays parked until you're there. A quest's thing in your bank or mail
  counts as one you have in every list of Flow's, though the game counts only your bags (26.52.122, not checked in game yet).
- **Materials go to the auction house, unless a vendor pays about as much** (after the house's cut and the
  deposit, the same rule as Flow Auctions' Sell list; with no price yet they're looked up there first); an item bought back from the vendor's own
  Buyback tab isn't sold again.
- **Paladin seal and blessing**: your pick in Settings (`/flow seal`, `/flow blessing`); in Auto,
  the one you last cast on yourself for your role, else your role's own. Your role is the one you
  chose under Your role, else your talents, else your class. A seal you cast in a fight counts for
  that fight.
- **Buying what your route needs** (26.51.41): each press of Buy for my route (or a Buy row) does the next step and
  says it: Buy (looks the item up, first in line even while Flow reads prices), Buy 2 (asks the game the price), Pay.
  What can't be done now is greyed, and pointing at it says why. What you bought counts at once, while it's on its way
  by mail, so the row and the route's step go straight away, and a step never buys past what it needs ("You already
  have 2 of 2 Bloodbelly Fish"). `/flow buylog` shows what Flow did there, with its times.
  Every step that sends you to the auction house is on the list, by name and number (26.52.30, not checked in game yet):
  quests' and professions' materials and Well Fed food alike. When all of it is bought, the step sends you to a mailbox.
- **Flow Trader**: when Flow reads the auction house's listings it looks for deals: listed under what
  a vendor pays (a certain gain), or at half an item's usual price or less (buy and post again: a
  guess). Flow Auctions' Buy view lists them as a table: the item (its link: point at it for the
  game's tooltip, then why Flow suggests it and what happens after you buy), what you pay, what then
  happens (sell to a vendor, or where Flow Auctions will post it), and the gain, with a button; every
  payment is your click (`/flow trader`). Filters show vendor flips only (a certain gain), resale only
  (a bet on the market) or your route's purchases. Only good bets are offered: a vendor flip gains at
  least 20s, a resale at least 50s even when its first post comes back unsold, and if it never sells,
  what you'd lose selling it to a vendor after two lost deposits is at most half that gain. Grey
  things are never bought to resell, nor a plain thing whose "usual" price is far over what a vendor
  pays (an asking price someone keeps up, not a market), nor anything whose price swung wildly
  between Flow's earlier reads (`/flow trader min vendor|resale <silver>`). When your route sends you there to buy something
  ("Buy 8 Dig Rat at the auction house"), that item heads the list with the same Buy button.
- **One Flow line on an item's tooltip**: what Flow does with it, whether it goes to your bank,
  and the reason that matters. And where it comes from: who sells it and for how much ("Sold by
  Kaga Mistrunner (Thunder Bluff) for 10c"), or what it drops from or is found in, and how many fit
  in one stack. Short by default: one line of each thing Flow knows, under a thin rule, and "Hold Ctrl
  for details". Hold Ctrl for all of it, a rule between each part, with the auction house's lowest,
  highest and average prices, how they moved, and what a vendor pays (Flow Settings, Loot and selling).
  The auction price names its house and is your own side's; in a neutral town, and with Ctrl anywhere,
  the neutral house's is under it.
- **Flow Prices**: an item's auction price over time as a chart, a named line for your own side's auction
  house and one for the neutral house, time to scale, a dot for each
  visit to the auction house (hover for the price and when), with the averages of the last 7 and
  30 days and your own buys, posts and sales of it as coloured marks. Ctrl + scroll over the chart
  zooms in on the latest prices and back out. Alt + click an item (bags,
  chat, a row of the auction house's own lists, the Auctions tab included, or any of Flow's own
  lists), click a line of Flow Banker's Prices, or `/flow price <item>`.
- **Flow Auctions**: at the auction house, what Flow would post and at what price; one click
  posts each, and each row says what it earns over a vendor. Nothing is listed that a vendor
  would pay more for, after the house's cut. What keeps coming back unsold becomes a vendor item.
  Anything else you want to post (26.53.24): right-click it in your bags with Flow Auctions open, or drag it onto the
  window. It's the first row until it's posted, you right-click the row, or you leave.
  Each row has the price each in gold, silver and copper boxes (numbers only; Tab goes from one
  to the next) and a box for how many, kept until you change them, and two buttons: "Post N"
  (the number in the box) and "Post 1", both at your price (even where Flow wouldn't list it).
  With only one to post, there's just "Post 1".
- **Bigger bags for your bank** (26.52.119, not checked in game yet): a bag you carry that's bigger than one in your bank's bag slots is
  kept, and "Swap bag" on Flow Banker's Summary puts it there. The one that comes out is sold or auctioned.
- **Flow Banker**: at a bank it opens on a Summary of what goes into the bank and what comes
  out (point at a line to see why), with Deposit, Withdraw and Move all. Deposit shows your bags and Withdraw
  your bank, both as a grid (26.53.76, not checked in game yet): the green ones move, the grey ones stay, and a gold
  edge is your own choice. Click a thing to switch it, right-click for Flow's choice; it's one choice for both, so what
  you take out isn't put back. Each button says how many stacks go now, and grey, why not; pointing at a thing says where it goes
  and why. Overrides on either lists what you switched yourself. It puts away what
  you won't need soon (materials Flow keeps for
  later that no step on your route uses) at a click; the route adds a bank  step when one is on your way. Away from a bank its Bank view shows what was there
  when you last opened it (laid out like the bank, your things from the top left), and
  Prices what Flow last saw at the auction house. A Flow Banker tab on your bags and
  on the bank window opens it (`/flow banker`). An NPC the quest data calls a banker who opens
  no bank is learned as not one.
- **Leave junk behind when looting** (Flow Settings, off by default; `/flow loot nojunk`): Flow
  loots everything but grey items and closes the window, with a note by your cursor naming what
  it left; open the corpse again to take it by hand. Not for skinners: a corpse with junk still
  on it can't be skinned, and Flow says so when you have Skinning.
- **Flow Seller** (on top of the vendor window, or under it with a tick in Flow Settings, Show; fold it with its title bar; your overrides anywhere: Windows, Seller overrides): at a vendor Flow auto-sells grey junk and everything else it marks "sell"
  (outgrown gear, food and drink you've outgrown...), 12 a visit, the size of the buyback tab.
  One item at a time, all the junk first, so your own items are the last sold and the ones the
  buyback tab keeps; "Buy back" lists only what the vendor still holds. With your bags nearly full it offers
  "Also sell N crafting items to make room" (its tooltip: each item's vendor and auction house price, and what you'd
  give up); it never sells those by itself.
  It never sells profession tools or materials you need. Green gear and better materials go
  to the auction house only on a price Flow has seen that beats the vendor after the cut and
  the listing fee; with none known they're vendored (rare gear is always held). Ammunition
  your class can't shoot and other classes' spell reagents are sold too. Buy any item back with one click, and
  Flow then never sells it again. Auto-sell has its own switch on the drawer and in Options.
  What you sell by hand is that one sale: a line says "Just this once.", with "Always sell it" if you do want that. A choice
  that lasts says so as you make it, with "Undo" beside it, there and in Flow Banker.
  With full bags a "sell at a merchant" step goes on the route. After 12 sales the drawer says
  why it stopped and what selling the rest costs you.
- **Skill books**: tells you to hold "+N skill" items until the last points before a cap.

### Progress advice
- **Advice list** (the round spyglass button with a count): spells to train (with cost), items
  to equip, professions behind your level, talents and habits from your best fights. Rows that
  are places route you there.
- **Your choices** (`/flow choices`): every spell you cast in a fight is set beside what the
  target button advised at that moment: cast as advised, your key while the advice was a bar
  spell, or your own pick. For the differences Flow notes the situation (moving, the enemy on
  you, the advice out of range...) and compares kill speed in fights with and without that
  choice. The rotation is tuned from this report: a pattern with a reason becomes a rule.
- **Training and talents**: trainer reminders, profession targets for your level, and spec
  advice (`/flow spec`, which leads with your own spec: "your spec: Protection; Flow plays you as this", the
  fastest levelling spec as a note).
- **Flow Talents** (`/flow talents`): your talent trees as the game has them, with Flow's
  levelling build over them: what to take with the points you have now (gold), what comes at
  each of your next levels, and where the build ends up (druid: 5 / 41 / 5). Hover a talent
  for the game's own text and why it's in the build. A reference: you spend the points.
  Every class has a build; all but the druid's were written from general knowledge and say
  "not checked in game yet" until they are. A build is one registration per class (`talentBuild`).
- **Flow buttons on WoW's windows**: a Flow tab standing on top of the game's talent
  window, spellbook, profession window, character window and group finder opens the Flow view that goes with
  it (Flow Talents, Flow Key Bindings, Flow Professions, Flow Improvements, Flow Dungeon Map). Nothing opens until
  you click. `/flow buttons`; one registration each (`gameButton`).

### Quality of life
- **One bar style** (26.53.252, not checked in game yet): nine fills, from flat to rounded, in a dropdown that shows each one; point at it and the samples
  show it, click and every bar of Flow's follows. Nameplates and unit frames can have one of their own. Flow HUD, Nameplates, or Unit frames, All: "Bars".
- **Flow HUD** (26.53.219, not checked in game yet): the one window for your buttons, cooldowns, buffs, cast bar, unit frames and nameplates, a tab each.
  The buttons' set-up is as it was. Cooldowns and Buffs have a sample now, and the rules for what your keys cast are under Buttons, Key rules.
  `/flow hud`, with a tab's name after it if you like.
- **Flow Unit Frames** (0.35.980; off until you switch them on: Flow HUD, Unit frames, or `/flow frames on`): Flow's own
  frames for you, your target, your focus, their targets, your pet and your party. (26.53.280) Each has a full or a slim look, its width (the bars', whatever the height and the picture beside them: 26.53.280) and height (four to click, a number of your own, or the corner dragged in Flow Edit Mode: 26.53.317), a picture at the left or right, the name over the bars or in them, power, a cast bar, and two areas,
  debuffs and buffs: off, above, below, left or right, four sizes, how many, and all, yours or what your class can remove. (26.53.175) Your raid too, in groups of five, and on party and raid the buffs you give: there, missing (red) or not known (a question mark). (26.53.176) Bosses, and your party's pets if you tick them; Copy from makes one frame like another; the level on or off for each. `/flow frames`, the page Unit frames, has a sample of each and its choices; All is what they share with the nameplates. Move and size them in edit mode (right-click a Flow button, Edit buttons: drag,
  mouse wheel). The game's own player and target frames go while they're on (0.35.993); untick "Hide the game's own player and target frames" (or `/flow frames game show`) to keep them, or
  switch Flow Unit Frames off: they come back as they were. (26.52.19) Each goes only while Flow's own stands in for it, and is kept away; combo points, totems, a druid's mana in a form and the pet's happiness stay. Flow Edit Mode stands them up to drag too, each drawn as it will look, with its name on it; a click on one shows its choices on that same page, where "Casting" and "Full of buffs and debuffs" work on the frames on your screen as well (26.53.205). The click-casting card (hold Shift, Ctrl or Alt) comes up over them as over the game's (0.35.994). Frames set against each other are locked together and move as one, the party, pets and bosses from the start (26.53.211). Which frames show, lock and First places are under All; right-click a frame's handle in Flow Edit Mode for its size and its first place (`/flow frames menu target` opens its choices; "Lock Flow Unit Frames"); "Edit Flow's frames" in the menu of a right-click on anybody's frame goes there too, and "Hide WoW's" under All has a tick each for the game's unit frames, party and raid frames, buffs, debuffs and the raid's strip (26.53.207); kept per character (0.35.1004). Not checked in game yet.
- **Flow Top Bar** (0.35.979; off until you tick it: Flow Settings, Show, or `/flow infobar on`; not
  checked in game yet): a bar at the top or bottom, or one you place yourself, with the items you pick: gold,
  bag room, durability, experience, the clock and more. Click an item for its options; right-click the bar to
  choose items and where it sits. A second tick, also off, moves the minimap and buffs down under a bar at the top.
  At the top it spans the screen with the minimap where the game (or its Edit Mode) puts it (0.35.1022), or out of sight and popping out from the location item with Minimap: In the bar;
  Mail, Calendar and Add-on buttons items gather what the minimap showed, the add-on buttons in one menu (0.35.1014);
  a Coordinates item puts them in chat on a click, in Flow Copy on Shift-click (0.35.1017); "Flow Top Bar at the bottom of the screen" puts it above the
  action bars (0.35.1001). Thin XP and reputation strips run along it, and "Hide the game's XP and reputation
  bars" fades the game's own while they do (0.35.1002). A Professions item has a tile for each of yours: level, bonus, and a click that opens it (26.53.75). A small dot on one: its next rank can be learned close by (26.53.203, not checked in game yet).
  Point at the reputation strip or item for what that reputation is good for: the quests that raise it, and what its vendors sell for a standing, learned as you open them (26.53.199, not checked in game yet).
  Right-click any item for its own options: the bags' slots strip (drag bags on and off) and "Hide the game's bag bar", which hearth to use, when durability warns; click the hearthstone's icon to use it, Friends online for the friends list; durability's tooltip lists each item and a repair estimate (26.51.5).
  Click the calendar for the game's calendar, Guild online for the guild window; "Other add-ons' minimap buttons" gathers only real ones, by name and icon (26.51.3).
  Beside your gold stands about what the things Flow would sell now bring; hold Ctrl over it for the dearest and the prices' age, click it for Flow Auctions, right-click it to turn that off (26.53.60, not checked in game yet).
  A Quests item counts your quests ("32/40") and opens the quest log; the free slots can be your bags', your bank's as of your last visit, or both, with Ctrl-click (26.53.254, not checked in game yet).
  On the right the clock stands outermost, then the zone, then the coordinates; click the zone for the world map, again to close it (Ctrl + click with the minimap in the bar; 26.53.208, not checked in game yet).
  Its clock shows server time, local time or both, marked S or L; click it for the next (0.35.1052). Click its free-slots item to open every bag (Shift: the keyring); "Fold the game's bag buttons into one" folds the
  game's bag and keyring buttons into it (0.35.1003).
- **Flow Buffs** (0.35.974; off until you tick "List my buffs and their time left" or type `/flow buffs on`; not
  checked in game yet): a plain list under your player frame of the buffs on you with the time left,
  at most 8 rows and then "+N more". Move it in Flow Edit Mode. (26.52.2) Right-click a buff for its options:
  how many (4 to 32, or all), a list or icons in rows, icons per row, the list's width, the icon size, which way it
  grows, your debuffs (with your buffs, after them, or since 26.53.247 at the right or the left of them, in a size and look of their own,
  and how many), the order (26.53.247: short ones at the end that grows, so that the rest stands still; soonest to run out first; or the game's), and (26.52.107) "Collapse
  always-on buffs": forms, tracking and auras as plain icons at the bottom, under the timed ones. (26.52.111) "Icons across"
  (left, center, right) and "Icons up and down" (top, middle, bottom of their room) say where the icons stand. The same options stand in
  Flow HUD, Buffs. Changes show at once, in a fight too. (26.52.18) Point at a buff for the
  game's own tooltip: what it does, its type and the time left; so do the buffs and debuffs on Flow Unit Frames. (26.53.241, not checked in game yet) The time on each of those stands small at its lower edge and never reaches into the next; Times on icons in Flow HUD: under ten minutes, all, or none.
  (26.53.207) While it's on, the game's own buffs are hidden, and its debuffs while Flow Buffs or your own frame shows them (untick "Hide the game's own
  buffs" or "... debuffs" in its menu); a debuff you get in a fight is drawn by the game in Flow Buffs' look, since it tells add-ons nothing of it then.
  (26.52.28) "Show weapon enchants in that list" adds a row for the stone, oil or poison on each weapon: its name, the time
  left and the charges.
- **A search box on the macro icon window** (0.35.969; off until you tick it: Flow Settings, On your screen; not
  checked in game yet): type part of the name of a spell you know or an item in your bags.
- **Settings as a line of text** (0.35.970): `/flow export settings` shows your on/off ticks as one line to copy;
  `/flow import settings` opens Flow Settings Import, where a pasted line lists every tick it would change
  before you press Apply. On/off ticks only: not sliders, choices, keys or where windows are.
- **An NPC with one line has it picked** (0.35.971; off until you tick it: the cog of Flow's bar on the quest window, or
  `/flow onechoice on`; not checked in game yet): a banker, trainer, flight master or auctioneer whose window
  holds exactly one line opens at once. Not with Ctrl or Shift held, not with a quest there.
- **Each character keeps its own**: fights, trainer, recipes, profession plan, role, skipped
  steps and the like are saved per character, so "Ways to improve" and the route are about the
  character you're on. Settings, learned trails and NPC places are shared by all of them.
- **Every option is on the thing it changes** (26.53.210, not checked in game yet): right-click the arrow, the Flow Tracker's title,
  Flow Top Bar, the Flow button on the world map (the minimap's are in its menu), Flow's bar on a quest window, or any Flow window's title bar (its cog
  opens the same). How the route is planned is in the Flow menu, "Planner". Your buttons and what your keys cast, cooldowns, buffs, unit frames and
  nameplates are in Flow HUD (`/flow hud`, 26.53.226).
- **Options > AddOns > Flow**, and under it a sub-page for each subject and for Suggested WoW settings
  (0.35.1046; `/flow settings gear` opens one): what's global, grouped by when you use it
  (or, picked at the top of the page, filed by subject). "Show" has what's on your screen at all. The search box finds every option: one that's somewhere else says where, and a click opens it. Kept apart, Flow's suggested WoW
  settings (auto loot, nameplates, target of target, camera zoom, the camera staying where you
  put it, the low-health warning, health and mana numbers on your and your target's frames,
  the Interact key reaching objects, timestamps...) with a "Use
  Flow's suggestions" button. When an update adds a suggestion, the page shows once more.
- **Quests accepted and turned in for you**: talk to a quest giver and Flow turns in your
  finished quests (you pick when there's a choice of rewards), then accepts new ones by two ticks
  on a Flow bar on top of the quest window: **Accept Flow's route** (on to start with: only the
  quests your route has you pick up, and one an item of yours starts; take any other yourself) and
  **Accept everything** (every quest offered, grey ones too). One that starts an escort or a fight at once
  waits for you to press Accept (26.53.31). Repeatable hand-ins are always yours. A quest left to you says why in a line over
  that bar, with what changes it in its tooltip (26.53.69).
  The quest a turn-in opens is taken too: Flow waits a moment for the route to hear of it.
  A quest you take yourself in a zone you haven't ticked asks if you want to quest there. Hold Ctrl
  (or Shift) as you click an NPC to do the whole visit yourself: nothing is accepted, handed in or picked for
  you, through every window, until it's closed and you click again without Ctrl (26.53.35). `/flow turnin on|off` and
  `/flow accept route | all | off` set the ticks too.
- **Nearest repair, vendor, flight master, innkeeper, banker, auctioneer or mailbox**: right-click
  the arrow, or `/flow way repair` / `vendor` / `flight` / `inn` / `bank` / `auction` / `mail`.
- **Learns where things are as you play** (every NPC you talk to and what they do, for all your
  characters; `/flow places`), and you can **share** that with every Flow player: opt in, NPCs
  only, nothing about you ([docs/SHARE-PLACES.md](docs/SHARE-PLACES.md)).
- **Starting up**: the buttons, their keys and the nameplates' threat bars in the first frame, from what they last held; then the Flow Tracker and the arrow, the route, advice and prices, and the rest, one at a time when there's no fight and
  the game runs smoothly (in a long fight a small one now and then). Opening a window that needs one runs it at once. A `/reload` in a fight, or in a group inside a dungeon, skips the self-tests and most of the diagnostics.
- **Performance**: `/flow perf` shows Flow's CPU and memory per part, and which long runs you could have seen (26.53.127); it's saved with the
  diagnostics so slow spots get noticed.
- **Key binding mode** with save/undo/cancel (`/flow bind`). Spells you learn go into one
  **Flow Spells** list: drag each to a bar, or Bar / Key / Skip per row, or **Place all on
  bar**. `/flow keys` lists the keys that cast a spell directly, not from a bar (the game's Key
  Bindings window doesn't show those).
- **Colour-blind palette** for the route (in `/flow settings`).
- **Tooltips with room**: a tooltip Flow opens is wide enough for its sentences.
- `/flow help`, `/flow settings`, chat timestamps, and Ctrl-drag to move
  any Flow element.
- **Problems Flow notices by itself**: `/flow problems` lists Lua errors in Flow, blocked actions,
  frames off the screen and screen changes, each once with how many times; the diagnostics carry it.
- **Walked paths on the world map**: a tick in the world map's Flow button menu
  shows the paths Flow learned from your walking, bold where you walk often. Tracks
  walked close together join into one path in their middle (how close: "Walked tracks join within",
  8 to 40 yd), so your walks shrink to a few clean paths, which the arrow follows. The route's dotted
  line on the map follows them too, and a path you walk often is followed even round to a gate. Flow Settings'
  "Draw the walked paths made clean (roads)" ("Made clean (roads)" under that tick) draws them as roads instead (tracks side by side as one),
  made while you play; a path with no road is drawn as walked (26.53.312). `/flow paths`,
  `/flow paths tidy`, `/flow paths clean`. Where two paths cross but you never got from the one to the other (a bridge, a tunnel,
  a hall over a passage), the second is pale blue, rose or sage round that spot, until a walk of yours joins them (26.53.170, not
  checked in game yet; the arrow doesn't go by it yet).
- **Drops (one-way ground)**: a fall of a second or more (off a cliff or a ledge) is remembered as a
  drop, and the arrow never leads you back up it, nor down one long enough to hurt.
  Nothing is drawn for it: it only steers the route. `/flow drops`.
- **Places that survive a new screen**: Flow keeps where you put each element from the nearest edge
  or the middle, and puts everything back after login and when the window or UI scale changes
  (Remote Desktop, a second monitor). `/flow screen` lists them, `/flow screen fix` puts them back.
- **Self-tests**: `/flow test` runs Flow's built-in checks over a few seconds while you play; Flow Self-Tests shows how far
  they are, with a Stop button (26.53.51, not checked in game yet), and at the end View to Copy for the results, which say
  which run they are (26.53.120, not checked in game yet). A developer install also runs
  them at a `/reload`, once a version.
- **Ask Claude from the game** (optional): `/claude make the arrow green`. A Claude session on
  your PC (Claude desktop or Claude Code, told to "watch Flow's in-game chat") picks it up through
  a small script, can answer and change Flow itself, and the answer shows in chat after
  `/claude`. The same script keeps a GitHub clone of Flow up to date by itself. Setup:
  [docs/ASK-CLAUDE.md](docs/ASK-CLAUDE.md).

## Requirements and companions
- World of Warcraft: Forever (interface 16001).
- Recommended: **Questie** + **QuestieDB**. Flow reads their quest and NPC data at runtime for
  the arrow, map route, missed quests and quest-item keeping. Nothing is copied from them.
- Optional: **Auctionator**, for auction house prices in sell decisions.

## Commands
`/flow help` lists them by topic, and Tab completes a command you've started (`/flow dun`, Tab) and lists
what can follow it (`/flow plates`, a space, Tab).
Most have a place to click as well; [docs/FEATURES.md](docs/FEATURES.md) says where. All of them:

- **Your buttons and keys:** `/flow settings`, `/flow jobs` (edit the buttons; `keys`, `swap 2 3`,
  `default`), `/flow buttons` (`pull`, `pins`, `on|off` for Flow's tabs on the game's windows),
  `/flow bind`, `/flow keys`, `/flow key test`, `/flow rot` (`why`, `guide`, `on|off`, `lock|unlock`),
  `/flow action`, `/flow buffbutton` and `/flow buffkey`, `/flow buffkey2` (also `/flow selfbutton`,
  `/flow selfkey`, `/flow selfkey2`), `/flow carekeys`, `/flow cooldowns`, `/flow ranks`, `/flow spec`,
  `/flow seal`, `/flow blessing`, `/flow clicking`, `/flow clicks` (`macros`), `/flow newspell`, `/flow autoplace`,
  `/flow sheen`, `/flow healthfade`, `/flow adapt`, `/flow audit`, `/flow mark`, `/flow choices`.
- **The route and the arrow:** `/flow nav` (`why`, `on|off`, `include`, `xp|distance`, `sort`,
  `steps`, `skipped`, `unskip`, `arrow`, `arrowcolor`, `profarrow` (`on`, `off`, `echo`), `markers` (`dots`,
  `arrows`), `professions`, `learn`, `forget`),
  `/flow tracker`, `/flow way` (`repair`, `vendor`, `flight`, `inn`, `bank`, `auction`, `mail`,
  `clear`; `/way` too), `/flow zones`, `/flow where`, `/flow hearth`, `/flow nearfirst`, `/flow hop`,
  `/flow areas`, `/flow overlap`, `/flow legs`, `/flow gates`, `/flow crossings`, `/flow rides`,
  `/flow focus` (your custom route), `/flow look`, `/flow follow`, `/flow tracking`, `/flow gamepin`.
- **The map:** `/flow map` (`on|off`, `opacity`, `move`), `/flow paths`, `/flow cleanmap`,
  `/flow nodes seen`.
- **Quests:** `/flow questlog` (`left`, `zones`), `/flow questline <quest number>`, `/flow accept`,
  `/flow turnin`, `/flow quest` (`plates`), `/flow missed`, `/flow leftovers`, `/flow questbags`,
  `/flow tidy`, `/flow fornow`, `/flow questitems`, `/flow questshare`, `/flow escorts`, `/flow repeatables`, `/flow classquests`, `/flow reagents`,
  `/flow rep`, `/flow boons`, `/flow journal`, `/flow spots`.
- **Dungeons:** `/flow dungeonwindow` (Flow Dungeon Quests), `/flow dungeonmap`, `/flow dungeons`
  (`leave`, `back`, `off`), `/flow dungeon`.
- **Gear, bags and the bank:** `/flow gear` (`sets`, `set`, `save`, `forget`, `offspec`, `why`),
  `/flow keepsets`, `/flow sets`, `/flow talents`, `/flow advice`, `/flow roll` (`window`),
  `/flow upgrades`, `/flow bags`, `/flow bagborders`, `/flow inventory` (`/flow inv`), `/flow find`, `/flow findquest`,
  `/flow goal`, `/flow sell`, `/flow banker`, `/flow loot`, `/flow lootroom`, `/flow vendortalk`,
  `/flow onechoice`.
- **Professions:** `/flow professions` (`/flow prof`; `plan`, `remind`), `/flow craftplan`,
  `/flow batch`, `/flow gather`, `/flow held`.
- **Auctions and gold:** `/flow auctions`, `/flow trader`, `/flow price <item>`, `/flow ah`,
  `/flow gold`, `/flow market`, `/flow posts`, `/flow book <item>`, `/flow farming`, `/flow trades`, `/flow mail`, `/flow buylog`,
  `/flow exp`, `/flow money`, `/flow materials`.
- **Fights and groups:** `/flow meter`, `/flow meters`, `/flow deaths`, `/flow threat`, `/flow plates` (`on`, `off`, `everyone`, `enemies`, `config`, `numbers`), `/flow combo`,
  `/flow speed`, `/flow fights`, `/flow log`, `/flow party`, `/flow invites`.
- **Your screen:** `/flow edit`, `/flow setup`, `/flow screen fix`, `/flow reveal`, `/flow errorband`,
  `/flow zoom`, `/flow audioreset` (WoW silent after your speakers came back from a sleeping screen
  or Remote Desktop), `/flow bonus`, `/flow infobar`, `/flow frames` (`config`, `on`, `off`, `reset`, `scale`, `text`,
  `game hide`, `game show`), `/flow buffs`, `/flow export settings`, `/flow import settings`.
- **Chat, sharing and feedback:** `/flow feedback`, `/flow report`, `/flow copy`, `/flow chat`
  (`copy`, `stamps`, `live`), `/flow whispers`, `/si` (also `/ai`, `/claude`, `/flow ask`),
  `/flow places share`, `/flow facts`, `/flow share`.
- **For a report, and for developers:** `/flow problems`, `/flow dump`, `/flow test`, `/flow perf`,
  `/flow export`, `/flow api`, `/flow skills`, `/flow under`, `/flow questdata`, `/flow questlevels`,
  and a printout of one part each: `/flow bagroom`, `/flow comingback`, `/flow cultivation`,
  `/flow drops`, `/flow dungeonquests`, `/flow dungeonleft`, `/flow dungeontracker`, `/flow forms`, `/flow height`,
  `/flow hideeat`, `/flow menusections`, `/flow powerbar`, `/flow questicons`, `/flow setsicons`,
  `/flow stops`, `/flow transit`.

## For developers
Start with [CONTRIBUTING.md](CONTRIBUTING.md) (it lists what review keeps finding, so your pull
request needs fewer fixes; the maintainer's side of a merge is [docs/MERGING.md](docs/MERGING.md)).
Using Claude or another AI assistant? Point it
at this folder: [CLAUDE.md](CLAUDE.md) tells it how Flow is built and how to test in game. To
talk to Claude from inside the game and get updates by themselves:
[docs/ASK-CLAUDE.md](docs/ASK-CLAUDE.md).

- `Flow.toc` sets the load order. `Core.lua` holds the event bus and the registries
  (`ns:Register` / `ns:Get` / `ns:Each`).
- `Modules/` holds the features. `Classes/<Class>/` holds class data, trainer spells and the
  rotation.
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) lists every extension point and how to add a
  class; [docs/GEAR_PLAN.md](docs/GEAR_PLAN.md) covers gear scoring.
- **Tests:** `Modules/Tests.lua` registers self-tests (`ns:Register("test", name, fn)`). There's
  no Lua interpreter here, so they run in game: `/flow test`, and with the diagnostics at a
  `/reload`, 1.5 s of them at most, until the version is tested whole (`tools/read-diag.ps1` prints them;
  `/flow test` does the rest at once).
- **Lint:** `tools/lint.ps1` checks the Lua before you `/reload` (luacheck with
  `.luacheckrc`, plus texture paths): missing `local`s, typos, values never used.
- **Debugging:** `/console scriptErrors 1`, `/flow rot why` and `/flow api`.
- **Looking at the game:** `tools/look.ps1` saves a picture of the game's window (only that
  window, on your own machine) so an AI assistant can check how something looks while you play.
- **Checking the route:** `/flow export` (and every diagnostics snapshot) writes your quests,
  skills and the route as lines a script reads; `tools/route-check.ps1` plans the shortest
  walk through the same steps by itself and says where Flow's order differs, what the
  hearthstone would save and what has no step at all.
- **Dev install:** the game's `Interface\AddOns\Flow` is a junction to this repo, so `/reload`
  picks up changes; `Interface\AddOns\FlowPrices` is one to its `FlowPrices\` folder (the price
  history, loaded on demand). `tools\link-dev.ps1` makes both.
- **`/reload` is enough, always (people and AI assistants: don't ask for a game restart).**
  WoW: Forever loads everything again on `/reload`: changed files, new files and the changed
  `Flow.toc`. Older WoW clients needed a restart for a new file; this one doesn't. Checked on
  2026-11-10 by adding `Modules/Nav/RouterDock.lua` while the game ran: it loaded at the next
  `/reload`. A self-test ("core: a file added while the game runs loads on /reload") keeps
  watch; restart only if it fails.
- **Packaging:** `tools/package.ps1` builds a release zip; see [docs/PUBLISHING.md](docs/PUBLISHING.md).
- **Where the route is going:** [docs/FLOW-GRAPH.md](docs/FLOW-GRAPH.md) is the plan for
  sharing learned trips between players and for one optimised order through every quest. A
  plan: nothing is uploaded anywhere.
- **Price history:** `tools/save-prices.ps1` saves the day's public auction prices
  (TradeSkillMaster's public data) into a folder beside the repository, a day a folder.

## Problems and ideas

Found a problem, or have an idea? [Open an issue on GitHub](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose):
a short form for a bug (it asks for Flow's version, what happened and what you expected) and one for an idea. That's
where reports are read. In game, `/flow feedback` makes the text to paste and `/flow report` adds Flow's own checks;
your name and realm are taken out of both. Want to fix it yourself? [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence
Copyright (C) 2026 Sooth. Flow is free software: you can redistribute it and/or modify it
under the terms of the [GNU General Public License, version 3](LICENSE). It comes with no
warranty.
