<!--
Release notes: one short, player-facing summary for each release, grouped by theme, newest release first.
Each section is headed "## Since <the release before it>" (the version, no v). The maintainer pastes a
section into the GitHub release's description; tools\curseforge-upload.ps1 puts the same section at the top
of the CurseForge changelog by itself (after the line to file an issue), above every version's own entry.
Write it for players, and say plainly what hasn't been tried in the game. CHANGELOG.md has every version.
How to cut a release: docs/PUBLISHING.md.
-->

# Release notes

## Since 26.53.58

**Found a problem, or have an idea? [Open an issue on GitHub](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose).**
In game, `/flow feedback` makes the text to paste and `/flow report` adds Flow's version and its own checks (your name
and realm are taken out).

Three days of changes (26.53.59 to 26.53.169). **What has been tried:** all of it passes Flow's own tests, run whole in the game
(3,688, none failed). That isn't the same as somebody playing with it: most of it nobody has looked at yet, and those
headings say *(new, not checked in game)*. If something misbehaves, please open an issue.

### Flow's own nameplates, on unless you say no *(new, partly checked)*
- **Each enemy is a few thin lines**: its name, health, threat and, on your target, your combo points. A cast takes the name's line, with the
  seconds left. Players and friends keep the game's nameplates.
- **At the left who it is**: the level in the game's colours, a dragon for an elite, a star for a rare one, the raid mark. **At the right what
  your quests want of it**: kill, loot, talk or use, with your count, and Flow's (o) when it's for the step you're on.
- **Don't want them?** Untick "Use these nameplates" in `/flow frames`, or type `/flow plates off`: the game's own are back at once. They stay
  off by themselves if you use another nameplate add-on, such as Plater. If one of Flow's goes wrong, that enemy shows the game's.
- **`/flow frames` has every choice with a sample of it**: sizes, numbers, health as an amount or a percent, and your target's picture, still or moving (none to start with).
- **Threat in a group**: the blue line is how much the tank has, the longest is the safest to hit. Yours is in front of it; where the blue ends, the enemy turns on you.
- **Unit frames in the same look**, for you, your target, your pet and your party. Off until you tick them in the same window.
- *Seen in the game so far: the nameplates come and go without an error, and the still picture is round. The signs, the moving picture, dungeons and the unit frames are still to be looked at.*

### Your route *(new, not checked in game)*
- **One route over both continents.** A zeppelin, a boat or your hearthstone is travel that costs time, and nothing more. The Flow Router shows the whole way in order, each trip over in its place.
- **"Finish each zone before leaving it"** is one tick where there were three (Flow menu, Order; off until you tick it, kept if you had "Finish the selected zones first" or
  "Finish the area you're in first" on). The route then does one zone at a time, started quests before new ones, and says how many are left and what comes next.
- **Flow Plan is your route now** (`/flow plan`): the same steps, gathered by place, each stop with why it's there. Move, skip, tick or undo, and the arrow follows at once.
- **"Only this quest"**: right-click a quest or its step and it's your whole route, with what must be done first. If it can't go on, it says what it needs. "x back" brings your route back.
- **Mobs that somebody has to call up**: get the things, hand them in, kill it, in that order, as with Mokk and his Gorilla Fangs. *(Checked with Mokk: the hand-in was read rightly and the kill counted.)*
- **"Skip this step"** is one entry: until cleared, for 30 minutes or for 2 levels. It was "Hide this step" and "Later".
- **It keeps its word more often**: a flight or zeppelin you've set off for stays, and so does the step you're walking to. Switching a mode on and off gives back the step you had.
- **At a step the arrow says what to do**: "Talk to ..." or "Open the mailbox", where it said "You're here". It's a little smaller, and the animation at login is gone.
- **"On your way" is a drawer** in the Flow Router: click its bar to fold it. A click on a row still puts it first.

### Your quests *(new, not checked in game)*
- **The quest that follows a hand-in is accepted at once.** When Flow leaves a quest to you, the quest window says why ("3 levels above yours"), and a click changes it where one tick or zone is enough.
- **Drop quests for now** (`/flow fornow`): what you can't do yet can leave your quest log. Flow remembers it and puts it back on your route when it's time. Nothing is dropped without your click.
- **A quest that leads to a new zone no longer starts that zone.** Flow says what's there, and one click ticks it.
- **Flow Quest Log opens on what you're working on**, by zone or as one list. Click a quest for its objectives, each with its step on your route. A search box finds any quest by anything in it.
- **Point at a quest** in the game's own list, or before you accept: where it starts, where each objective is, and who takes it and how far away.
- **Crates and Craftsman's Writs**: filled crates count, and a crate no longer takes the cloth your professions need. Writs are left to you, unless one is easy and on your way.

### Professions *(new, not checked in game)*
- **Each craft has one aim**: "Use what I carry", "Keep pace with my level", "Push to the cap" or "Not now", with a tick to buy what's missing at the auction house. "Level it fast" is now "Push to the cap" with that tick. Have a look at yours once after the update.
- **What your plan counts on is never sold**, and a recipe you have is never bought again.
- **The bank first, then the cooking**: a step never tells you to make something whose materials are in your bank. One visit does for all your crafts.
- **A vendor or the auction house, with the way counted**: no trip across a continent to save 2 silver.
- **Fishing**: "Focus on Fishing" names the best water and why. Too low for where you are? Flow names the food or lure that gets you there.
- **Make works from Cat, Bear or Travel Form**: the same click leaves the form first.

### Auction house, bank and bags *(new, not checked in game)*
- **Neutral auction houses are told apart from your own side's**, the one by the Crossroads too: prices, the 15% cut and the dearer deposits. Tooltips and Flow Prices name the house.
- **Point at a Post button** for what it brings, what you get after the cut, and the deposit.
- **Your trading record is put right, once**, at your first login: sales and returned auctions that had been counted twice.
- **Flow Prices**: Ctrl + scroll zooms in on the latest prices.
- **Withdraw is your bank as a grid**: green comes out, grey stays, a click switches it.
- **What you sell by hand is just that once**, and Flow says so. A choice that lasts says so too, with Undo.
- **Tidier bags**: nothing is kept for quests your route won't send you to. With four slots free or fewer, a small amber x marks the stacks that cost least to throw away. Flow throws nothing away itself.
- **Buy 32 of something in one click** at a vendor, and an item's tooltip says how you got it.

### In a fight and in a dungeon *(new, not checked in game)*
- **Your healthstone or potion comes first when you're low on health**, before any other advice, and sooner when you're alone with three or more on you.
- **See what's cast next**: press just before a cast ends and the game keeps it. Its icon now stands by the cast bar on your button, and the bar turns blue when a press will be kept.
- **Button 1 stays while there's something to fight**, and a missing buff keeps its button.
- **Better advice for a cat in a group**, and "several on you" counts only the ones that are.
- **In a dungeon** a small panel says how many bosses are beaten, what's still yours to do and who's next.
- **Flow Look**: the eye on the Flow Tracker's title bar has its key find every mob your steps here want, the nearest first. One too far away is said on the screen, with a mark over its head if the game allows it.
- **Flow Meters can count dispels.**

### Smoother *(new, not checked in game)*
- **All of Flow's background work takes turns**, with one small share of each frame between it: fewer short stops after a hand-in, a corpse or a bag change, at a vendor, on the map and after a login.
- **Flow does far less while nothing is going on**, and less in a fight.

### Spells, commands and the rest *(new, not checked in game)*
- **Still casting an old rank?** Flow Improvements names the click, button or macro. A tab on your spellbook opens the game's Click Casting with Flow's macros beside it.
- **Tab finishes every word of a `/flow` command** and lists what can follow.
- **Flow Top Bar** can show your professions, and has what your bags would bring beside your gold.
- **Flow Copy** says when your text is copied.
- **More vendors, trainers, inns and banks are found**: Flow had stopped reading the quest data part of the way through.

### Action buttons blocked in a fight, with Questie
- "Interface action failed because of an AddOn" as you change form came from Questie's hint "The Journey has been rebuilt!", left open and out of sight. *(Checked.)* Out of a fight type `/questie journey`, close that window, then `/reload`.
  Flow no longer hides a button with such a hint on it, and tells you once if it happens.

- Every feature, with where to click and the version it came in: [docs/FEATURES.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/docs/FEATURES.md).
  Every version's own notes: [CHANGELOG.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/CHANGELOG.md).

## Since 26.52.110

**Found a problem, or have an idea? [Open an issue on GitHub](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose).**
In game, `/flow feedback` makes the text to paste and `/flow report` adds Flow's version and its own checks (your name
and realm are taken out).

Three busy days of changes (26.52.111 to 26.53.58). **What hasn't been tried:** all of it is self-tested, but most of it
hasn't been checked in the game yet, so every heading here says *(new, not checked in game)*. What has been is marked
*(checked)*. If something misbehaves, please open an issue.

### Smoother *(new, not checked in game)*
- **No more short freezes while you play**: the game could stand still for a tenth to half a second while Flow put your route
  in order. It's done a few thousandths of a second at a time now. The route you see stays until the new one is whole, what
  you click goes first, and Flow does less work in all.

### Your quests and your route *(new, not checked in game)*
- **Flow finishes what you have before it takes more.** With 10 free slots or fewer in your quest log, no new quests come
  until 13 are free *(checked)*. The next part of a chain, class quests and your own picks still do, and you can accept any quest
  yourself.
- **It hands in when you need the room**: with a nearly full log, a place that takes several finished quests comes earlier,
  if it's worth the walk *(checked: six handed in at one camp)*. The arrow no longer leads to a quest you have no slot for.
- **A step says what to do first**: "Use Fresh Carcass at the Flame of Uzel, then kill Frostmaw". The arrow goes to the
  flame first, and the tooltip says whether you have the item or where it is.
- **Short step tooltips**: point at a step and it says what to do, how many and how far, in eight lines at most. Hold Ctrl for
  why it's on your route, every mob and its chance, and the rest. The Flow Tracker's menu no longer has two rows twice.
- **Whole areas on the world map**: point at a step and its regions light up, with a dot at each spot.
- **"On your way"**, in the Flow Tracker and the Flow Router: what you do in passing, apart from the steps you walk to.
  Things nearly every mob drops now and then, like the Green Hills pages, are one line there.
- **One visit for two quests**: when a hand-in opens a quest right where you still have something to do, you hand in first,
  then do both.
- **Places full of elites wait while you're alone**, and Flow warns you on the way if you go anyway.
- **Training is there and back**: when your class trainer is across the sea and worth it, the route has the way there, the
  trainer, what else you have in that town, and the way home.
- **Walk or fly is judged better**: by the ground you've really walked and how fast you usually travel. The arrow swings
  less on the last stretch.
- **A stronger spell counts as the one it replaced**: with Dire Bear Form, Flow no longer sends you to get Bear Form, and
  what you chose for Bear Form on your buttons works there.
- **Hold Ctrl as you click an NPC and the whole visit is yours**: Flow accepts, hands in and picks nothing there until you
  close it and click again.
- **Quest items in your bank or your mail count as yours**, and a quest to learn something waits until you can pay for it.

### Dungeons and groups *(new, not checked in game)*
- **See where each boss stands**: point at a boss in Flow Dungeon Map and a circle shows it on the picture. Every boss is a
  numbered skull, dimmed once beaten; a rough spot says "about here". 193 bosses in 19 dungeons; Scholomance and the new
  dungeons have none yet. The spots come from EzWoW Dungeon Route Guide: thank you to its authors, and to the CMaNGOS
  project it builds on.
- **One dungeon at a time**: with several ticked, Flow fetches the quests of the one nearest to ready *(checked)*. Put
  another first and it's that one.
- **Tick your dungeons in Flow Dungeon Map's list**, show only yours or those at your level, and click a quest for its
  quest line and what to do now.
- **Nothing left behind**: when the last boss is dead or you begin your hearthstone, Flow Dungeon Reminder names what your
  quests still want in there.
- **"What's next?" inside a dungeon**: a small panel in the arrow's place names your next step outside and the quickest way
  to it.
- **Escorts wait for you**: Flow leaves starting one to you. When someone in your group starts one, it says yes to "Join?" for
  you; when you do, you hear who isn't on it.
- **Tanks keep tanking**: with a healer near, Flow no longer tells you to cast a heal that ends your form or takes time.
- **Threat bars stay on**: they could go out for the rest of a dungeon.
- **Lighter in dungeons and raids**: your route and plans wait until you're out.

### Your buttons *(new, not checked in game)*
- **Your buttons come first, also in a fight**: after a login or a `/reload` your Flow buttons, their keys and the spells of each form are there in the first frame, as they were, in the middle of a fight too when the game allows it. If it
  doesn't, one line says so and they're ready the moment the fight ends. Everything else starts after them, one thing at a time, when the game runs smoothly, and a `/reload` in a fight or a dungeon group takes less time.
- **One key for every missing buff**: out of a fight, press your buffs button again and again for your own buffs, then your
  group's, then the food or elixir you used last. Your own missing buff stays on the key until you cast it.
- **Emergency heals on your heal button**: Frenzied Regeneration in Bear Form, and your healthstone, potion or bandage in a
  fight. Potions and bandages work in Bear and Cat Form and don't end the form *(checked in combat logs)*.
- **Each heal, cure and buff has one press**, the same in every form, in a fight and out. Yours may move once with this
  version, then they stay; a press you chose yourself doesn't move.
- **Quick fingers get the right spell**: the Shift, Ctrl and Alt you hold as you press decide it, however fast you let go.
- **Several enemies on you**: Flow stays with the spell you keep casting, such as Swipe.

### Gear and bags *(new, not checked in game)*
- **One click puts on all your best gear for a spec**: both rings and trinkets too. What stays in your bags is named, with
  why.
- **Click a set in a fight** and it goes on as soon as the fight ends; click again to cancel.
- **Tooltips say what gear changes for you**: a green plus, a red minus or a yellow 0 for each spec.
- **An upgrade for any set you keep gets the green arrow**, on quest rewards, rolls and boss drops, not only for the spec you
  level as.
- **Build sets keeps your specs apart**, and a set saved over can go back to how it was. A set saved wrong before this version
  can't, so look yours over once.
- **Bigger bags go to your bank**: one click there swaps one in, and the smaller one is sold instead.
- **Tidier bags**: one good food instead of four; gear and bombs for a profession you don't have go; and materials wait for
  the recipe that levels you, which is named with who sells it.
- **Short tooltips on mobs**: three lines at most for what one drops for you. Hold Ctrl for the rest.

### Professions *(new, not checked in game)*
- **Train before you leave town**: training you can do now comes before the zeppelin, the boat, the flight or a long ride.
- **Right-click any profession step**: point the arrow there or at the trainer, hide it, or "Do only Herbalism for now".
- **Your professions are one row of tabs** at the top of the Flow Router. Rest on one to look, click to keep it open.

### Auction house and gold *(new, not checked in game)*
- **A plan for gold, wherever you are**: `/flow gold`, or Gold in the Flow menu. What you're saving for, what to list, what's
  still up, and the best farm you can do alone with how long the rest takes there. Click it and the arrow goes there.
- **What makes you the most gold an hour**, on the same page: your zones and dungeons, the mobs you loot and skin, the herbs
  and ore you can gather, and mobs worth a try because what they drop sells.
- **Post anything you pick**: right-click an item in your bags, or drag it onto Flow Auctions, and post it at Flow's price.
- **Pause or stop the price read** with two small buttons on its bar. Leave and come back and it goes on, the bar no longer
  hangs, and posting stutters less.
- **Nothing marked for the auction house gets stuck in your bags**: it's posted, or it's a vendor's.

### Your screen *(new, not checked in game)*
- **Flow's pieces line up with each other** in Flow Edit Mode: a line shows when two are level, and the one you drag settles
  there. Right-click a buff or a cooldown to choose where the icons stand.
- **`/flow test` shows how far it is**: a small window with a bar, the time left and what failed, and a Stop button.

- Every feature, with where to click and the version it came in: [docs/FEATURES.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/docs/FEATURES.md).
  Every version's own notes: [CHANGELOG.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/CHANGELOG.md).

## Since 26.51.24

**Found a problem, or have an idea? [Open an issue on GitHub](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose).**
In game, `/flow feedback` makes the text to paste and `/flow report` adds Flow's version and its own checks (your name
and realm are taken out).

A week of changes (26.52.1 to 26.52.110). **What hasn't been tried:** everything here is self-tested, but the newest
things, marked *(new, not checked in game)*, have not been played with yet, and some of the rest only a little. If one
misbehaves, please open an issue.

### Finding what you're after
- **See where to go for a step**: point at any step and its ground lights up on the world map with every spot known for
  it; the step you're on shows its own all the time. It works with the clean trail too, where it had been missing.
  *(new, not checked in game)*
- **Point at an area on the minimap** and Flow says what to look for there. Each step's area has a colour of its own.
- **Flow Look finds the mob for you**: click the eye beside your step's mobs on the Flow Tracker, as many as you like,
  and one key targets and tags the nearest free one. The key can be a mouse button, and one your action bar uses: it's
  the bar's again when there's nothing to look for. The eye beside a quest giver targets them and puts a star over
  their head. Your "Out in the world" button does all of it too, with no extra key. *(the shared key, the closest one,
  quest givers and the world button: new, not checked in game)*
- **How long a drop takes you**: hold Ctrl over a mob for each mob that drops what you need, its chance and your time
  for it, the quickest first. The same tooltip says what skinning it does for you.

### What to do next
- **Flow Plan** (`/flow plan`): say what you want (dungeons, zones, clean up your log, level fast) and see it as a few
  stops in an order you can change; press Start and your route follows it.
- **Focus**: one tick, and Flow picks what's worth doing. Off at first.
- **Every step says why it's on your route**, and a quest that isn't says why not.
- **Put any step first with its ^**: the rest stays after it, and the route goes back to its order once it's done.
- **Quests spread over a whole zone are done on the way**, and what's left comes last.
- **Steps beside you come before a long trip**: finished quests are handed in before you leave a camp, and boats and
  zeppelins wait for what's near you.
- **Your hearthstone**: Flow works out which inn saves you the most.
- **Training is one trip**, made when it's worth it.

### Quests and dungeons
- **Flow Quest Log** opens on the zone you're in, groups quests by where you do them next, and shows a quest's text
  beside the list.
- **Flow Dungeon Map and Flow Dungeon Quests are one window**: every dungeon at the left, its picture, its bosses, drops
  and quests, wing by wing. Point at a boss or a drop to see where it is.
- **A dungeon's quests go by the dungeon's level**, and only for dungeons you've picked.

### Professions
- **Your gathering professions at the top of the Flow Router**: Herbalism, Mining, Skinning and Fishing, each with a
  drawer of what this zone has for it; point at a herb or a beast to see where it is. The skinning list fills in as you
  skin. *(new, not checked in game)*
- **Professions mode**: the whole route raises the ones you tick.
- **A city's fishing** shows on the world map.

### Your buttons and your screen
- **Flow Buttons is the one place to set up your buttons**, with a tab for each, and one Heal job instead of two.
- **Flow Buffs**: the game's tooltip on each, weapon stones and poisons *(off at first)*, and a tick that collapses the
  buffs that are always on into plain icons *(off at first; new, not checked in game)*.
- **Threat bars** under each enemy's health bar, in dungeons too. `/flow threat config` shows them.
- **Flow Settings opens in a fight** too, in a window of its own.
- **Gear sets on your bags** show what they'd put on; put them in your own order and edit them from their icon.

### Bags and gold
- **Cleaner bags**: Flow keeps the best potion of each kind and lets go of quest items nothing needs.
- **Sell an upgrade instead of wearing it**; Flow asks before you wear something worth real gold.
- **Flow Auctions learns what to ask** from your own sales, lists for the hours that pay, and stops posting what
  doesn't sell.
- **Riding costs 100g at level 40** with your first mount in it, and Flow saves for it.

### Smoother
- **Fewer hitches** at the bank, the auction house, after login and on the route, and a shorter `/reload`.

- Every feature, with where to click and the version it came in: [docs/FEATURES.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/docs/FEATURES.md).
  Every version's own notes: [CHANGELOG.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/CHANGELOG.md).

## Since 0.35.745

**Found a problem, or have an idea? [Open an issue on GitHub](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose).**
There's a short form for a bug and one for an idea, and that's where reports are read. In game, `/flow feedback`
makes the text to paste and `/flow report` adds Flow's version and its own checks (your name and realm are taken out).

The first release since 0.35.745 (5 December 2026): about 300 versions in two weeks. Flow's version numbers are
now the year, the week and a count within the week (**26.51.1** was the first change of 2026's 51st week), and they
come straight after 0.35.1053.

**Not checked in game yet.** Everything from 0.35.946 (13 December) on was written and self-tested but has not been
tried in the game: Flow Top Bar, Flow Unit Frames, Flow Buffs, the one Flow Edit Mode, the fight order across your
buttons, one choice per profession and Level it fast, Get my XP bonuses, the bind-on-equip greens at the auction
house, Flow Price Ladder, the settings sub-pages and everything else below marked *(new, not checked in game)*.
Most of the bigger new things are off until you tick them. If one misbehaves, please open an issue.

### Your buttons
- **Set up your buttons on the buttons themselves**: up to four, each with jobs (Fight, Heal, Cures, Buffs, Rest);
  right-click one for its jobs, to swap two, or to go back to the default.
- **Choose what any press casts**, for each form and situation (in a fight or out, Cat Form, hidden), button 1's key
  too. Flow Buttons shows every press for any situation; copy one to another, reset one or all. *(new, not checked
  in game)*
- **Your fight spells in order across your buttons**, easiest presses first, each kind in its place (opener and
  builder on button 1, debuffs on its Shift and Ctrl, finishers on button 2, escapes on Alt), and they stay put.
  The one to press now is ringed. Buttons 2 to 4 follow your form in a fight, and a swing timer runs along every
  press. *(new, not checked in game)*
- **Between fights**: food, drink and bandages come back on the Rest button; every buff of yours that's off comes
  up in turn, and one your group lacks; a button nobody presses goes quiet after half a minute.
- **Flow Look**: one key that targets and tags the mob your step names, from its nameplate; it never takes a dead
  mob or one someone else tagged. It can be a job of button 3 or 4.
- **Every class**: Hunter, Mage, Priest, Rogue, Shaman, Warlock and Warrior get a levelling spec, trainer spells, a
  talent build and a first rotation. First guesses, each marked untested; the rotation is off until you tick it.
- **A spell you give a press stays there in every situation of that form** (in a fight, out of one, hidden), and
  Flow keeps its own spells on the same keys from the opener into the fight. *(new, not checked in game)*
- **Click-cast macros kept up to date**: Flow makes an "F <spell>" macro for each heal, cure and buff you know and
  keeps it current; bind each one once in the game's Click Casting and it always casts your best rank. The
  click-casting card lists left, middle, right, then the side buttons. *(new, not checked in game)*
- **Flow Look sets up its own macro and key** (`/flow look`) and targets a mob by its whole name.
  *(new, not checked in game)*

### The route keeps its word
- **Once the route sends you somewhere and you go, it stays with that step**: over a flight, a zeppelin or a boat
  (planned from where you land), a `/reload` and a logout. A quicker way is offered once, and taken by itself after
  a 5-second countdown you can cancel.
- **Flights and crossings**: a flight is a step of its own ("Fly from Freewind Post to Thunder Bluff"); Flow learns
  the game's flight routes and never sends you by one you can't take; the Grom'gol zeppelin is a way to travel.
- **Steps say who and where**: a step names the person first (`Sovik: accept "Chief Engineer Scooty"`); a collect
  step names who drops it, and the arrow, minimap and world map show every place its mob can be, and the path it
  walks. *(the mob's places: new, not checked in game)*
- **Escorts and givers who walk** wait until you're strong enough. **Rival
  quests** are told apart. **Later** hides a step for 30 minutes. **Pick up quests I'll grow into** (off at first).
- **Get my XP bonuses**: one tick in the route menu puts the Cozy Sleeping Bag's quest chain, Well Fed food to cook
  or buy, and a quiet reminder on your route. *(new, not checked in game)*
- **A bank that's sometimes an auctioneer** (the Crossroads) sends bank steps on to a real bank; right-click a bank,
  trainer or repair step for "Not here: use another". *(new, not checked in game)*
- **Your custom route**: every "Add to my custom route" adds beside what's there; hold Ctrl and it reads "Set as my
  custom route (clears it first)". The ^ in Flow Router puts one step first and keeps your route. **Later: hide for 2
  levels** sits under the 30-minute one. *(new, not checked in game)*
- **Picked zones you've finished drop out of focus**: the Flow Tracker names only the zones you're still working
  ("Finishing Desolace, Thousand Needles and The Barrens first"); a done zone comes back when there's something at
  your level there. *(new, not checked in game)*

### Quests
- **Flow Quest Log**: what to do with every quest in your log, a Zones tab ("am I done here?"), and Tidy up: one
  list of what to hand in, what you could drop and every quest thing you hold. **Flow Quest Line**: a quest's whole
  chain.
- **A quest's XP is read from Questie**, so Most XP orders your route by what quests really pay.
- **A mob's tooltip** says what it drops for your quests and how often (hold Ctrl for every creature that drops it),
  and what a kill does to your reputation.
- Quest items wait in your bank until they're needed, and items from quests you dropped are no longer kept.

### Dungeons
- **Flow Dungeon Quests**: how far you are with every dungeon at your level, the bosses beaten this visit and your
  run times; it puts a run on your route with its quests picked up first.
- **Flow Dungeon Map**: the game's own maps, every floor, each boss with its drops as a table and a note on the
  fight, drops judged for every spec you play; one press opens it on the quest you need next, and a tab on the group
  finder opens it too.
- **Levels are the game's own** for dungeons and zones. Inside a dungeon the Flow Tracker shows that dungeon.

### Bags, gear and the vendor
- **One corner says why Flow keeps a thing**, and holding Ctrl over a bag item says why Flow Seller would sell or
  keep it. Gear set marks and every spec's upgrade mark have pictures. *(new, not checked in game)*
- **Crafting materials are never sent to the vendor by Flow itself**, and Flow Seller shows its numbers: vendor or
  auction house.
- **Bind-on-equip greens go to the auction house when it pays**, marked "BoE" in your bags. *(new, not checked in game)*
- **Waylaid Crates weighed in numbers**: kept for a quest that wants them or for Merchant's Favor you'd spend, else
  sold empty; things worth selling that you keep show in Flow Improvements. *(new, not checked in game)*

### Professions
- **One choice per profession** in Flow Professions: Level it as I go, Level it fast (Flow plans what to learn, buy
  and make, and what it costs) or Not now (its materials are sold). *(new, not checked in game)*
- **A recipe book of 1,688 recipes** comes with Flow, and Flow learns from every profession window you open.
- **What you already hold is made first**: the plan cooks and crafts from your bags and bank before it sends you
  for more; Flow Batch says what you're missing for recipes you know; button 1 opens your Cooking window when the
  route asks.

### Auctions and gold
- **Flow Auctions is one window**, with a Market view (what sells, and how fast), each post and what became of it,
  and what an hour of farming brings in.
- **Flow posts only at a price it read on this visit**, one search at a time, the items it would post looked up
  first. Your bag marks and the Sell list use one rule for what's worth posting, and the Sell list scrolls.
  *(new, not checked in game)*
- **Flow Price Ladder**: post a herb in stacks at stepped prices and Flow learns the price it sells at. Flow sees
  your own auctions. *(new, not checked in game)*

### Your screen
- **One Flow Edit Mode**: right-click a Flow button, Flow Edit Mode, and drag anything Flow shows (buttons,
  cooldowns, buffs, unit frames, Flow Tracker, arrow, Flow Meters); Ctrl + wheel sizes it; click one for its
  options. *(new, not checked in game)*
- **New to switch on**, each off until you tick it: **Flow Top Bar** (XP and reputation strips, one bag button, the
  minimap with mail, calendar and add-on buttons, a clock in server or local time; each item has its own right-click
  menu, the XP and reputation strips are marked every 5% and 10%, and the game's own XP, reputation and bag bars can
  be hidden), **Flow Unit Frames**, **Flow
  Buffs**, markers round the minimap, your settings as a line of text to share. *(new, not checked in game)*
- **Flow Settings**: search, file the page by subject, each window's settings on that window, a window's cog opens its
  own settings, and a sub-page for
  each subject under Flow in the game's Options > AddOns. *(sub-pages: new, not checked in game)*
- **Flow windows stack whole** and come to the front when clicked; every Flow window and bar is in the Flow menu's
  Windows. Move the Need / Greed roll window (`/flow roll window`). Every Flow tab on the game's windows has its view's
  icon. Flow Meters shows a whole dungeon run.
- **Fewer hitches**: Flow does much less while you play and waits out your fights; reloads are quicker.

### Telling us
- **`/flow feedback`** turns a few lines into a text to paste into an issue; `/flow report`, Flow Feedback,
  `/flow help` and Flow Settings now all point at [the issue forms](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose).
  *(new, not checked in game)*
- Every feature, with where to click and the version it came in: [docs/FEATURES.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/docs/FEATURES.md).
  Every version's own notes: [CHANGELOG.md](https://github.com/Perpetuator-LLC/flow-wow/blob/main/CHANGELOG.md).
