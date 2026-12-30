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

### Quests accepted for you *(new, not checked in game)*
- **The quest that follows a hand-in is accepted at once.** Flow used to wait until your route had heard of it, and could give up
  before that without a word. Now it looks at the quest on your screen itself, by the same rules.
- **When Flow leaves a quest to you, the quest window says why**: "Left to you: 3 levels above yours (Flow takes up to 2 above)."
  Point at the line for what changes it; where one tick or zone is enough, click it and the quest is taken.

### Tidier bags *(new, not checked in game)*
- **Your bags no longer hold stacks of cloth and the like for quests your route won't send you to**, because they're too high for your Quest levels
  setting, low-level, or taken off your route. What your professions use stays, and so does what can't be had again.

### Fewer short stops *(new, not checked in game)*
- **All of Flow's background work takes turns now**, with one small share of each frame between it. After a hand-in, a corpse or a
  bag change a dozen small jobs used to land in the same moment and stop the game for a tenth of a second. What you click goes first.
- **Opening a vendor or the world map no longer stops the game**: Flow Seller and your route on the map fill in a moment later.
  Flow sells just what it did before, and never something it hasn't decided about.
- The stop about 13 seconds after a login is gone: Flow's own checks are read in small pieces.
- **Looking for upgrades in your bags, and for zones and quests for your level, goes in small pieces too.** These were the longest
  stops left. A new upgrade is still named once, a moment after it lands in your bags.

### Old ranks, and blocked action buttons *(new, not checked in game)*
- **When an old rank of a spell goes off, Flow names the click that did it**: "Alt + Left button in Click Casting holds that rank",
  and which of Flow's macros to bind there instead. It blamed its own button before, if you had pressed one just then.
- **"Interface action failed because of an AddOn" as you change form in a fight** isn't fixed yet: the game blames Questie and
  doesn't say what happened. Flow now writes down what it takes to find out the next time.

### Your gold and your bags *(new, not checked in game)*
- **What your bags would bring, beside your gold** on Flow Top Bar: a small "+2.4g", about what the things Flow would sell now
  bring after the auction house's cut. What Flow keeps for you never counts. Point at it for the auction house's and the
  vendor's part, this session, and what riding still needs; hold Ctrl for the dearest things; click it to sell. Right-click it
  to turn the number off.
- **One answer for what goes to the auction house**: things could sit in your bags marked for it that Flow Auctions wouldn't list
  and Flow Seller wouldn't sell, such as pages left over from a quest. They go to a vendor now, and the tooltip says why.

### What you cast next *(new, not checked in game)*
- **Press just before a cast ends and the game keeps it: now you see it.** The spell's small icon stands at the end of the thin cast
  bar on your Flow button until it goes off, and says who a heal is for ("Regrowth: Ann").
- **The cast bar turns blue when a press will be kept**, also at the end of the global cooldown after an instant spell. Too early, and
  the icon shows in grey for a moment: press again. The game keeps one spell, the latest; no add-on can line up more or cast for you.
- **"Queue a spell this early"** is among the suggested WoW settings if your game has it: a longer time is easier to hit, but you
  decide earlier. Flow never changes it by itself. To turn the icon and the blue off, untick "Show what's queued to cast next".

### Fishing, and the map *(new, not checked in game)*
- **Too low to fish where you are? Flow says how to do it now**: "7 points short: eat a Bristle Whisker Catfish (+8 for 15 min)
  and fish here". First what's in your bags, a food or a lure, then a lure sold near you, else how many points are missing. The
  fishing button offers the food before your first cast, and the Fishing step stays in this zone. Whether the game counts such
  a bonus for a zone's water isn't known yet: Flow says so, and learns it from your catches.
- **Point at something Flow knows no place for and the map is empty**, with one line that says why, in place of your usual route.
  It's all back when you leave.

### Flow Look *(new, not checked in game)*
- **Everything around you with one click**: the eye on the Flow Tracker's title bar has Flow Look's key find every mob to kill
  or loot for the steps it shows where you are, the nearest first. Click it again and they're all off.
- **Every mob that counts for a step**, not only the first four: click its eye and all eleven kinds of Bloodscalp that drop the
  necklaces are watched. The key looks for the nearest and quickest by name and for the others by the word they share. A mob that
  shares the word but doesn't count is never tagged that way. The step's words name the quickest for you first.
- **"Panther: too far"**: when the key finds a mob your spell can't reach, it says so large on the screen, with a sound, once a mob.
- **A mark over its head**, the orange circle, so you see where it stands. Pick another mark or none by right-clicking Flow
  Look's button. In a group Flow leaves the marks alone unless you tick it. Whether the game lets Flow's macro mark a mob isn't
  known yet.

### Shorter tooltips *(new, not checked in game)*
- **No more "Crystal in the Mountains" on every mob**: Questie names a quest on each mob that can drop the item it starts from, even
  when hardly any ever does. With "Questie: ! at every mob that drops a quest item" off, those lines are gone. Drops worth killing
  for, your own quests, quest givers and the item itself keep theirs. Turn the setting on and they're all back.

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
- **Threat bars** under each enemy's health bar, in dungeons too. `/flow threat sample` shows them.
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
