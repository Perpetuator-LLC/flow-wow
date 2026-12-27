# Changelog

## 26.52.95

Not checked in game yet:

- **Quests spread all over a zone are done on the way.** "They should not be where the arrows point ... pick the point items that we can focus on
  traveling to and make a loop through those back to where we do the turn-in. And then as we do those, we'll pick up these other ones." The arrow
  goes to the steps that have one place (a named mob, a camp, someone to talk to), and a quest whose mobs or items are everywhere comes along.
  Flow tells them apart by how the spots lie: forty ogres in one camp are one place, six spots in the corners of a zone aren't.
- **You still see it.** Under your next step the Flow Tracker says "On the way: Surgical Spidersilk 5/12 (Plains Creeper all around here)". The arrow's panel
  and the Flow Router say it too, and the mobs keep their marks. Its card says why the arrow isn't going there yet, when it will, and about how many you'll still need.
- **What's left comes last.** Once the steps around it are done, and before its hand-in, the arrow leads to the rest of it: where the mobs stand thickest
  for the least walking on your way. With nothing else to do in its area it leads there at once. Pick it yourself and the arrow goes there, always.
- **Standing among its mobs no longer holds the route.** A spider was always near, so Flow thought you had arrived and stayed on it.
- **Three things to do in one place are planned as one stop.** With a farm's three named mobs 80 yards off, the shortest trip could still come out starting
  1,270 yards away. The way back from a far step now counts as much as the way out, too.
- "Lead me to spread-out quests too" (Flow Settings, Finding your way) brings back an arrow that treats them like any other step. Off by default.

## 26.52.94

Not checked in game yet:

- **The eye on the Flow Tracker is on every step for a mob, common ones too.** "I have to kill plains creepers or the giant creepers, and it would
  be great if it showed the icon with the little eyeball so I could click that and target those mobs." Click it and Flow Look's key targets any of
  the step's mobs until the step is done.
- **Common mobs make no sound:** there's always another one. A named mob, a rare, a boss or a name you typed still has the sound and the chat line.

## 26.52.93

Not checked in game yet:

- **An eye beside a named mob on the Flow Tracker: click it and Flow Look watches for that mob.** "It would be really nice if the flow tracker,
  when it had like kill Marcel, kill Fardel, kill Kenata ... had like a little look icon and I could click that." You're told with a sound when
  it shows, and Flow Look's key targets it. The eye is bright while Flow Look looks for that mob, however you set it, and faded when it doesn't.
  A quest item's icon keeps its place at the row's end, with the eye to its left.
- **Click again to stop, click another eye to go to that one instead, Ctrl or Shift + click to watch for more than one.** Names you typed yourself
  are put aside and come back when you stop. Right-click an eye for Flow Look's menu.
- **Which steps have one:** a named mob, a rare, a boss, or a quest giver who walks about. A common mob has none, but its row's right-click menu,
  in the Flow Router too, has "Watch for ... (Flow Look)".
- **It stops by itself** when the step is done or its quest leaves your log; others you added go on. Waiting for the mob to come back isn't done,
  and a `/reload` keeps it.
- **In a fight** the watching changes at once; the macro and the key follow when the fight ends, and the tooltip says so.
- **Flow Look tells you of a mob that comes back right beside you,** even when the last one died seconds ago, or its name comes a moment after its
  nameplate. When someone else has tagged it, it says that, with another sound, and again if it's free after all.
- **A key that does something else says so:** Flow Look's tooltip, its window and Flow Top Bar name what the game has on that key ("F12 does Toggle
  Backpack, not Flow Look").
- Flow Settings, Finding your way: "An eye beside named mobs on the Flow Tracker" turns the eyes off.

## 26.52.92

Not checked in game yet:

- **How long a drop takes you from each mob, not only its chance.** Hold Ctrl over a mob your quest needs something from and each mob that drops it
  says so: "Highland Strider (30-31): 31%, your 8 of 20, 14 s a kill, about 45 s each". The quickest stands first. "Fastest for you" stands beside
  "best chance" and "lowest level", and only once the numbers tell the mobs apart; until then it says there are too few kills to tell.
- **A kill's time is the whole of it:** the fight, with whatever the mob does to draw it out, then looting, skinning, healing up, eating and drinking
  until you're off again. The walk to the next one is kept apart, but a mob isn't called fastest when the walks say otherwise. Only what you
  do alone, out in the world and against one kind of mob counts, a pull of several shares its time, and old kills count for less as you level.
  It starts from the fights Flow already had, as fighting time only, and says so.
- **The chance leans on your own looting as it grows,** corpse by corpse, from the quest data's. From now on a quest's item is counted only on corpses
  you loot while you still need it: ones from before you had the quest made your own count look worse than it was.
- **Your step says which mob to go for** when the difference is real: "7 to go: about 6 min from Highland Striders, about 12 min from Highland
  Thrashers". The route itself doesn't change. What a profession's plan has you loot gets the same list and line.
- `/flow speed` and the diagnostics have it all: per mob the fight, the time afterwards, the walk and what you looted, and the time a drop for
  what you need now. More of your kills count there too: Flow used to miss about two in three.
- Fixed: the self-test of the threat badge failed now that the bar is the default.

## 26.52.91

Not checked in game yet:

- **Flow Quest Log opens on the zone you're in.** "This zone" is ticked at the top each time you open it, and it follows you into the next zone.
  It lists the quests with a step here, those handed in here, and those for a dungeon whose entrance is here. One click unticks it and shows
  every zone; another brings it back. It's the Zone header's own choice, so picking zones there unticks it.
- **Nothing goes missing.** A line under the count says "12 here, 18 elsewhere: show all", and a click on it does. Where you have no quests at
  all, in a city say, every quest is listed and the tick says why.
- **"Worth dropping (3)"**, beside it: only the quests Flow would drop, from every zone, each with its reason and its Drop button, which still asks
  first. Untick it and the list is as it was. With none to drop it's grey and says so. It takes the place of the Tidy up button; `/flow tidy` still
  has the whole list, with what's ready to hand in and what Flow can't place.
- **The Zones tab** has both ticks too. Unticking "This zone" there shows all your questing zones, not every quest in the game, which would be a list
  of thousands.
- **Links still show their quest:** opened from a step, a chat line or Flow Improvements on quests that are somewhere else, the log shows them.
- The Zone header counts a quest in every zone it has a step in, not only the next one.

## 26.52.90

Not checked in game yet:

- **Hold Ctrl over a mob to see what skinning it does for you.** "Skinning: needs 185, you have 201: probably a point nearly every time
  (orange); less often from about 210, none from about 285". When your skill is too low it says what it needs and what you have; at your cap
  it says to train first. Gear with +skill counts toward being able to skin it, not toward the point.
- **It learns from your own skinning.** How often a mob gives a point is an assumption at first, so it says "probably" and "about". After ten
  skinnings around your skill it says what really happened: "you got a point 5 of 10 times around this skill". All your characters share it.
- **It goes by the game on what can be skinned.** Until the game has marked such a corpse, a beast reads "if it can be skinned". One you've
  emptied three times with nothing to skin gets no line. Corpses you pick herbs from or mine work the same, once the game has shown one.
- **And what it has dropped for you.** "Dropped for you (87 looted): Raptor Flesh 22% (you need it), Wool Cloth 41%, grey junk 60%": what your
  route collects first, then what brings the most, with skinning's own loot on a line of its own. Counting starts now. Under ten looted it
  says it's too few to say. Only corpses you loot alone count; in a group somebody else may have had a share.
- Nothing new shows without Ctrl, and none of it on players, pets, critters or anyone friendly.
- **Everything Flow says on a mob's tooltip now comes in one fixed order:** quests first, then reputation, then these.
- "Your looting: none dropped it yet" was also said of quest items Flow never counted, such as meat that isn't a quest's own item. It goes by
  the new count for those now.

## 26.52.89

Not checked in game yet:

- **Gear that raises a profession isn't mistaken for a skill book.** Flow Improvements said to hold Apothecary Gloves (+2 Herbalism while
  worn) "until Herbalism is 223", and at 225 it would have said to sell them. Nothing you wear gets that advice now: gloves, fishing poles,
  tools, whatever the profession. Lures, drinks and enchanting recipes don't either. Real books, the ones you use up, work as before.
- **The item tooltip no longer says "Sell" for such gear** when you have the profession: "Keep: +2 Herbalism while you wear it", as your bags
  already said.

## 26.52.88

Not checked in game yet:

- **A threat bar under each enemy's health bar, and full always means it's about to switch.** It takes the place of the small number at the
  side, which said 100% for as long as a mob was on you and never how close the next player was.
  - **Tanking, it's on you:** how close the next player is to taking it, with their name. Green, yellow from 75%, red from 90%. Hit the reddest one.
  - **Tanking, it's on someone else:** blue in a red border, filling as you get it back. A mob you haven't touched yet counts, at 0%.
  - **Not tanking:** how close you are to pulling it. Green, yellow, red. When it's on you: flashing red, filling as the tank takes it back.
- **In dungeons too, where the game hides threat numbers.** Flow may draw a hidden number there but not read it, so the bars look the same,
  with no name and no figure for the others. If the game won't let Flow show whose the mob is, a tank gets two thin bars: yours above, the
  others' below. One dungeon and a `/reload` will tell which; the diagnostics write it down.
- **See each bar before you need it:** `/flow threat sample`, or Flow Edit Mode. A tick shows them the way they come in a dungeon.
- **Every tank class counts as tanking:** a warrior in Defensive Stance and a paladin with Righteous Fury up, also with no role chosen. Before,
  only the Tank role and Bear Form did.
- **Pets are watched too:** a hunter's or warlock's pet in your party that's about to take a mob fills the bar like a player.
- In a raid the bar shows your own threat only (asking about up to 39 others for every mob is too much), and "yours" while you hold a mob.
- The bar is as wide as the health bar. It makes room for the cast bar and the spell's name, and your combo points sit under it.
- Liked the number at the side better? "A small threat badge instead of the bar" in Flow Settings, On your screen, or `/flow threat badge`.

## 26.52.87

Not checked in game yet:

- **A quest isn't kept back for a lead-in on the other side of the world.** Zengu in Hammerfall offered Sigil of Strom, and Flow left it: "it
  comes after Trollbane, which you can do first". Trollbane is given at Grom'gol, across the sea, and all it does is send you to Zengu. Flow
  now tells a quest the next one needs from one that only leads to it. A lead-in goes first when that costs you little: it's given and handed
  in beside the next quest, it's little out of your way, the route passes its giver first, or it's in your log and handed in there. Otherwise
  both are steps of their own, and you finish the zone you're in.
- **When its giver offers a quest, that settles it.** Whatever Flow's quest data puts before it isn't needed: it's a step at once, and auto
  accept takes it by your own settings. Flow remembers it for all your characters, and shares it (two quest numbers) if you share your Flow places.
- **The step says what you'd miss.** "Trollbane, from Nimboya in Stranglethorn Vale, leads here: 925 XP if you do it first." The XP is only
  named when it's known. Once you take the later quest, its lead-in leaves your route at once.
- **One answer everywhere.** The route, "where next", Flow Quest Log's Zones view and the zones' counts all say the same of such a quest.
- **A quest you just took can't be missed.** Quests under a heading you folded in the game's quest log count too, on your route and in the
  diagnostics. The quest journal (`/flow journal`) also writes down a quest that left your log without being handed in.

## 26.52.86

Not checked in game yet:

- **Right on a flight master's spot** Flow's note of whether to walk or fly could fail with an error, once for each place: the walk there is as good as
  nothing, and "how much of the walk the flight takes" came out as a number the game won't write. `/flow transit` works there now.

## 26.52.85

Not checked in game yet:

- **Focus: Flow picks what's worth doing.** Right-click the Flow Router, the Flow Tracker or the arrow: it's the first row under Order. One
  tick, and Flow picks the zone that's worth the most XP a minute at your level, the way there included, stays until it's done, then
  says why it moves on and where to. A new level or a slightly better zone doesn't move you. Off unless you tick it.
- **It finishes where you are first.** While there's a quest you can do in the area, the route doesn't leave it. Only full bags or broken gear,
  something your level opens (your trainer, a mount) and a step you pick yourself come before that.
- **Low quests are skipped, unless you need them.** A quest far below you stays when your class, a dungeon you ticked, an XP bonus, a
  profession or a better quest needs it, and its step says so: "It's needed for Razorfen Downs."
- **The rest of your quest log says why it waits.** Flow Quest Log reads "parked: it's in Desolace, and Focus is on Arathi Highlands", or
  "Could drop" when nothing needs it. Flow never drops a quest by itself, and a finished one is never one to drop.
- **Hand-ins, selling and the bank happen on the way,** not as trips of their own.
- **You have the last word.** Click the Focus line (Flow Router, under the Flow Tracker, under the arrow): not this zone, stay in this one, choose
  another, or turn it off. Your zones, dungeon runs and custom route are kept as they are and count again when it's off. Flow Plan, professions mode
  and your custom route lead when you start them after it, and Focus goes on when they end.
- **Flow Plan's "Level as fast as I can" keeps the low quests you need too,** by the same rule, and its rows say what for.
- `/flow focusmode` tells what it picked and why, the zones it weighed, and what's parked.

## 26.52.84

Not checked in game yet:

- **Quests in your log stay on the route when many new ones come up.** Flow plans about 30 steps at a time, the nearest first. A few seconds after a
  login 18 quests to pick up joined the list, and Blood in the Streets and Goblin Sponsorship, both in the log, dropped off the route without a
  word. Up to 8 steps of quests you have now keep a place, instead of the farthest quests to pick up. Quests to take where you are stay first, and
  a quest outside your picked zones still comes after them.
- **Every step that isn't on the route says why:** outside your zones, further than the 30 nearest, across the sea, waiting for another step, or left
  out by one of your own choices. `/flow nav why` lists them. A battleground's quest an NPC offers says so too, and which tick brings those in.
- **Closing the auction house in the middle of a full price read** no longer stops the game for a quarter of a second: the prices read so far are kept
  over the next moments, none lost.
- **Closing the bank with Flow Banker open** doesn't either: the window fills again once your things are looked through.
- **Post works at the first click when you come back to the auction house within minutes.** Flow said the price was "from before this visit's read" when it
  wasn't reading your bags again at all.
- For reports: what Flow learned about XP buffs is listed once, where it's shared; "food was offered but no button showed it" says which button and why it was
  hidden; and when the game keeps moving the roll window back, the diagnostics say what moved it.

## 26.52.83

Not checked in game yet:

- **Point at a gear set's icon on your bags and see what it puts on.** The pieces it would take from your bags get a yellow border and the
  rest goes a little darker, in the one big bag or in separate ones. It ends when the mouse goes away or you click. Only what isn't on you
  yet is lit; of two rings the same, only the one that goes on.
- **Its tooltip lists the changes**: each piece going on, with its picture and what it replaces; what comes off (a shield, when a staff goes
  on); and a piece that's in your bank or gone. Something better in your bags that a click on a spec's set also puts on is marked "better than
  the set's". With nothing to change it says so.
- **Your order.** Drag an icon to another place (a gold line shows where), or right-click it: Move left, Move right, Order by name. Kept for
  each character. A new set goes last and a renamed one keeps its place; wherever Flow lists your sets they stand in that order. The game's own
  Equipment Manager keeps its own order: the game has no way to change that. The icons now read from left to right; they ran from
  right to left.
- **Edit a set from its icon's right-click menu.** It opened before, but had only "Put it on", its picture and the icons' size. Now: Pieces (leave a slot
  alone, or put in what you're wearing there), Save what you wear into this set, Rename, Delete (both asked first; Flow keeps a copy of a
  deleted one), and Open the game's Equipment Manager. Pictures and sizes are in their own pop-outs. The game changes no sets in a
  fight, and the menu says so.
- **A slot you've told a set to leave alone stays that way.** When Flow brought a spec's set up to date, it put those slots back in.
  Flow no longer takes such a slot for an empty one to fill, either.
- **A better ring goes on the finger with the weaker one** when a click on a set's icon tops the set up.

## 26.52.82

Not checked in game yet:

- **One row for the spells waiting at your class trainer**, not one a spell after every level: "5 spells to train at your class trainer, about
  1g 20s". Click it for the list, the ones you use in fights first, each with its price. Its link icon still opens the step.
- **It says where, how and when.** Flow weighs every trainer of your class it knows, there and back, with your travel spells and your hearthstone's
  cooldown: "Moonglade and back in about 6 min (Teleport: Moonglade there, your hearthstone back)". Until now only the trainer you
  used last was considered, so a druid was sent to Thunder Bluff and never to Loganaar in Moonglade.
- **No trip that isn't worth it.** What counts is the spells you use in fights and can pay for, against the minutes out of your way; while you save for
  riding a dear trip has to be shorter. Not worth one, the row is low and quiet ("Thunder Bluff, when you're next there") and the training
  joins your route when you pass a trainer.
- **Choosing an inn:** the "Set hearthstone" step in a city says when your class has no trainer there.
- A new level's line in chat says how many spells it brings, and nothing when it brings none. `/flow training` shows every trainer weighed.

## 26.52.81

Not checked in game yet:

- **A dungeon's row in the Flow menu has a real box.** Right-click the Flow Router, the Flow Tracker or the arrow, Dungeons: click the box to
  put a dungeon on your route or take it off, as many as you like, the menu stays open. Click the name for that dungeon's own menu, as its arrow
  says. Ctrl + click anywhere on the row is the box too. A dungeon whose quests are all done comes off the same way.
- **"Only those I have quests for"** under the dungeons unticks every one with no quest of yours in the log, and names them first when you point at it.
- **"On the map" says what the map draws.** The choice of zones and the choice of steps stood in two places. Now they are together, under
  "Zoomed out (a continent): how many zones" and "Zoomed in (a zone): how many steps". Point at one to read what you'll see; with the
  world map open, the one your map is on says "your map now". The same two rows are in Flow Settings, Finding your way. What you chose before is kept.
- **A zone you ticked says what's really left there.** "Mulgore: done: 1 left, far below you" or "3 wait for another quest, 2 above your level",
  not "20 left, none at your level now". Quests you can never take, an event's, and level 60 ones only filed under a low zone aren't counted.
  Point at the zone for which quest opens the waiting ones, where it is, and whether they're worth the XP.
- **"Untick the 4 zones with nothing for you now"** stands above your zones when there are any. It names them and nothing is lost: quests in your
  log stay there and finished ones are still handed in. Leaving them ticked does no harm either: they don't pull your route.
- **Flow Dungeon Map is one click from the world map.** Its tab stands beside Flow Quest Log's, on top of the map, and opens on the dungeon you're in or
  going to; click again to close it. It takes the place of the optional round Dungeons button under the Flow button. Flow Quest Log has a
  Dungeons button too. (`/flow buttons` turns Flow's tabs off.)

## 26.52.80

Not checked in game yet:

- **Gear for a profession shows that profession's picture again.** Apothecary Gloves (+2 Herbalism) lost the herb picture in your bags and
  were kept for "an effect Flow can't score" until the next reload. Flow had read their tooltip before the game had sent all of it, and kept that
  half for the whole session. A half tooltip isn't kept any more: Flow asks the game for the rest, reads it again when it comes, and works out
  anew what it had decided from the half one. That goes for everything Flow reads off a tooltip: gear scores, reasons to keep or sell, books,
  skill items, things to open.
- **The diagnostics show what was read of each piece of gear you keep**: how many lines, whether that was all of it, and its "Equip:" lines.

## 26.52.79

Not checked in game yet:

- **A locked box isn't offered to open.** Your Flow key was set to an Iron Lockbox that can't be opened, and Flow Improvements said to open it.
  Flow reads the lock from the box's own words now. Flow Improvements says once, low in the list, what it needs: "Iron Lockbox is locked: a
  rogue with lockpicking 70 opens it; a vendor gives 87c as it is", or your own Pick Lock or key when you have one. It's kept in your bags,
  or listed at the auction house when that clearly pays more than a vendor. Once a rogue has picked the lock, the key opens it.
- **A press that opens nothing isn't offered again** until something in your bags changes, whatever the reason.
- **Reagents go by the rank you have.** Maple Seed was kept for Rebirth although your Rebirth takes Stranglethorn Seed by now. Flow reads what
  each of your spells takes from the spell itself, for every class: what it takes now is kept, what an earlier rank took is sold ("Rebirth now
  takes Stranglethorn Seed"), and what a later rank takes stays. Where the game doesn't say, nothing changes.
- **You're told when you have none of it.** With no reagent for a spell you use, Flow Improvements says what to buy, for how much and who sells
  it, and the route stops at that vendor when you pass close by, never as a trip of its own. In your bank already: it says to take it out.
  `/flow reagents` lists what each spell takes.
- **A quest far above a spell's level isn't named for it any more.** At level 38 Flow said the level 40 Wisdom of the Guardians may teach Tiger's
  Fury, a level 24 spell. Only a class quest round the spell's own level is named now, or the one the game itself says teaches it. With
  neither, Flow stays quiet about a spell no trainer has.

## 26.52.78

Not checked in game yet:

- **Flow Settings opens in a fight again, in a window of its own.** The game doesn't let an add-on open its Options in a fight, so a click on a
  window's cog did nothing then, and the game said Flow was blocked. In a fight you now get the same page in a Flow window, at the part you asked
  for: every setting, the search and the keys. What the game holds back until the fight ends is still set then, and the page says so. Out of a
  fight it opens in the game's Options as before.

## 26.52.77

Not checked in game yet:

- **The yellow "!" is only over mobs worth killing for it.** It means the mob can drop an item that starts a quest you could take. In the
  Alterac Mountains it stood over whole camps for the Pendant of Myzrael (Crystal in the Mountains), which hundreds of kinds of mob
  can drop, each hardly ever. Now a mob is marked when the chance is known and 2 in 100 or better, or when only a few kinds of mob drop
  it; a named one keeps its mark. The Flow Tracker's "quest drop" line follows the same rule.
- **Point at a marked mob and its tooltip says what the "!" is for**: what it drops, which quest that starts and how likely it is, as far as
  that's known. One that isn't worth it says quietly "Can drop Pendant of Myzrael (starts Crystal in the Mountains), rarely"; hold Ctrl for why.
- **The diagnostics say what's marked and since when.** A quest counts once you pick its zone, quest there or stand in it, so a "!" could turn up
  over mobs you'd killed for days with nothing to say why.

## 26.52.76

Not checked in game yet:

- **An upgrade you'd rather sell.** Right-click its row in Flow Improvements (the ! button) and pick "Sell it, don't wear it": your Flow key,
  the messages and your gear sets leave it alone, and it goes on the auction house through Flow Auctions, never to a vendor. One such thing
  is enough for the route to take you past an auction house on your way. "Wear it after all" is in the same menu, on its row in Flow Auctions'
  Sell list too. In Flow Banker: Shift-click it in Deposit, and click its line in Withdraw to undo it. The choice ends by itself once it's
  sold, worn or gone; while it's posted it holds, so one that comes back unsold isn't put on.
- **Flow asks before you wear real gold.** An upgrade that isn't bound to you yet and that a sale would leave 5g or more for (2g while you save
  up for riding) isn't put on by your Flow key any more. Flow Improvements shows one row, "Ring: +12 DPS score, or about 16g at the auction
  house", with both choices. The price is what somebody asks, not a sale, so one from a single listing or a week old counts as half. Cheaper
  upgrades and anything already bound go on as before. Its tick is in Flow Settings, Loot and selling: "Ask before wearing an upgrade worth real gold".
- **"Sell it" for gear that isn't bound means the auction house when that clearly pays more.** It went to the next vendor, whatever it fetched.

## 26.52.75

Not checked in game yet:

- **The profession pouch is on Flow Top Bar's bag slots.** It stands after your four bags: click it to open it, drag a profession bag onto it to
  put it on or off it to take it off (not in a fight). An empty one says so. A game version without that slot shows none.
- **So is the keyring.** It was meant to be there from the start, but Flow asked for it in a way this game doesn't have. Click it at the end of
  the bag slots, Shift-click the bag item, or right-click the bag item: "Open the keyring". "Show the keyring" in the same menu takes it off the
  slots. The game opens a keyring only once you have had a key; if it won't open, Flow says so in the chat.
- **Flow Cooldowns' box is where its icons are.** With two or three cooldowns the box you drag stretched to the left while the icons went right. It
  covers exactly the icons now, whichever way they grow and at every size, and the first icon stays where you put it.
- **Right-click a cooldown icon for its options**, as on Flow Buffs: show or hide the row, which way it grows, its size, "Move in Flow Edit Mode"
  and its part of Flow Settings. The same choices stand in Flow Edit Mode's window and in Flow Settings, On their windows. A right-click on the box in
  Flow Edit Mode opens the menu too, Flow Buffs' as well. Left-clicks still go through the icons to the world.

## 26.52.74

Not checked in game yet:

- **Flow Dungeon Map and Flow Dungeon Quests are one window.** Every dungeon is at the left (search, levels, how far you are, a tick when it's
  on your route), its picture in the middle, and at the right two tabs: Quests, and Bosses and loot. Click a dungeon once and all of it changes.
  "Hide the list" folds the dungeons away; on a smaller screen they start folded. Every way in still works and opens the tab it's about.
- **Scarlet Monastery says which wing.** The floor buttons read Graveyard, Library, Armory and Cathedral, the bosses stand wing by wing, and
  each quest names its wing, the shown wing's quests first. "Scarlet Monastery Library" opens on the Library's floor, not the first. The same for
  Dire Maul and Stratholme.
- **Point at a boss, a drop or a quest to see where it is.** The picture turns to its floor and a line says so; click to keep it there, click
  again to let go. Neither the game nor Questie gives the spot of nearly any boss inside a dungeon, so it says "somewhere on this floor" and
  never makes one up. Where the map does have a mark, the mark lights up, and pointing at a mark lights its row.
- **A quest that starts inside and is done outside says so.** Vorrel's Revenge: you take it from Vorrel Sengutz in the Graveyard, the ring is on
  Nancy Vishas (elite) in the Alterac Mountains, and Monika Sengutz takes it. It said only "It starts inside the dungeon". Once it's in your log it's
  no longer counted as something to finish in the dungeon.

## 26.52.73

Not checked in game yet:

- **Flow Dungeon Map opens on the dungeon you're going to.** It opened on Excavation Site: Wetlands, a run still ticked with every quest in it
  done, while four wings of Scarlet Monastery came next on the route. Now it's the dungeon you're in, else the one that comes first on your route,
  else another you ticked with quests left; one you've finished only when there's nothing else. Flow Dungeon Quests, the Flow Tracker's map button
  and the key all go by the same rule.
- **A dungeon with no picture isn't an empty window.** It says there's none and lists the dungeon's quests there, with its bosses at the right.
- **The Dungeons menu starts with Flow Dungeon Map, Flow Dungeon Quests and Suggest dungeons,** then a line, then the dungeons. They were at the
  very bottom.
- **Picking a dungeon is short now.** Flow Dungeon Map's "Dungeons..." lists yours first (the one you're in, on your route, with quests in your
  log), then those near your level; all the others pop out beside it, A to Z, and names this game doesn't list (Black Temple, Firelands) are apart.
- **A Flow menu never runs off the screen.** One with more rows than fit scrolls with the mouse wheel, and says how many more there are above and
  below. Every Flow menu and its pop-outs do this.
- **A dungeon in wings has the levels of all its wings.** Scarlet Monastery read "level 30", so at 37 it counted as below you.

## 26.52.72

Not checked in game yet:

- **The arrow no longer sends you back to the bank for things you've already put away.** "Bank: put 4 stacks away" was counted before you put them away,
  and Flow Banker then said there was nothing to move. The step now goes as soon as they're in the bank, and opening or closing the bank always
  counts again.

## 26.52.71

Not checked in game yet:

- **The auction lengths say the hours you really get.** What was "24 h" is 8 hours on Forever: 21 of your auctions, read from the auction house's own
  list, had 8.0 h each. The three are 2, 8 and 24 hours now, the first and last by classic's rule until Flow has seen one.
- **Auto, a fourth button, is the usual**: Flow lists each thing for 24 hours where the dearer deposit is worth the time it buys, else for 8.
  So a dearer price gets a whole day to find its buyer. Click a length to use it for everything; click Auto to go back.
- **Something bought to resell no longer waits for ever at what you paid.** 3 Greater Mystic Essence bought at 28s each went up at 30s at every visit while
  the market paid 23s to 25s. Come back twice, it goes up at what sells now.

## 26.52.70

Not checked in game yet:

- **A sale is matched to the post at its very price.** Light Leather that sold at 38c was counted for an older post at 37c, so Flow didn't learn
  that 38c sells. Your past letters are matched again once more.
- A ladder with one rung sold and dearer ones back counts as a whole sale for every cheaper price.

## 26.52.69

Not checked in game yet:

- **Flow Auctions learns what to ask from your own sales**, where it always asked 1% under the cheapest: "I want to maximize our profits ... if
  something's working and we're doing great, then we keep doing more of it. And if it stops working, then we pivot." Each thing you sell is
  asked at the price that has earned you most, going by what sold and what came back, counting the house's cut and lost deposits. Recent
  sales count most, so when a price stops working Flow comes down by itself, and goes back up when buyers return.
- **A few of each stack go up a little dearer, after the rest, to find out if buyers pay it** ("a try" on the row). It sold: Flow asks more next
  time. It came back: it stays down, and tries again a few days later. Just keep pressing Post next.
- **Point at a row's icon to see why it asks that price.** `/flow pricing` lists everything it has learned.
- Your own price in the row still wins, and so does a running Flow Price Ladder; its rungs teach Flow like any other post, so a ladder's best
  price no longer stands for good. To turn it off: Flow Settings, Auctions and Prices, "Learn what to ask from your own sales".
- **What came back unsold is matched to the right post.** It went to the oldest post of that item, so a ladder's cheap rungs that had sold were
  marked as back unsold, and auctions back within 11 hours were put on other posts. Your past letters are matched again once.

## 26.52.68

Not checked in game yet:

- **Alt + click an item in Flow's own windows for its price history**, as in your bags: "I alt-click on the things from like the flow auctions
  sell tab ... and it doesn't work ... It's just annoying that I have to go find the item in my bags." It works on the whole row in Flow
  Auctions' Sell and Market, on an item in Buy, on the bar's Post and Buy buttons, and in the Flow Seller, Flow Banker, Flow Boss Drops, Flow
  Quest Text's rewards, Flow Batch, the crafting suggestions under the profession window, Flow Crafting Plan's shopping list and Flow Improvements.
- **It only opens the chart.** Alt + click on Post, Buy, Sell or Buy back doesn't post, buy or sell. Before, it did, as a plain click does.
  Every other click is as it was, and so are the price boxes.
- **Flow Banker's Find, and Flow Crafting Plan's shopping list**: a line can be pointed at and clicked now, and opens that item's price chart.
- In Flow Banker, Alt + click on something you once bought back or chose to keep still means "Flow may sell it again", as its tooltip says.
- **The tooltip's "Alt + click it for its price chart" shows only where that works**: not on your action bars, and not with the setting off
  (Flow Settings, "Alt + click an item: its auction price chart").

## 26.52.67

- **A self-test of Flow Plan no longer fails when you reload in flight or in a dungeon.** It looked at where you really were, and Flow rightly
  doesn't judge a stop of your plan there. Nothing changes in play.

## 26.52.66

Not checked in game yet:

- **The route hands in your finished quests before it takes you out of a camp**: "it's telling me to fly from Tarren Mill to Hammerfall, but I
  have quests to turn in here ... I just don't know why it thinks the optimal path is to have me fly away with all these quests to turn in
  here and just not turn them in while I'm here." For every camp, by flight, zeppelin, boat, spell or on foot: a finished quest's hand-in a short
  walk from where you leave goes before the trip, when leaving it would mean coming back. It's in that order from the start, before you reach the camp.
- **On your way already, or standing at the flight master: the same.** The trip isn't dropped: it stays on the list and is next as soon as they're
  handed in. A step you picked yourself, an open flight map and a flight master you're talking to still stay first.
- **Nearly full bags are sold there too**, when a merchant you know stands in that camp, not at the end of the trip. Quests the route means to pick
  up there are taken before you set out as well.
- **The step's card says so**: "Before "Fly from Tarren Mill to Hammerfall": it's where you leave from, and leaving it means coming back."
- **Why it happened**: the walk to a flight master was counted in a straight line, over the hills, where the walk to the quest givers beside it went
  round by the pass. So flying out of the camp looked 700 yards shorter than stopping in it. Both go by the pass now, which can change
  other routes with a flight in them. And once you were near the flight master, nothing was let in before the flight.
- For a report: the diagnostics now list the hand-ins near the place each long trip leaves from, and why each was or wasn't put first.

## 26.52.65

Not checked in game yet:

- **Riding costs 100g at level 40, with your first mount in it.** Flow had the old split, 20g to learn and 80g for the mount, so at 40 it could
  send you to the trainer with 20g. "Learn riding" now waits until you have all of it. A mount after the first is about 20g. These are players'
  guides' numbers, and Flow says so.
- **Your riding trainer's own price wins.** Open the trainer's window once, at any level, and Flow uses that price from then on; your reputation's
  discount is already in it.
- **Can ride, no mount yet**: "Get your first mount", at the mount vendor, with no price on it, since you've paid for it.
- **Paladins and warlocks aren't told to save.** By the same guides their class quest at 40 gives the mount and riding with it.
- **The savings line says what's left, and where your gold came from**: "Save for your mount at level 40: about 100g (you have 40.2g), 59.8g to
  go; your best zone this week, Hillsbrad Foothills, made 3.3g an hour". The zone is your own last 7 days, needs half an hour there, and leaves
  out a single lucky drop. No such zone: only what's left. Enough gold: it says so.

## 26.52.64

Not checked in game yet:

- **The Flow Router's professions line no longer lies on the text above it**: "the professions thing in the flow route is kind of hovering
  over the text a little bit". When the title took two lines or more, only the steps moved down. Now your waypoint's line, the professions'
  line and the steps each start under the one before, however long the title is.
- **Point at the professions line and the map shows where to go**: "it'd be really nice if on the map it showed the area that the little arrow
  is pointing to and like the place I should go to do the professions". The map shows that place alone, as it does for a step you point at. For
  herbs and ore that's every spot Flow knows near you of the kinds the line names, the one to go to first named; for a step, its
  area and its spot. Move the mouse off the line and the map is as it was.
- **Its tooltip names the place**: what, how far, which zone, your skill, why, and the profession step after it. On another map it says which zone
  to open.
- **A click with no profession step to open** keeps the nearest herb or vein on the map for 20 seconds. With a step, it opens the step as before.
- **The line, the map and the arrow always mean the same place.** With a profession step far off and a herb near, the line named the step
  while the minimap pointed to the herb. The line names the herb now, and its tooltip the step that comes after.
- **The Flow Tracker's line does the same** while the world map is open, and the note under its steps ("Finishing The Barrens first, then the
  next zone") no longer hangs out of the tracker when it takes two lines.

## 26.52.63

Not checked in game yet:

- **Every step says why it's on your route**: "when I click on a step, it doesn't show me why it's there ... Which of the things I have
  selected does it currently match? Or maybe there's multiple". A step's card and tooltip have a line "Why it's here:" that names each
  choice of yours it matches: a dungeon run you picked and what the quest is to it (its own, one that comes before it, one that leads to
  it), your pick, your custom route, Flow Plan, your class, your zones, your quest log, a profession, or what set an errand off.
- **A step outside your zones says so**, why it's there anyway, and how to change that: "Hillsbrad Foothills isn't one of your zones. It's
  for City of Dalaran, a dungeon run you picked: it comes before Heart of Disruption, one of its quests." For other steps Ctrl says what
  changes it.
- **A flight, a zeppelin or a visit to the bank for a craft** names the step it leads to, and why that one is there.
- **The same words** stand under each quest of an area's row, in Flow Quest Line and in Flow Quest Text.
- **For developers:** `/flow nav why` and the export give each step's reasons, and a planned step with none is a problem entry. The
  diagnostics' zones check no longer calls a right route wrong because of a finished quest's hand-in in one of your zones.

## 26.52.62

- **Fixed:** an error at the auction house when the game sent a system message it hides from add-ons. Ten other places that read what the game
  may hide had the same mistake, and the code check now refuses it.
- **For developers:** the self-tests wait for your next `/reload` when you log out and the game has already let go of your character. It answers
  everything with nothing by then (no money, no quests), and four tests failed on 25 Dec, by all signs only for that. The diagnostics and the route check say so too.

## 26.52.61

- **For developers:** the self-test of the self button's docking still looked for the layouts in the buttons' right-click menu. They moved to
  Flow Buttons' All buttons tab in 26.52.57, and its click test now presses each of them, Free included. Nothing changes in play.

## 26.52.60

Not checked in game yet:

- **A city's fishing on the world map**: "the way we show the fishing levels for zones (on hover) makes it so I cannot see the levels for
  cities like UC". Hover a zone on the continent's map and its card names its city too: Tirisfal Glades says "Undercity: Fishing 1".
  The same for Orgrimmar, Thunder Bluff, Stormwind, Ironforge and Darnassus.
- **Point at the city itself**, on the continent's map or on its zone's own map, and the card is the city's. You don't have to hit it
  exactly, and Ctrl lists the city's fish (none are recorded for Ironforge). On a zone's card Ctrl lists the zone's own.
- **A tooltip no longer takes the card away** unless the two would lie over each other. With the map as a window, the card moves to the
  other end under the map when a pin's tooltip takes its place; it never moves onto the map.
- **The Fishing line's colour is about your skill**: green when nothing gets away, yellow when some does, red when you'd catch nothing.
  The number is the least skill that catches anything there: Undercity says 1, and nothing gets away from 75.

## 26.52.59

- For developers: the self-test of a Flow button's right-click menu stopped with an error when the tests ran with Flow Buttons open, since
  the menu then says "Leave Flow Edit Mode". It reads the menu in both states now. Nothing changes in play.

## 26.52.58

- For developers: the self-test "world button: what a key does for each kind of step" passed or failed at random. It took reeling in
  and gathering, which are the same press, for a clash whenever gathering happened to come first. It goes through the steps in a fixed
  order now, says those two are the same press, and holds every other kind against each other. Nothing changes in play.

## 26.52.57

Not checked in game yet:

- **Flow Buttons is the one place to set up your buttons**: a tab for each button ("Button 3 (R)") and one for all of them. Right-click
  a button, *Set up this button*; `/flow jobs`; or click a button in Flow Edit Mode.
- **A button's tab** starts with its jobs, a tick each. The ones Flow would give it say "Flow suggests", so you see Flow's set-up and
  yours together, and "on button 4" says where else a job is. A line says whether you've changed it, with *Reset to Flow's* for this
  button only: its keys, its place and the spells you chose for its presses stay.
- **Options, under the job they belong to**: Fight, Heal, Buffs and Rest each open theirs, and say whether they're for this button or for
  every button with that job.
- Below: what the key, Shift, Ctrl, Alt and Ctrl + Shift cast, in the form you're in or any other (*All situations* lists every one, in the
  tab's place), with a new *Reset presses* for this button alone; its two keys; Swap; and when it shows.
- **When a button shows is one choice**: hide with nothing to do, stay while something is due, or always show. It takes the place of
  "Button 2 always shows its key" and "A button nobody presses goes away after half a minute"; what you had ticked holds.
- **All buttons**: every button's jobs and presses at a glance, how many, where they go, the same on every character, how they look, and
  *Reset every button to Flow's*, which asks once more first.
- **The right-click menu is short**: the button's jobs, Reset to Flow's, Set up this button, Flow Edit Mode. The long "More for the
  buttons" list and "Put Flow's set-up back" are gone. Every setting is still in Flow Settings and its search.
- Your jobs, keys, chosen spells, places and number of buttons stay as they are.

## 26.52.56

Not checked in game yet:

- **One Heal job on the buttons**, where there were two (Heal yourself and Heal your group). Each Heal button now has its own choice of
  who its heals go on: a friendly player you target, else you; or whoever your mouse is over.
- **Your set-up comes over by itself**, each button healing whom it healed: Heal your group alone is Heal on whoever your mouse is over,
  Heal yourself (with or without Heal your group) is Heal on your target, else you. The set-ups kept for other numbers of buttons too.
- Bringing a friend back, your healthstone and your healing potion all belong to Heal. With a Heal button of each sort they're shared
  out as before: the potion on the one that heals you, bringing back on the one that follows your mouse. A set-up with only one sort
  now has all of them on it, so a class that can bring people back finds that spell on one of the button's last presses.
- `/flow jobs heal 3 on` as before; `/flow jobs healOthers 4 on` still works and gives Heal on whoever your mouse is over.

## 26.52.55

Not checked in game yet:

- **Looting and skinning your kills are ready on their button at once.** They're part of "Out in the world" since 26.52.54, on
  whichever button has that job. Buttons 2 to 4 now look again the moment a fight ends, you target something else or a corpse is
  emptied, as button 1 does; before, a press within a quarter second of the kill could still do the step from before.
- The job's note in a button's menu names what it brings: looting and skinning, herbs and ore, fishing and reeling in, quest items and
  other things to use, clams and crates, crafting, better gear, a dead friend to raise.

## 26.52.54

Not checked in game yet:

- **"Out in the world" is one button's, all of it.** With the job on your fourth button, its key cast your line but button 1 reeled
  it in; looting, gathering, a window's "Make 4" button and clearing your target stayed on button 1 too. Now every such step is on the
  button with the job, and button 1 without it shows none of them. Two buttons with the job: the first one with a key does it. With
  the job on no button, button 1 does it, as before. Sitting by a campfire goes by Rest the same way.
- **While your line is out, that key only reels in.** Thorns wearing off could take the key, and pressing it lost the fish.
  Buttons 3 and 4 say what a press does under the icon, since casting and reeling in have the same picture.
- **A fishing lure or a weapon stone on button 3 or 4 is told what to go on.** Pressing Nightcrawlers there did nothing: those
  buttons used the item without saying "on your fishing pole", so the game waited for you to click one. The same goes for a stone on
  Shift, Ctrl or Alt of any button. If a lure still doesn't go on, Flow's list of your last presses now says what the game did with it.
- Your weapons go back on after fishing also when button 3 or 4 put the pole on: they didn't remember what you had.

## 26.52.53

Not checked in game yet:

- **Quest items in your bags are matched to their quests.** Flow asked about everything you carry right after login, before Questie was
  ready, took that for "no quest" and kept the answer until the next reload. So a Blood Shard said "no quest Flow knows of does: sell
  it", when Mangletooth in Camp Taurajo takes it for a blessing of your choice. Now Flow asks again once Questie is ready, and until then
  it keeps such an item. The same goes for things an upcoming quest will want.
- For developers: the two self-tests that failed on 26.52.52. One had found the fault above; it now also fails when no hand-in is found
  at all, which it used to pass over. The other counted the Dungeons menu's rows without the finished dungeons you still have ticked.

## 26.52.52

Not checked in game yet:

- **Put Flow Plan's stops in your own order.** Drag a stop to another place in the list, or use the arrows beside it. What has to come
  first stays first, and Flow says so ("Scarlet Monastery can't go before Undercity: Test of Lore is done there first"). Your order is
  kept when the plan is worked out again, and a new stop goes where it's least out of the way. **Flow's order** puts it back.
  With the plan on, a stop you put at the top is where you go now.
- **Find a dungeon, a zone or a quest by name.** Type a part of it in the box above the ticks and tick what you want. That reaches
  dungeons and zones that aren't in the list, and quests you don't have yet: the plan then goes to pick them up. A quest you
  can't take says why.
- **A tick that's no longer of use says so**, in one quiet line in the plan: "City of Dalaran (your quests there are all done)". The
  Dungeons list in the Flow Router and the Flow menu shows such a dungeon too; until now it was still ticked but nowhere to be seen.

## 26.52.51

Not checked in game yet:

- **The route follows Flow Plan.** Press **Start this plan** (`/flow plan`), and your route is the first stop's quests and nothing else
  of yours: it stays there until the stop is done, then goes on to the next. Errands, trainers and flight paths ride along by the
  ticks of a custom route, and a step you pick still goes first.
- **It says which stop you're on**: "Stop 2 of 4: Undercity", under the Flow Tracker, under the arrow and in the Flow Router. Click it to
  skip the stop, call it done, pause the plan or stop it. The window has the same buttons, and Skip on every stop.
- **Nothing of yours is changed.** Your zones, dungeon runs and custom route wait as they are, and are back when the plan ends, is
  paused or stopped, also after a `/reload` or a logout. A zone or a run you tick yourself meanwhile is ticked in both.
- **A stop is done when its quests say so**: handed in, finished or dropped. If what's left there can't be done now, Flow says so
  and goes on, and those quests wait under Later with a Put back button. A dungeon with quests left is never called done for you.
- **"Only for this plan"** picks up no other quests, and says that's why when you ask about one. "Anything on the way" picks up quests at
  the stop you're on, and does them with the plan. "Accept everything" and quests you take yourself work as always.
- **The later stops are worked out again** as quests are done, taken or dropped; the one you're on doesn't move.
- Without a plan, or with it paused, your route is what it was.

## 26.52.50

Not checked in game yet:

- **No more flight from Thousand Needles to a city you're standing next to.** In Mulgore, 700 yards from Thunder Bluff's bank, the
  first step was "Fly from Freewind Post to Thunder Bluff", with your hearthstone in the arrow's place. Flow had never recognised
  one of your lift rides, so it knew "no way into the city" and guessed a walk twice as long as yours really is. Now your own trails count:
  if you've walked into (or out of) a city, Flow plans the walk, and the arrow follows your trail in.
- **A flight step leaves as soon as walking is as quick.** It's looked at every 5 seconds; before, it could stay a minute or more.
- **The first step no longer swaps between two flights once a minute.** The route is now planned on from where a flight or zeppelin
  puts you down. It used to go on from the flight master where you board, so your bank was the one in Gadgetzan, then the one in
  Thunder Bluff, and so on.
- **The zeppelin step weighs the same walk as the arrow and the flight step.** It counted a straight line.
- **For developers:** the self-test "picking the next step makes an orange Custom route" no longer depends on where you stand.

## 26.52.49

Not checked in game yet:

- **Flow Plan: say what you want to do, and see it as a few stops.** Tick dungeons at your level, zones to finish, "Clean up
  my quest log" or "Level as fast as I can", and whether new quests are only for this plan or anything on the way. Each tick
  says how many of your quests it covers. Flow puts it all in order: the shortest way round by your own flights, boats and
  teleports, what opens a dungeon's quest before that dungeon, and nothing left behind before you cross the sea.
- **Each stop says what there is to do and why it's there.** Click one to see its quests; click a quest for Flow Quest Line.
- **Every other quest has an answer too:** Later or Could drop, with the reason. Flow never drops one by itself: the Drop
  button asks first, as in Flow Quest Log.
- **To open it:** "Flow Plan" in the Flow menu, Plan at the top of the Flow Router's list, the button in Flow Quest Log, or `/flow plan`.
- This is a look ahead: your route isn't changed by it yet. Starting a plan comes next.

## 26.52.48

Not checked in game yet:

- **For developers: a self-test no longer fails because you left Flow Quest Text open.** Nothing was wrong with the window: the
  test cleared your saved choice but not the panel already standing on Flow Quest Log. Every test that opens Flow Quest Log now
  starts without the panel.
- **The self-tests leave Flow Quest Log as you had it.** Some closed it, or left Flow Quest Text on another quest than the one
  you were reading.

## 26.52.47

Not checked in game yet:

- **The arrow no longer looks for a trail over and over.** With no trail to follow, it searched your whole walked network every
  second and turned the same answer down every second. On the way down from Thunder Bluff that was up to 38 ms in one frame, a
  hitch you could see. Now "no way there" is remembered until your trails change, and a big search isn't made again for up to 12
  seconds. A new step is still looked at straight away.
- **Ticking a kind of step in "Route includes" doesn't freeze the game for a moment.** The route is worked out again over the next
  few frames instead of all in the click.
- **Quicker verdicts on your bags and bank**, and less work to open Flow Settings or to switch Flow Improvements on or off.
- **For developers: a self-test run can't be lost.** On 24 December the game stopped one after 19.5 seconds and nothing was kept.
  Now what's been tested is kept as it goes, Flow stops by itself after 8 seconds, and the rest runs at the next `/reload`. Until
  then it says "1,400 of 2,124 so far", never "passed". A test the game stopped is tried first next time, and what it had changed
  is put back. A stopped run is on `/flow problems` and at the top of the diagnostics.
- **`/flow test` runs over a few seconds** while the game goes on, instead of freezing it, and waits while you're in a fight.

## 26.52.46

Not checked in game yet:

- **A Flow button's tooltip no longer starts with a line and nothing above it.** It did that when the button had no spell or
  item of its own to show: a ring or trinket to put on, sitting by a campfire, or nothing to press.
- **A ring or trinket to put on shows its own tooltip**, so you see what you're putting on, with "Equip it (that slot is
  empty)" or how much of an upgrade it is under it. Other gear and items say what the press does there too.
- **A spell's name is said once.** With its own tooltip above, the line under it is just the press: "Ctrl + E: on you". The small
  icons' tooltips do the same.

## 26.52.45

Not checked in game yet:

- **Flow Quest Log's quests stand in from their headings.** A zone stands in from its continent, and its quests in from the
  zone, so you see at a glance what belongs to what. The columns on the right line up on every row, under their headers.
- **A finished quest says "Hand in"**, as its heading counts it, not "Later". Its reason says who takes it and what it waits
  for, without the continent it already stands under.
- **More room for the quest's name and why.** The headings name the zones, so the grouped list has no Zone column; the Zone
  header is at the left, over the headings, and still picks which zones to show. The flat list (the Quest header) has its
  Zone column as before.
- **The line at the top counts as the headings do:** "35 quests: 12 to hand in, 4 to do now, 9 later, 7 for a run, 3 could drop."

## 26.52.44

Not checked in game yet:

- **Only a dungeon you've picked brings its quests.** 26.52.43 sent you to pick up a quest for any dungeon at your level when
  its giver was close by. Now a dungeon's quests are steps, and accepted for you, once that dungeon is on your route (Flow Router,
  Dungeons), and not before, even in a zone you picked. This goes for raids too. You can always take one yourself.
- **The quest says why it was left:** "it's for The Drowned City (level 35 to 42), which isn't one of your dungeon runs". The
  Zones list no longer counts such a quest as one to pick up; its tooltip says how many there are.
- Quests for a dungeon across the sea are still offered just before you take the boat, as before.

## 26.52.43

Not checked in game yet:

- **A dungeon's quest goes by the dungeon, not by your Quest levels limit.** Ancient Gurubashi Idol is a level 40 quest for
  The Drowned City, which is for level 35 to 42. At 36 you'd want it, but Flow left it alone as "4 above your level". Now a
  dungeon's quest is yours to take from two levels below where its dungeon starts (and once the game gives it to you): the
  same line the Dungeons list has always drawn. Quest levels still decides for quests you do on your own, and for raids.
- **Beside someone with a quest for a dungeon at your level? It's a step.** Whatever zones you picked, up to three at a time,
  within 200 yards. The step says the dungeon's levels, and when the same person takes it in: "Hand it in back here".
- **A quest for a dungeon that's too high says so:** "The Drowned City is for level 35 to 42 (Flow takes its quests from level
  33)", in chat, Flow Dungeon Quests and Flow Quest Log. The Zones list counts dungeon quests the same way.

## 26.52.42

- **A flight isn't taken for the boat** (not checked in game yet). Ratchet's flight master stands by the dock, and the first
  seconds of a flight from there could plan your route from Booty Bay. Flow now goes by the flight you chose, from the click on,
  without waiting for the game to say you're flying. A loading screen near a dock isn't taken for a boat either.

## 26.52.41

Not checked in game yet:

- **"16 to pick up" means sixteen you can take now.** The Zones list counted every quest around your level, so Desolace
  said 16 and Thousand Needles 7 with none of them to be had. The ones that wait are said apart ("1 step, 11 more after
  other quests or levels"), and the zone's tooltip says why: after another quest, from a higher level, ones you hid, ones
  that aren't for you. A zone with nothing to start on isn't "suggested", and a picked one is "done for now" until there is.
- **By a boat or zeppelin, Flow thinks you're aboard only once it has left** with you on it: carried 5 seconds and 60 yards
  away from the dock. Jumping off a ledge by Ratchet's dock was enough before, and the route was planned from Booty Bay for
  half a minute.
- **Mobs the quest data calls friendly:** Flow now goes by their faction. Stone Tokens' Dalaran mobs are the Horde's enemies,
  so that step was right. Where nothing tells, the step says Flow isn't sure you can attack them, and pointing at one
  settles it.
- **Less of a hitch from your professions' plan:** a slow one (Cooking) is worked out over several frames, with the same steps.

## 26.52.40

**Hearthstone suggestions** (not checked in game yet). "Should I put it in TB when I get there since heading to STV afterwards?"

- **Flow works out which inn your hearthstone is worth most at,** for the steps ahead of you: the ones on your route and the
  ones waiting across the sea. It counts the travelling the stone would save by what you really have, so an inn your own
  teleport already gets you to is worth little (a druid at Thunder Bluff), and a town with a bank and a boat goes before a
  village that's about as good.
- **When that inn is across the sea, the boat's or zeppelin's step says so** in one line: "Set your hearthstone in Booty Bay
  when you get there: 7 of your steps are round it."
- **The "Set hearthstone" step** comes when you're at an inn that's clearly better than your home. Its details say why this
  inn, about how much time it saves, and what's left round your home now. Leave without setting it and it stays away until
  your zones or your steps change a lot.
- **A tick of its own:** "Hearthstone suggestions" in the route menu and in Flow Settings under Finding your way, the same
  setting as `/flow hearth on|off`. It was part of "Repair, selling, hearthstone"; if you had that unticked, it starts off.
- Flow knows many more inns: Booty Bay, Ratchet, Gadgetzan, Everlook, Tarren Mill, Freewind Post, Southshore, Theramore and
  others.

## 26.52.39

Finishing where you are before you sail (not checked in game yet). "It doesn't seem like we're ... finishing our areas."

- **A zeppelin, a boat or a cast to another continent waits for what's near you.** Steps within 1,000 yards of you, and
  steps in a zone you picked to finish first, come before it, and so does the flight to the boat. From Thunder Bluff the
  route flew to Ratchet for the boat with four Mulgore steps 670 yards away. A hearthstone that brings you back here no
  longer changes that.
- **One far step doesn't hold up a boat many steps wait for.** It comes after the crossing when going there first costs
  more than coming back for it. The crossing's details say why it's first or last, and which steps it waits for.
- What still goes first: a crossing you picked yourself, and one you've already set off for.
- **Quests to take before you cross.** With a crossing on your route, a quest you can take now for a dungeon at your level
  over there is a step when its giver is close by ("Accept: Compendium of the Fallen (for Scarlet Monastery Library)"),
  three at most. One further off on this side is named on the crossing's details.
- **A dungeon quest over several wings shows under each of them,** with what's there: "Into The Scarlet Monastery" is under
  the Library with "Houndmaster Loksey is here; the rest is in Armory and Cathedral". Drops found in several wings count for
  each. What you've done is left out, and its XP is shared between the wings.
- **A finished quest opens the next one.** "Gnomer-gooooone!" said an earlier part had to be done inside, with "Chief
  Engineer Scooty" finished in your log. It says to hand that in and take it, and the run's entrance comes after the
  hand-in.

## 26.52.38

From the diagnostics of 24 December (not checked in game yet):

- **The arrow** no longer turns onto a trail for the last few yards when the trail is as good as straight, and then back: it
  did that beside Thunder Bluff's flight master. A short trail that goes round to a door is still followed.
- **A new step** isn't led along the last step's trail for its first second.
- **Smoother:** who sells what your professions need is read from the quest data once a session, not at every look at your
  route.
- Flow Problems says which part of a slow moment was the slowest, and a change of the arrow's way says why it was straight to
  begin with.

## 26.52.37

- **Flow Quest Log groups your quests by where you do them next** (not checked in game yet). The game's quest log puts most
  quests under the zone you took them in, so a log read as six quests in Thousand Needles can be six quests in the Eastern
  Kingdoms. In Your quests they now stand under the continent, then the zone, of their next step, each heading with its
  count: "Eastern Kingdoms: 22 (6 to hand in, 14 later, 2 could drop)", "Undercity: 3 (2 to hand in, 1 later)".
  - The continent you're on comes first and the zone you're in first in it, then the order your route goes, then where
    there's most to do. In a zone: to hand in, Do now, Later, Run, Could drop.
  - A dungeon's quests stand under the dungeon, with where its entrance is. A finished quest stands where it's handed in,
    a dungeon's too. One Flow can't place stands under "Place not known", and its Zone column says "from Thousand Needles"
    (only where you took it) or "maybe" (only what the quest data says).
  - Click a heading to fold it; what you fold is kept for this character. A step card's link opens the headings its quest
    is under and scrolls to it. Tidy up and the quests you left behind always come up with everything open.
  - Point at a quest: the panel names its other zones ("Next in Badlands, then Undercity") and where it was taken.
  - The flat list is still there: click the Quest header and pick a sort (what to do, level, name, zone).
- **The Zone column and the Map link go by the quest's next step.** For an unfinished quest they could show where it's handed
  in, and for a finished dungeon quest they showed the dungeon.

## 26.52.36

- **Flow Auctions' Buy page draws again when your route has something to buy** (not checked in game yet). Since 26.52.30
  it stopped halfway whenever a step sent you to buy something: the page kept its old line, rows and buttons, and each
  press of Buy did its work and then failed with an error. A self-test for that button found it.
- **Less of a hitch from the Well Fed food Flow picks.** The first look after a login or a `/reload` asked the game about
  every item Flow has a price for, all in one frame (50 ms). Now it's a few milliseconds a frame, for your route and for
  what Flow keeps in your bags, with the same food picked. Your bags' verdicts wait those few frames, and nothing is sold
  or posted before the list is whole.
- The settings for the minimap's thin ring and its Shift+right-click menu are under Flow Router in Flow Settings, and
  "Boss drops: only what your class can use" is under Flow Dungeon Map.

## 26.52.35

- **A post counts only once the auction house has taken it** (not checked in game yet). "I'll say I want to do 4 stacks
  of 1 each ... when I hit post 1 of 4, 2 of 4, 3 of 4, or 4 of 4 at the end, I still have 2 left." The auction house
  takes one message at a time and drops one sent while it's busy. Flow counted a post the moment you pressed, so a
  dropped one counted too and the ladder went on to the next price. Now a press says "Posting...", the Post buttons wait
  for the answer (about a second), and then it says "Posted". One that didn't go up says "The auction house was busy: that
  one didn't go up. Press again.", and the same button posts it again.
- **While you're posting, Flow's own price look-ups wait**, so they don't get in the way of your next press.
- Posts made in the game's own window are counted by the same rule.
- **Flow Price Ladder uses what you hold:** the window says "Uses all 4." or "Leaves 2 in your bags.", and asking for more
  stacks than you have makes a ladder of those you do have, its prices still in even steps from low to high. It tells you
  as each one goes up ("Rung 2 of 4 up. Next: 1.12s each.") and at the end ("4 of 4 up.").
- **Each of your auctions stands for one post.** One auction could mark two posts at nearly the same price as "still up".
- The Ladder, Post and Post 1 buttons are as wide as their words, with room at each side.
- Posts and ladder rungs counted before this version stay as they are. A ladder that skipped a price won't finish by
  itself: open Ladder and start a new one.

## 26.52.34

Nothing changes in the game. For anyone who helps build Flow: a guide to making a Flow window ([docs/UI.md](docs/UI.md)),
with which part to use for which job, a window to copy, the house rules for the keys, and what gets shared next. The check
run before every change now refuses a text box made by hand, and more buttons, tooltips, close buttons, ticks or scroll
areas made by hand than there already are.

## 26.52.33

Every box you type in, in every Flow window, is now the same box and answers the same keys (not checked in game yet): Tab
and Shift+Tab go round a window's boxes, Enter keeps what you typed and leaves the box, a click elsewhere keeps it too, and
Escape puts back what was there. What changes for you:

- **Flow Batch:** Tab goes down the counts. Escape puts a count back (it used to keep what you'd just typed).
- **Flow Look:** Tab goes between the mob and the key. In the key's box, Escape puts the key back and Enter leaves the box
  (it did nothing).
- **Flow Banker's and Flow Dungeon Quests' search:** Escape empties the search, and leaves the box when it's empty, as in
  Flow Settings (it used to leave the words there). In Flow Dungeon Quests, Enter leaves the box.
- **Flow Feedback, Flow Settings Import and Flow Chat's connect text** scroll with the cursor, and their text is as wide as
  the window.
- The letters are one size in every small box, with the same room at its edges.

What stays, on purpose: Flow Auctions' price boxes (gold, silver, copper, how many, then round, within the row), Enter
sending in Flow Chat and Escape leaving your message there, Enter going to the next match in Flow Settings' search, and
Escape closing Flow Copy, Flow Settings Import, a boss's note and Flow Look from its first box.

## 26.52.32

- **Tab moves through Flow Price Ladder's boxes** (not checked in game yet): Stacks, Each, From %, To % and round again;
  Shift+Tab goes back. The box you land in has its number selected, so you just type. Enter keeps what you typed, Escape
  puts back what was there, and each box says what it's for when you point at it.
- It's the first window on a text box of Flow's own that every window will share, so they all answer the same keys. The
  others follow.

## 26.52.31

- **Flow stops posting what doesn't sell.** It gives up on an item after 10 auctions in a row come back unsold, or
  once the deposits lost eat what it would earn over a vendor. It counted only the game's chat line for an expired
  auction, which never came on Forever, so it never gave up: a Craftsman's Writ came back 28 times by mail and was still
  marked "Auction house". It now counts the auction house's letters in your mail too. Something given up on goes to a
  vendor, or, when vendors refuse it, is marked to drop ("drop it when you need the room").
- **A price of 0c is known, not missing.** "No auction price known yet" showed under a tooltip that had the 0c price.
  Now it says "the auction house's cheapest is 0c: worth nothing there". A look-up that works out under a copper each
  is no longer kept as a price, and each look-up's line in the visit log says what the game sent (unit, buyout, bid,
  quantity). Some non-stacking items' look-ups came back far under the whole list's cheapest (a Shredder Operating
  Manual page 47c against 4.25s); the cause isn't known yet, and those lines will tell.
- **Flow Auctions' Sell page has one line at the top** that can't run over the rows; point at it for the whole
  explanation. Not checked in game yet.

## 26.52.30

- **What your route sends you to buy is on Flow Auctions' list, every time** (not checked in game yet). "Flow is telling
  me to go buy 9 things, I get to the AH in TB and Flow Auctions has no clue what to buy." The step was Well Fed food
  for your XP bonuses, and Flow Auctions only knew the buy steps of quests and professions. Now each step says what it
  buys, how many, for how much and where, and the list is made from that. A vendor's step never lands on it.
- It names them: the Summary says "For your route: buy 9 Rockscale Cod", the button "Buy 9 [Rockscale Cod]", and pointing
  at the step says Flow Auctions buys it. Something two steps ask for is one row with the right total. Each payment is
  still your own click, at the same price limit.
- **The step follows what you've bought.** Some in the mail: it asks for the rest. All of it: it becomes "Take 9 Rockscale
  Cod out of your mailbox", at the nearest mailbox, and goes once they're in your bags. A quest's bought materials send
  you to the mailbox too.
- **The dish doesn't change as you arrive.** Flow read new prices when the auction house opened and swapped Rockscale Cod
  for Bristle Whisker Catfish. It stays with the one it sent you for, unless another is much cheaper or a vendor has it,
  and never swaps while you stand there.
- Also: profession buy steps are on the list when professions have an arrow of their own; a Buy filter left on "Vendor
  flips" or "Resale" no longer hides what your route needs; letters you empty just before closing the mailbox are known.
- If a step that buys there ever has no row again, Flow notes it by itself on Flow Problems, by name.

## 26.52.29

- No more stutter at the auction house from bag verdicts. Each new price made Flow rebuild the list of what your route
  keeps, inside a single item's verdict: once 59 ms of a 65 ms verdict (23 Dec 22:53), three times by midnight.
  - A new price no longer forgets that list, or the potions and food sorted by tier, which now read each tooltip once a
    session.
  - The list is built again a share each frame, each source timed in `/flow perf` ("bags: the route's keep list").
    While it builds, anything on the last list or on the part built so far is kept.
  - A bag change, or a new list of route steps (a quest taken or handed in), makes it be built again.
- Nothing leaves your bags on a half-built list: a vendor sale or a post finishes the list first. If the route keeps
  the item, it stays and the log says why ("not sold, the route keeps it", "post refused: ... the route keeps it").
- Flow Auctions' Sell list waits for your bags to be decided again before it refreshes after a read, and skips the
  refresh when nothing shows. Not checked in game yet.

## 26.52.28

Fixes from the review of pull request 80. None of it is checked in game yet.

- **Flow Buffs names what's on your weapon**: "Sharpened +2 (40)" or "Instant Poison", read off the weapon's own tooltip,
  where it said "Main hand weapon enchant". Point at the row for the weapon's tooltip. In a fight, when the game won't say,
  the row stays and counts down as the buffs do. The tick is in Flow Buffs' right-click menu too; off, the weapons aren't
  asked about.
- **Shift+right-click on the minimap no longer pings it.** On WoW: Forever every click on the minimap is a ping, the right
  button's too (there is no tracking menu on it), so your group would have had a ping each time you opened Flow's menu.
  While you hold Shift, Flow takes the click itself; without Shift, the minimap is all the game's.
- **Flow Boss Drops reads one boss, not the whole dungeon.** The first pull of a run would have worked out every drop of
  every boss in the middle of the fight. Now only the boss you're fighting is read, once.
- It goes away when your fight ends and no boss encounter is running, even if the game never says the encounter ended. It
  stays if you die while your group fights on.
- **"Only what your class can use" goes by the specs ticked on Flow Dungeon Map**: tick damage and healing there and a
  drop for either is yours, not faded.

## 26.52.27

- **Weapon stones, oils and poisons in Flow Buffs** (not checked in game yet). "Show weapon enchants in that list" (off until
  you tick it, under "List my buffs and their time left") gives each weapon's stone, oil or poison a row, with the time
  left and its charges.
- **A thin ring for the minimap frame** (not checked in game yet): "Minimap frame is a thin ring", or `/flow nav frame ring`
  and `/flow nav frame full`. One line round the map, and the letters and marker arrows ride it. The full frame stays the
  default, and it needs Flow's minimap frame on.
- **Shift+right-click the minimap** (off until you tick it; not checked in game yet) for a small Flow menu: the markers,
  the frame and its style.
- **Boss drops for your class only** (off until you tick it; not checked in game yet): with Flow Boss Drops on, drops for
  your specs come first, what only another spec wants is faded, and what your class can't wear or wield is left out.
- **Flow Boss Drops comes up when you target the boss in a fight too**, in case the game sends no boss event for it. Only
  with the panel ticked on.
  (Thanks, YourBIMpossible: pull request 80: the weapon enchants, the thin ring and the minimap menu, and the boss drops for
  your class.)

## 26.52.26

- **Read a quest in Flow Quest Log** (not checked in game yet). Its whole text now stands beside the list, in Flow Quest
  Text: the title and level, what to do with your progress, everything the giver says, and the rewards (point at one for
  its tooltip). Click **Text** on a quest's row, or "Open in Flow Quest Log" on a step's card, which opens it on that
  quest's text at once. A long text scrolls.
- While it's open it follows the row you click (Flow Quest Line opens as before), and your progress updates in it, in a
  fight too. Its X, or Text again on the same quest, closes it; it stays as you left it, open or closed.
- It stands right of the log, or left where there's no room or Flow Quest Line is in the way, and moves with the log.
- For a quest you don't have (the Zones tab) the game has no text: you see what Questie says it asks, if you have
  Questie, and the text once you take the quest.

## 26.52.25

- **A modifier with nothing on it does nothing** (not checked in game yet). Shift, Ctrl, Alt or Ctrl + Shift with a
  Flow button's key, when that press was empty, used to use whatever the key itself had: a fish, for one. Now it does
  nothing, on all four buttons, with the key and with the mouse. A key that has a modifier in it (Shift + F as the
  button's own key) casts the key's spell, as you'd expect.
- **Food no longer takes the press of a buff, a cure or a res.** "I pressed Alt + F for Mark of the Wild and it ate my
  fish." A buff that's off is on the key *and* stays on its own press, so Alt + F is Mark of the Wild whatever the key
  shows. Food goes on the key, or on a press no spell calls its own. When your route's item has the key, food after a
  fight goes first and the item is back once you've eaten.
- **No food, drink, bandage or campfire while you move.** It goes from the button the moment you run and is back once
  you've stood still a second, in every form. Sharpening stones and elixirs are offered on the move as before.
- **Nothing to eat turns up under your finger**: for two seconds after you press a button, food and other things that
  get used up don't move onto it. In Travel Form, Well Fed food no longer goes ahead of a buff that's missing.
- **Button 2 no longer shows a faded buff when Buffs isn't its job.** "Self button always shows my next buff" was still
  ticked from when it was, and kept button 2 up while its right-click menu said it hides. The tick now counts only with
  the Buffs job on button 2, and the menu, Flow Settings and the diagnostics give the same answer. Your tick is kept:
  give button 2 Buffs again and your next buff is back. Picking "Hide when there's nothing to do" turns it off.
- **The diagnostics list the last 40 presses of buttons 2 to 4**: when, which press, what its icon showed, what it was
  set to use and on whom, whether you were moving, your form, and what was sent. A press with a modifier that used the
  key's own item, or food used on the run, goes on Flow Problems by itself. Which press ate each fish isn't known: the
  old records don't say.

## 26.52.24

- **WoW's bag buttons are no longer listed in Flow Problems at every load** (not checked in game yet). With the bag
  buttons folded into Flow Top Bar, seven of them were noted as "kept showing" each time, though the bar they sit in was
  out of sight. Nothing had put them back: a bag button keeps its own transparency when it is asked to change, and
  passes it on to its picture only. Flow now fades the button itself, and notes a frame only when it can really be
  seen. The seven old lines stay in the list, with the version they were last seen on, and stop counting.
- The diagnostics have a line for each WoW frame Flow Top Bar has faded: its own transparency, what is drawn, and what
  put it back last.

## 26.52.23

- The bar that shows how far Flow's auction price scan is no longer adds "(safe to walk away: what's read is kept)".

## 26.52.22

- **Open a quest in WoW's own quest log from its step card** (not checked in game yet). Hold Ctrl over "Open in Flow
  Quest Log" and it reads "Open in WoW's quest log": one Ctrl+click opens the game's log on that quest's full text (the
  press opens the log, letting go opens the quest). A very quick click can stop at the log's list: Ctrl+click again, or
  click the quest's name there. In a fight the log can't be opened for you, so Flow picks the quest and says which key
  opens it. A plain click still opens Flow Quest Log, and pointing at the link names both.
- **The step card's links stay on the card** (not checked in game yet). They stood in one row whatever their width, and
  holding Ctrl made the last one longer still, off the card's edge. They now take as many rows as they need, with room
  kept for their longest words, so nothing moves or grows as Ctrl goes down and up. Their tooltips open above the card,
  not over the links. A link past its window's edge is now noted in Flow Problems by itself.
- A step card with a very long text is no taller than your screen, so its links are always there.

## 26.52.21

- **One walk, whoever asks** (not checked in game yet). Flow weighs the walk to a step against a flight in
  several places: the arrow, the flight step, a flight's words and the diagnostics. Each worked out the walk on its
  own, and from Thunder Bluff's flight master the same trip into Stonetalon read 22m 50s in one and 6m 25s a minute
  later in another. They now all ask the same estimate, and the "walk or fly" line in the log says what kind it was
  and who asked (for example "the way out of the city isn't learned: the ways from its zone and 500 yd"). The line is
  logged again whenever the walk to the same step changes by a quarter or more.
- **No more three-times guess out of a city when the rest of the way is known.** With the way down from Thunder
  Bluff never walked, Flow counted any walk out of it as three times the straight line plus 1,500 yd, even when it
  knew the pass into the next zone. It now counts the ways it knows plus 500 yd for the lift or gate. A spot Flow
  can't place on a map, seen from inside a city, is never the bare straight line.

## 26.52.20

- **Quests beside you first, after a reload too** (not checked in game yet). At the camp in Mulgore the far hand-in was
  first when the player reloaded, and stayed first after it. The step first at logout still keeps its place in the route,
  but the steps beside you go before it, as in 26.52.17.
- **A trip you're on stays yours over a reload**: Flow keeps whether you were on your way, and a trip put off for a step you
  passed, so a reload half way doesn't turn you round. The same once a step on your way is done. Walk 100 yards away from
  the trip and it no longer counts as under way.

## 26.52.19

- **Flow Unit Frames: WoW's own frames go, and stay gone** (not checked in game yet). "When I show the unit frames for
  flow, it doesn't seem to hide the wow unit frames." Flow made them see-through once and never looked again, and an
  error in any one of Flow's frames would have stopped it before it got that far. Now a frame the game shows again is put away in the same
  moment, in a fight too, and checked every second. Which of these you ran into isn't known yet: the diagnostics
  now say it for each frame.
- **Only what Flow has a frame for goes.** Turn Flow's party, pet or target's target frame off and WoW's own stays. Combo
  points, totems, a druid's mana in a form and the pet's happiness stay too: Flow has none of its own. WoW's raid-style
  party frames now count as party frames.
- **Nothing invisible takes your clicks**: the game's party members, and the buffs on its target frame, are no longer
  clickable while they're hidden.
- The first time you turn Flow Unit Frames on, one chat line says WoW's own are hidden and where to bring them back;
  turned on in a fight, that they follow when it's over. "Hide the game's own player and target frames" is now also in
  the frames' right-click menu and in Flow Edit Mode's options window.
- What Flow Top Bar hides (the bag buttons, the XP and reputation bars) is kept away the same way.

## 26.52.18

- **Point at a buff and read what it does** (not checked in game yet). Hovering a buff or debuff in Flow Buffs, as a list
  or as icons, now shows the game's own tooltip for it: its name, what it does, its type and the time left, counting
  down, as the game's unit frames show it. The right-click hint is its last line. Before, Flow showed only the name
  and the time. If the buff runs out while you point at it, the tooltip goes to the buff that takes its place, or
  closes. In a fight the game may hide what's on you: then you get the spell's tooltip with the time left, or at least
  the name and the time.
- **Flow Unit Frames: the buffs and debuffs on your target and your party have the same tooltip**; they had none. A click
  on one still goes through to the world.
- The diagnostics' new "--- aura tooltips" says how the last tooltip was filled, in and out of a fight, why a better way
  failed, and whether something else closed it or lay over the row.

## 26.52.17

- **Quests beside you before a long way off** (not checked in game yet). "I got up here and there's at least 5 quests
  that were never told to me to do." At a camp in Mulgore the route kept a hand-in 2,000 yards away first, with the
  camp's own quests after it. Now steps within 200 yards of you go first when leaving them would mean walking back for
  them. A trip you're already on isn't turned round for something behind you: only a step on your way goes before it, and
  your trip is first again after it. A step you picked, or one you've arrived at, stays first as before.
- **A zone you tick puts its quests on the route within seconds** (not checked in game yet), also when you haven't
  quested there and aren't in it. Until now Flow didn't look through such a zone until you got there.
- **Why a quest isn't on your route** (not checked in game yet): when you open a quest Flow left off, one line says why
  and what changes it: "Defending the Dead (level 29) isn't on your route: Mulgore isn't one of your zones (/flow zones
  on Mulgore)." Once for each quest, and never for one you hid, in professions mode, on a custom route, or in a zone you
  said no to. The diagnostics keep every quest an NPC offered you that wasn't a step, with the reason.
- Smoother: the quests to pick up are gathered over several frames when there are many (one gathering could take over
  50 ms).

## 26.52.16

- **No more error when Flow tidies your walked trails while the arrow follows one** (not checked in game yet). When
  Flow joined your walked tracks into paths (it does every few hundred new points), the arrow could keep a trail that
  counted points of the old network, and the next look along it failed ("Nav.lua:32: attempt to perform arithmetic on
  local 'bx'"). Every change to a network now says so in one place, and the arrow's trail, the map's dotted way and the
  spot you last walked from are dropped with it; the arrow finds a new trail at once. A trail knows the network it was
  made on, so one replaced without a word is dropped too, and the log says which change dropped it.

## 26.52.15

- **What a vendor won't take is no longer offered to one** (not checked in game yet). Flow Seller tried to sell a
  Craftsman's Writ again and again: it stayed in your bags each time. Once something stays put twice at a vendor, Flow
  stops offering it there: it goes to the auction house when it can be posted, or is marked to drop when you need the
  room, and the reason says so. Flow Banker no longer takes such things out of your bank, and the route's bank step
  counts only what someone buys (not what's only marked to drop). The diagnostics' "--- bag sweep" lists them.
- **Quest items are matched to their quests again**: with many items to judge at once (26.52.11's bank verdicts), some
  were looked up part way through Flow's look through the quest data and found too few quests. A Blood Shard read "no
  quest Flow knows of: sell it" instead of what Mangletooth's hand-ins buy, and the Sapphire of Aku'Mai "no quest" too.
  Each now waits for a whole look of its own.

## 26.52.14

- **The game's own pin goes where the arrow leads** (not checked in game yet). By Splintertree Post the arrow said "fly
  from Splintertree Post to Thunder Bluff" and led to the flight master, but the game's pin stayed on the turn-in in
  Thunder Bluff. So the game drew its own marker and line there, and it looked like the way was to run all the way to
  Thunder Bluff. The pin now goes on the flight master (or the zeppelin tower, or the one who carries you) while the
  arrow leads there, and on the step itself once you walk straight to it.
- For the diagnostics: the log says what the arrow said, where it led and by which way, each time that changes ("arrow
  says: ..."), and why a flight the route wants isn't a step yet (waiting to settle, waiting for a later plan, or
  another step waiting to go first).

## 26.52.13

- **A finished quest is always handed in, whatever its XP** (not checked in game yet). "It says tidy up your quest log.
  5 finished quests your route doesn't show ... Why would I drop quests that are complete? We just go turn them in."
  Those five were handed in on the Eastern Kingdoms and waited for the zeppelin, already on the route, but nothing said
  so; the four to drop were other quests, not finished ones. The same look found rules that really could leave a finished
  quest out, and none of them does now: a zone you haven't picked, Battlegrounds unticked (as it is from the start), a
  rival quest or an event that's over calling it one to drop, 30 other steps being nearer (little XP pushed it further
  back), and a flight before it that you can't pay or hid.
- **The crossing says what you go there for.** The zeppelin's (or boat's) step card names them: "5 finished quests to
  hand in there: Source of Power, The Grave Knight, ...", and so does Flow Quest Log's Tidy up. What you chose yourself (a
  step you hid, your custom route, Current quests unticked) still leaves a hand-in out, and Tidy up says which it was.
- **Flow Improvements speaks up only when something needs you**, in two lines, never one: a finished quest with no way
  onto your route, with the reason; and, once your quest log is nearly full (5 slots free or fewer), "4 unfinished
  quests you could drop: Light's Justice (14 levels under you), ...".
- **The reasons to drop a quest are the real ones.** The Corrupter reads "elite, too hard to solo until level 43 (or in
  a group)", not "on its own, level 40 (you're 36)". A quest that's only too hard for now is Later while your quest log
  has room: you grow into it. A quest that only asks you to bring something to someone is never one to drop for its XP.

## 26.52.12

- **A flight step is the flight you can walk to** (not checked in game yet). By Splintertree Post with Earthen Echo
  to turn in at Thunder Bluff, the route said "Fly from Freewind Post to Thunder Bluff" and the arrow ran you through
  the Barrens toward Freewind Post, 7,400 yards away, instead of to Splintertree Post's flight master just up the
  road. Your hearthstone had just come ready, and "hearthstone to Freewind Post, then fly" was the quickest way, so the
  flight step was put where the hearthstone lands. Flow never uses your hearthstone for you, so the arrow walked there.
  Now the flight step is the one you walk to ("Fly from Splintertree Post to Thunder Bluff"), and its card says the
  hearthstone is quicker still, if you want to use it. Only when no way on foot has a flight in it is the flight after
  the hearthstone the step, with the hearthstone's icon in the arrow's place, as before.
- **The arrow never walks toward a hearthstone or a travel spell.** For any step whose quickest way starts with a cast,
  the arrow leads to the flight master (or zeppelin tower) of the quickest way that starts where you stand, and the
  cast is still offered in words. Before, it stayed on the far step and you walked.
- No setting turns this off. "Add flights to the route" (Flight paths, in the route menu or Flow Settings) only
  decides whether the flight is a step of its own. With it off, the arrow still leads to the flight master.
- If a flight step is first and the arrow leads anywhere else for 5 seconds, Flow notes it under "--- problems" and in
  the log, so it's caught without anyone having to say. The diagnostics' "--- transit" says where the arrow leads
  when the quickest way starts with a cast.

## 26.52.11

- **Bags that stay clean** (not checked in game yet). Flow keeps the best potion of each kind you can use (healing,
  mana, each elixir), a stack of it, and lets the weaker ones of that kind go once you hold a few of the best: sold, or
  posted when the auction house pays. The same for bandages (a stack of your best with you and a stack in the bank;
  Flow Banker takes the rest out to sell, and Wool goes once you make Silk) and for food and drink (a stack of the food
  that heals most and of the drink that gives most mana back; the Well Fed dish Flow picked for you is kept as before).
  Each reason names the better one: "a weaker potion of its kind: you have Greater Healing Potion (4)".
- **Quest items no quest of yours needs go.** One whose quest isn't in your log or on your route, or that no quest Flow
  knows of uses, is sold, posted, or marked to drop when vendors won't take it (Flow drops nothing itself). Something
  that begins a quest keeps one copy, and all of it goes once you've done that quest. A reagent nothing of yours uses
  (Fish Oil, Shiny Fish Scales without Alchemy) goes too.
- **Library books are a step**: "Turn in 6 library books to Owen Thadd" (Garion Wendell for the Alliance), the only
  place they go.
- Each of these is a tick in Flow Settings, Loot and selling; your own keep or sell choice still wins over all of them.
- **A blue Flow can't tell is soulbound is no longer vendored** as "not better than your gear for any role": a rare
  mailed to you by a friend was sold for a few silver. Gear that may still trade goes to the auction house when it pays.
- **Flow Auctions stops posting what came back unsold 10 times**, even at a deposit of nothing (it had posted one
  quest item 35 times): it's marked for a vendor.
- **A Waylaid Crate keeps what fills it**: Flow Seller had sold the 4 Wild Steelbloom a crate was waiting on.
- The diagnostics have a "--- bag sweep" section: the best of each kind, and Flow's verdict on every item in your bank.

## 26.52.10

- **The route plans without a hitch with many steps across the sea** (not checked in game yet). With 33 steps in the
  plan, 29 of them waiting in the Eastern Kingdoms, working out the order took up to 87 ms, a stutter you could see,
  a few times a minute. Flow keeps the walk between two places from one plan to the next, but it kept them by the
  quest's spot as it was read, and every refresh of the route reads the spots afresh: 7,314 of 7,891 walks were worked
  out again. It keeps them by the place now, so a refresh asks only the walks it hasn't seen.
- Three self-tests follow professions mode (26.52.3): a profession trainer is a Trainers step, and the professions'
  arrow choices are in the Flow menu's Professions section. A step you picked for your custom route is still never cut
  by a Route includes tick, whichever tick it's under (now checked for a skill-up step too).

## 26.52.9

- **You see Flow read prices at the auction house, and posts wait for this visit's prices** (not checked in game yet).
  "I never see the scanning progress meter ... the posting prices ... seem to be delayed as if the prices suggested for
  sale are from the last scan." The bar showed only while every auction was read, and on your visit to Orgrimmar that
  never started: the 36 look-ups of your bags (30 seconds) had no bar at all. And Flow Auctions' Sell list was filled
  3 seconds into the visit, with 2 of those 36 read, and not again until you clicked: its prices were the last visit's.
  - **The bar shows from the moment the window opens**, over Flow Auctions when it's open, else over the game's auction
    window, in two parts: green, the things in your bags you'd post (read first), then orange, the market (the rest of
    your bags, your watch list, and every auction when that's due). "Reading prices. Your bags: 3/8, then the market:
    0/28", then "Your bags: 8/8, ready to post. The market: 12/28". It fades once all is read.
  - **When Flow doesn't read again** (it did in the last 5 minutes), chat says so once: "prices read 1 min ago, not
    reading your bags again yet (next after 4 min ...)". Every auction is still read when that's due. **Read prices**
    on Flow Auctions' Sell page (or `/flow ah scan`) reads them now.
  - **Each Sell row follows its price's read**: until it's in, the row says "reading price...", shows no old price and its
    Post buttons are greyed; the moment it lands the row shows the new price and Post comes on. Once your bags' part is
    read, every row is live, without waiting for the market. Post next and your Flow key take the first live row.
  - Flow never posts its own price from before this visit's read (a price you typed, a ladder's or an experiment's
    is yours). The buy log ("--- auction house actions", `/flow buylog`) says when the read started, when your bags' part
    ended, each Sell row that moved ("post list refreshed from fresh read: Heavy Leather 1.49s each (was 2.48s)") and a
    read Flow skipped. Flow Problems notes a read whose bar wasn't on screen, and a post at a price older than the read.

## 26.52.8

- **The self-tests' own lines stay out of your log, and two tests that failed on correct results are fixed.** A test's
  made-up flight wrote "you flew to Thunder Bluff, Mulgore, not Zoram'gar Outpost" into the log the diagnostics show, and
  the tests at that reload filled all but 2 of its last 60 lines. What a test logs now leaves your log when the test ends,
  and the diagnostics show it apart. A blocked action stays in your log whoever caused it.
  - Two tests read the game wrongly: one expected Flow Seller's "you'd give up about 1s 90c" where Flow writes "1.9s", the
    other expected a dragged window's place in the corner it was dragged from, where the game keeps the nearest corner.
    Flow did both right; the tests now check the money as Flow writes it and the place the window really stands at.

## 26.52.7

- **The arrow keeps to one way for a step instead of switching between straight and a trail you've walked** (not checked in
  game yet). Flow's problems counted 124 of these flips, and the count kept growing. Three causes, each fixed:
  - The way was weighed again every second from whichever trail point was nearest, so a trail was "too long" from one spot
    and fine from the next. Now a trail taken after going straight must be clearly shorter (15% inside the limit), and once
    the way changes for a step it holds for 12 seconds.
  - A trail that turned away a few steps on was taken, then dropped a moment later. Now Flow looks a little further along a
    trail before taking it.
  - A step whose place moved (the next portal to banish, a quest giver walking their path) counted as a flip. It's a new
    start now.

## 26.52.6

- **The press audit no longer blames a Flow button for a spell another key cast.** "Button 2: it showed one thing and cast
  another" (27 times): the button showed Ferocious Bite and was set to Ferocious Bite, and Claw or Rake went off from button 1
  or your action bars while Ferocious Bite was refused (no combo points); the same with Starfire and Wrath. A plain spell
  button can only cast what it's set to, so when its picture and its spell agree, anything else that goes off is counted as
  another key's. A button whose picture and spell disagree is still caught and noted.

## 26.52.5

- **Food after a fight shows on your Rest button even when the route has something for you to use there** (not checked in
  game yet). Flow's problems counted "food was offered but no button on screen showed it" 58 times: button 4 had Rest and
  Out in the world, the route's thing to use took its key, and the food found every other press taken by a spell that lives
  there, so it was on no button at all. Now the food takes another press of that button for as long as it's wanted: the one
  whose own spell can wait best (a buff that's already on, not a cure you need now). That spell is back once you've eaten.

## 26.52.4

- **Flow Seller no longer sells the food Flow had you cook** (not checked in game yet). "Flow seller just sold my brilliant
  smallfish it told me to build for the XP bonus!?" Get my XP bonuses had you cook a Brilliant Smallfish for Well Fed, the
  Eat button offered it, and then the rule for food made for someone 20 levels below you sold it. Now what the route had
  you make or buy is kept while it's of use:
  - **The Well Fed dish Flow picked for you**, and the food Flow's buttons offer you to eat, up to 20. Its reason says so:
    "Well Fed food Flow picked for you: about +5% XP from kills for 15 min (Flow keeps 20)". More than that goes the usual way.
  - **What a step just made or bought**: a dish a cook step had you make, what a quest or your crafting plan had you buy.
    Kept while the step is on your route and for 3 hours after, until none is left in your bags.
  - **Your own "sell" still wins.** The diagnostics list everything kept this way ("route keeps").

## 26.52.3

- **Professions mode: your whole route is your professions, until you stop it** (not checked in game yet). "Go get my
  fishing up right now, where is the closest to get my next level." In the Flow menu's new **Professions** section, tick
  Fishing (or any others, or **All my professions**) and the route is only that: no quests, no class trainer, no dungeon
  run. It takes each one to 300 if you leave it on, its training included.
  - **You can see it's on:** the route turns violet, a bar under the Flow Tracker says "Professions mode: Fishing 87/150"
    (click it to stop, right-click for which ones), a line under the arrow says the same, and the Flow Router's title too.
  - **When one can't go higher, Flow says so** once in chat and on the bar: "Fishing can't go any higher yet: it's capped
    at 150 until you're level 20 (then Expert Fishing)." It stays on until you stop it.
  - **It goes where the profession needs, whatever your level**, and marks the step "(High Level Area)" when that zone is
    well above you.
  - **Buy what it needs:** a tick; off, you gather and loot the materials. Your choice for each profession in Flow
    Professions comes back when you stop.
  - **Your custom route and your usual ticks wait as they were.** Each character has its own. `/flow prof focus fishing`,
    `all`, `buy` or `off` does the same.
  - Skinning has training only so far: Flow has no plan for where to skin yet, and says so.
- **Where to fish** (not checked in game yet): the nearest water your skill can fish, by travel time. Flow knew one fishing
  spot in the whole game (Elwynn's lake), so the Horde had none. It now goes by the skill each zone's water asks for,
  remembers every place you catch something (for all your characters), and until then goes by where fishing trainers
  stand, marked as a guess, or names a zone where any water does.
- **The route tells you when you can train a profession** (not checked in game yet): Journeyman Cooking, once you can learn
  and pay for it, now goes with the **Trainers** tick, on by default. It was a profession step, off by default, so nothing
  sent you to Thunder Bluff for it. With profession steps shown on the minimap only or on an arrow of their own, it shows there.
- **Professions have a section of their own in the Flow menu**, right after Route: professions mode, then how profession
  steps fit into your usual route (the tick and its five ways, moved from Route).

## 26.52.2

- **Flow Buffs, your way: right-click a buff for its options** (not checked in game yet). "It would be nice to RMB on
  the buff bar for its options, and I should be able to select how many buffs I want etc, maybe even adjust width?"
  - **How many buffs**: 4, 8, 12, 16, 20, 32 or all (8 at first, one more than before); the rest are counted in "+N more".
  - **Look**: the list as before (icon, name, time left and a bar), or **icons in rows** with the time under each, and
    **Icons per row** (4 to 16) for how wide it is. **List width**: narrow, normal or wide. **Icon size**: 16 to 40.
  - **Grow**: up, down, left, right, or by where it stands; the same choice as Flow Edit Mode's.
  - **Debuffs**: off (as before), mixed in with your buffs, or apart after them, each with a red edge, and **how many
    debuffs**.
  - **Sort by time left** (as before), or untick it for the order the game gives.
  - **Show Flow Buffs**, **Move in Flow Edit Mode** and **Open Flow Settings for Flow Buffs**.
  - Every change shows at once, in a fight too (Flow Buffs is a plain frame the game doesn't lock), and is kept for all
    your characters, as its place is. Hover a buff for its name and time left.
  - **The same options are in Flow Settings**, On their windows, Flow Buffs, each choice a row of buttons. Any window's
    menu can stand there the same way now (one setting, shown in both places).
  - Only the buffs themselves take the mouse; clicks between and beside them still reach the world.

## 26.52.1

- **A button's words stay inside the button, in every Flow window** (not checked in game yet). "The situation select
  button text goes past the boundaries of the button": Flow Buttons' View picker read "Travel Form, out of a fight
  (now)" on a button too narrow for it, so the words ran out of both ends and over "View".
  - **Flow Buttons' View picker is as wide as its words**, its right edge on the window's, with "View" left of it and a
    gap between them.
  - **Every button with words in a Flow window fits them**: a step smaller when that's enough, otherwise cut with
    "..." and shown whole when you point at the button (under its own tip).
  - Flow Buttons' hint at the top wraps onto a second line instead of being cut off.
  - Words running past a button's edges, or a label running into a button beside it, go on Flow Problems by
    themselves, with the window's name; the diagnostics count the buttons fitted.

## 26.51.47

- **Flow windows open and work in a fight** (not checked in game yet). "I'm ... trying to open these different flow
  windows while I'm just running, but I'm being attacked and I can't open them because I'm in combat." Flow's windows
  are plain frames, which the game lets open, move and change in a fight; only its secure side (what a button casts,
  a key binding, a macro, a button moved, shown or hidden, some of the game's own settings) is locked then.
  - **Flow Settings, Flow Buttons and Flow Edit Mode open in a fight**, and so do their rows in the Flow menu's Windows
    (no longer greyed); Flow Setup's and Flow Settings Import's Apply and `/flow tidy` work in one too. Every tick,
    pick and choice is saved at once.
  - **What the game locks waits for the end of the fight, and the window says so** in one line ("Saved. Key and button
    changes apply after this fight."), instead of refusing: a new key for a button, how many buttons and where they go,
    a button's jobs and spells, the self button turned on, a game setting from Flow's suggestions or Flow Setup,
    nameplates (`/flow quest plates`), chat timestamps, advanced combat logging, a new spell put on your bar or given a key.
  - **Every right-click menu opens in a fight**, the buttons' too ("Flow's menus open in a fight" is on at first now;
    untick it in Flow Settings, On your screen, for no menus in a fight).
  - **Flow Buttons and Flow Edit Mode stay open when a fight starts** (they closed before): your buttons stop being
    draggable for the fight and come back up for editing when it ends. In Flow Edit Mode the cooldowns, buffs, meters,
    tracker and Flow's other plain frames move in a fight too.
  - **Windows move in a fight**: Ctrl-drag any Flow window, the Flow Tracker, the advice button, the map button and
    Flow Auctions, fight or not.
  - **Still not in a fight, because the game or your keyboard says so:** dragging Flow's buttons (secure), the arrow and
    the frames that take the mouse only while Ctrl is held (Ctrl casts in a fight; they'd catch clicks meant for the
    world), hover-to-bind (`/flow bind`: it holds every key you press), the game's own windows opened from Flow Top Bar,
    talents, gear sets, bag swaps, crafting, and windows Flow opens by itself (they wait, so nothing pops up mid-fight).
  - A dropped quest (Flow Quest Log's review) can be dropped in a fight. `/flow screen fix` puts Flow's plain frames back
    at once in a fight; only its buttons wait.
## 26.51.46

- **An escort with a caravan learns what attacks it, as other escorts do** (found by the duplication audit; not
  checked in game). Flow keeps what attacked an escort, so it can wait until you're strong enough, but it found your
  escorts by the objective's first word, and a caravan's ("Caravan safely delivered") has none. It now asks the
  quest's own data too, as the record of walking quest givers already did, and reads your log with the same reader as
  the rest of Flow (which also knows the older quest log).
- **A new rank on your action bars is your best one.** When you learn a rank, the bar slots with an older one get the
  new spell; on Forever a spell's name can stand for a lower rank, and that is the one they got. It now takes the
  best rank in your spellbook.
- **The diagnostics say what shape the game gives your map position in** (the "api" section). Parts of Flow read it two
  ways; this tells which is right before anything is changed, and a shape that would break the route goes on the
  problems list by itself.

## 26.51.45

- **The profession reminder card and Flow Improvements agree on your next tier** (found by the duplication audit; not
  checked in game). The card had a rule of its own, so it said "Train the next Cooking tier" at Cooking 200, where
  Artisan Cooking comes from a quest at 225. It now asks the same rule as Flow Improvements and the route: what the
  trainer told Flow when you last stood there, else the usual numbers, and a book or a quest where the tier comes from
  one ("Learn Expert Cooking from its book"). A trainer's tier says its price: "Train the next Skinning tier (58/75, 5s)".
- **First Aid's window is no longer read as Cooking.** Flow's craft panel under the window and Flow Batch asked the game
  for the "base profession" when the window's own name was slow to come, and that answered Cooking with First Aid open.
  Every part of Flow now reads which profession is open the one way.
- **A trainer that gives only a number for the skill a tier needs** is read right (it read as asking for nothing).
- **Your bank is counted the one way everywhere**: Well Fed food, the boons' notes in the diagnostics and a quest's
  item fetched from the bank now count what the game says the bank holds, as the rest of Flow does, not only what
  Flow Banker last saw there.
- **The key no longer opens a cooking fire or forge for a recipe Flow only half read**, which Flow Batch counted as
  nothing to make.

## 26.51.44

- **A quest you're on keeps the number it asks for, not every one you carry** (not checked in game yet). "All 8
  Bloodbelly Fish are kept where the quest needs 2, and 6 Greater Mystic Essence where 3 are needed." Your bags now
  keep what the quests in your log ask for (all of them together) plus what your planned crafts need, and the rest
  goes by the usual rules: the auction house or a vendor, with the reason "more than your quests need (2 kept, for
  your quest: ...)". It works on part of a stack too: Flow Seller splits the spare ones off into an empty slot and
  sells those, and Flow Auctions posts only the spare ones. A quest coming up that wants it as well, or one that
  doesn't say how many, still keeps all of it.
- **Flow Seller weighs the auction house with the cut your sale letters show** (about 15%), as the rest of Flow has
  since 0.35.524. It assumed 5%, so with nearly full bags it kept things for the auction house that pay a vendor
  nearly as well, and its "make room" offer said you'd give up more than you would. A loot roll's "then the auction
  house" goes by the same cut. (Found by the duplication audit.)
- **Flow's self-tests no longer write into your post log.** Since 13 Dec each reload added "Linen Cloth x20 at 15c"
  and "Bent Spoon x1 at 2g" to `/flow posts`. The pairs already saved are taken out once (only pairs exactly as the
  tests made them, a few seconds apart and unsold); a real post of either stays.

## 26.51.43

- **Eleven Flow windows are put back after the screen changes size, as the others already were** (found by the
  duplication audit; not seen in game): Flow Crafting Plan, Flow Deaths, Flow Auctions, Flow Banker, Flow Prices,
  Flow Meters, Flow Dungeon Map, Flow Dungeon Quests, Flow Quest Line, Flow Quest Log and the advice list. Each kept
  the place you dragged it to, but the put-back after a change of window size or UI scale couldn't read it, so they
  stayed wherever the change left them. A window that can't be put back now goes on Flow's problems list by itself.

## 26.51.42

- **Three places no longer test a value the game hides** (found by the duplication audit; not seen in game). In a
  fight Forever can hide some values from add-ons, and testing one is an error:
  - the Favor a Waylaid Crate's worth is read from, and the quests-ahead reckoning of your XP, handed a hidden value
    straight back to the code that then tested it;
  - the easy key's buttons read "is your target dead, is it a friend" as yes whenever the game hid the answer;
  - an item's cooldown (a potion, a lure, a bandage) was summed as the game gave it, so its sweep and timer could
    error in a fight. A hidden item cooldown is now drawn by the game's own sweep, as a spell's already was.

## 26.51.41

- **Buying at the auction house: one press does the next step, and nothing is bought twice** (not checked in game
  yet). "It keeps saying that there's 5 things to buy ... I click it again, it says quoting, and then it comes back
  and doesn't really have anything figured out ... sometimes it yells at me and says it can't do this while it's
  scanning ... after I buy things on the buy window, it doesn't update ... I don't know if I'm overbuying."
  - **What you bought comes off the list at once.** It comes by mail, and a quest counts only your bags, so "Buy 2
    Bloodbelly Fish" stayed after you'd bought them, and the next press could buy 2 more. Now a buy step counts what
    you bought and is on its way by mail, what's in your mailbox and (for a quest) your bank. The step and the Buy row
    go as soon as you have enough; a step that needs 2 when you hold 1 asks for 1.
  - **It can't buy past what a step needs.** Every press counts again; if you have enough by then, it says "You
    already have 2 of 2 Bloodbelly Fish (2 bought, on its way by mail): not buying more." and pays nothing.
  - **A press is never refused because Flow is reading prices.** Your press's look-up goes first in line, ahead of the
    look-ups of your bags and the whole list, instead of "Flow is still reading prices; try again in a moment". While a
    purchase is under way (a price asked, a price to pay), Flow's other look-ups wait for it, so they can't spoil the
    game's price.
  - **The button says what the next press does**: Buy (look it up), Buy 2 (ask the game the price of 2), Pay 7s 12c,
    and "Looking up...", "Getting price...", "Paying..." while the game works. What can't be done now is greyed, and
    pointing at it says why (the auction house is shut, the game is busy, another purchase is being finished). An item
    found listed over Flow's limit shows "Too dear" with the price for a few minutes, instead of being looked up again at
    every press.
- **Flow keeps a log of what it did at the auction house to buy something**, so a report like this one can be read
  from the diagnostics without you having to tell it: each press and what it did (or why it was refused), each
  look-up with how many were listed, the cheapest and how long the answer took, each price asked and paid, what the
  game said, the route's buy list before and after, and how long the look-ups of your bags and the whole list took.
  The last three sessions, per character: `/flow buylog`, and "--- auction house actions" in the diagnostics.
- **Odd patterns go on Flow's problems list by themselves**: the same item looked up three times in five minutes with
  nothing bought, a buy row still shown after its need is met, the look-ups of your bags taking over 90 seconds or the
  whole list over 150, a look-up or a price with no answer, and an error from the game right after a buy press.

## 26.51.40

- No change you'll see: the class rotations build their priority lists with one shared helper (each class file had a copy).

## 26.51.39

- No change you'll see: Flow Auctions, Flow Trader and the bag verdicts read the auction house's cut through one
  reader (each had a copy), and a few auction files share the money text and item number helpers.

## 26.51.38

- No change you'll see: one maker for the plain buttons in seven panels, and one hover tip for Flow Buttons and its
  situations page.

## 26.51.37

- No change you'll see: the profession colour tables (a skill-up's chance, crafts left, colour words), the crafting
  partners of each gathering profession and the advice's "where your profession should be" curve are each kept once.

## 26.51.36

- No change you'll see: the walking quest giver files share their time of day, NPC number and "which quest was
  just accepted" helpers instead of each keeping a copy.

## 26.51.35

- No change you'll see: one reader of the unit a tooltip is about (it had five copies) and one way of comparing
  dungeon names (it had six).

## 26.51.34

- No change you'll see: one straight-line distance for the 17 route and map files that each had their own copy.

## 26.51.33

- No change you'll see: the self-tests share one helper for standing a value in while a test runs (it had been
  copied into 60 test files), about 350 lines less.

## 26.51.32

- **Fewer hitches: the route's look at your professions is spread out.** Each time the route gathers its steps (a
  minute after the last, or after a change: a skill point, a bag change), the plan for raising your professions
  was worked out in one frame: 55 ms at worst with Cooking and First Aid together. It now takes a frame for each
  profession. `/flow perf` also says which lookups a profession spent its time on (the places of the NPCs that
  drop its materials, the sellers, the gathering nodes, the crafts worked out), so if one profession is still slow,
  the next diagnostics say why.
- **Fewer hitches: "Get my XP bonuses" no longer goes through every price Flow knows each minute.** To find Well
  Fed food to buy, it asked the game whether each of some 7,800 items with a price was food, once a minute
  (55 ms at worst). An item's kind never changes, so each item is now asked about once a session.

## 26.51.31

- **Fewer hitches: the route works out less each time it's put in order.** Ordering your steps asks how far it is
  between pairs of steps, 400 to 1,700 times a plan, and a plan came every few seconds while you moved about
  (41 to 66 ms each, 50 ms and more in 25 sessions). For two steps on different maps that meant working out the
  walk through the ways between them every time, though the answer hadn't changed. Now each such walk is kept
  until one of its two steps moves or Flow learns a new way between maps. The order is the same.
- `/flow perf` now says what the distances cost a plan, under "route: order steps": in all, the walks between
  maps, the flights, casts and rides, and your own trips; and how many walks between maps were kept rather than
  worked out again. If the route still stutters, the next diagnostics say which kind of distance it is.

## 26.51.30

- **Fewer hitches: the world map's walked paths no longer stall the game when they're drawn.** With "Paths you've
  walked" ticked, opening the map (most of all the whole of Kalimdor or the Eastern Kingdoms) took 200 ms and more
  five times in one evening, and 100 ms and more eleven times. Two things made it slow:
  - putting the paths in order of how often you walked them, which happens after every walk. It's now a plain
    sort of numbers, in the same order, several times quicker;
  - placing up to 6,000 lines in one frame. The paths now come up over a few frames, at most 6 ms in each, and a
    redraw while you walk with the map open leaves alone every line that hasn't moved.

  What's drawn is the same.

## 26.51.29

- **Fewer hitches: no 50 ms stall from the arrow after a reload.** The first time Flow looked at your walked trails
  after each reload or login, it went through all of a continent's points (some 5,700 on Kalimdor) to thin out
  straight runs, in one frame, and took out one point or none. Flow's own timing caught it as the arrow's
  "the way: the rest" part, 52 to 60 ms, and the arrow had a hitch like it in 55 sessions. Now only the tidy
  thins the trails: it runs after login when you've walked since the last one, and spreads itself over frames as
  it always has. The look itself also makes no text any more (5,700 bits of it at each reload). The arrow leads the
  same way as before.

## 26.51.28

- **A craft whose materials are in your bank takes you to the bank first** (not checked in game yet). The route's first
  step was "Cook 1 Brilliant Smallfish (Well Fed ...)", and the fish was in the bank: Flow counted it as yours but
  nothing took it out, so you'd have reached the fire empty-handed. Now any craft step on the route whose materials
  lie partly or wholly in your bank (the XP-bonus cook, and any other craft that doesn't already plan its own bank
  visit) gets a step before it: "Bank: take out 1 Raw Brilliant Smallfish (for Brilliant Smallfish)". The craft waits
  for it, Flow Banker's Take out does it in one click, and "Not here: use another" works on it as on any bank step.
  With no bank known, both are locked and say why.
- **"Can make" says where the materials are**: "You can make 1 (the Raw Brilliant Smallfish is in your bank): take it
  out at the bank first, the step before this one." A step never says you can make it while the bank comes first.
- **Well Fed food only when the trip is worth it**: one dish of +5% XP for 15 minutes is worth about 45 seconds of
  XP, so the cook (or buy) step may now take you at most about 315 yards out of your way a dish (the bank visit for it
  included). It's on your route when a fire (and the bank) is on your way, or a campfire where you stand; otherwise
  it waits, listed under "Skipped as too far out of the way", instead of sending you across the map first.
- Going to the bank before a craft you were heading for doesn't count as the route turning away from it.

## 26.51.27

- **One cheap listing no longer sends a material to a vendor** (not checked in game yet). "Flow just sold Wild Steel
  Bloom and Heavy Leather, and I figured those would be better to sell in the auction house." It did, on one listing
  five hours old: Heavy Leather's cheapest was a single unit at 50c among 1,439 listed (the rest from about 4.45s;
  a vendor pays 1.50s, and Flow had sold 90 of yours for 2.23s each), and Wild Steelbloom's was 50c, the vendor's own
  price (Flow had sold 25 of yours for 69c each). Now, when the cheapest listing doesn't beat a vendor:
  - a cheapest that is only a few odd units doesn't count: the price past them does, and Flow Auctions asks just under
    that price, never under the odd ones;
  - if the price is old (over an hour) or Flow can't tell how deep it is, and you sold that material for more than a
    vendor pays in the last 30 days, it's **kept for the auction house**. Flow Auctions lists it under "no price yet"
    and looks it up before posting, then decides on the fresh price;
  - a fresh price, a market that really fell, still sends it to a vendor, and so does a material you've never sold for
    more than a vendor pays.
  - Flow Seller follows the same rule for any crafting material it would sell, unless you chose to sell it yourself.
  - The bag tooltip and `/flow inventory` say what Flow went by: the cheapest and its age, how many were listed at
    it, the price past it, what you sold it for, and how many go an hour.

## 26.51.26

- **Caravans and other quest givers who walk a road: Flow says only what it saw** (not checked in game yet). "I was
  waiting at the same spawn point ... they did not respawn at the start point ... they came back by going the other
  way, and then I could accept the quest." The step used to say the giver offers it "once they've walked back there
  and reset (they disappear and come back)": a guess, and wrong for the Desolace caravan. That's gone. Now Flow keeps
  every time you point at, target, see the nameplate of, talk to or take a quest from a giver who walks a road: when,
  where, moving or standing, and which way they were heading. From that the step says, for example:
  - "Cork Gizelton offers it at 66.6, 37.4, heading south: seen once, last at 21:00."
  - "Heading west they had nothing on offer (20:48): wait for them to come back heading south."
  - "Last seen passing there at 22:05 heading west; they came back the other way 14 min later last time: look for
    them about 22:19."
  When little is known: "Cork Gizelton walks a road; wait where they offered it before (66.6, 37.4)." Seen several
  times, it gives the quickest time and how many it's from. That time and the way they offer it are shared with
  `/flow places share` (the clock times aren't).
- **A failed escort says why, when Flow can tell**: one of the people you escorted died (in sight), its time ran
  out, you had died, or none of them was in sight; else that the game didn't say. With what attacked it, and where
  its giver offers it again when they next come by (the step goes there).
- The caravan's "lap" (Flow's guess of how long it takes to come round to one end) is now the quickest seen, not the
  last: seeing it at 17:12 and again at 20:45 made "a lap of 213 min" of an evening you were elsewhere. Once Flow has
  seen how long they take to come back by, the step says that instead.

## 26.51.25

- **A walk to another zone goes through the ways between maps you've crossed, however many maps lie between** (not
  checked in game yet). "It's telling me to go cook one Brilliant Smallfish at Thunder Bluff ... it's showing me a
  route like I should run, through the mountains. I can't do that." From Desolace, Mulgore is three maps away on foot
  (Stonetalon Mountains, then the Barrens), but Flow only looked one map in between, found no way, and counted the
  walk as the straight line over the mountains: 1,208 yd, about two minutes, so walking beat the hearthstone and a
  flight. Now the ways you've crossed form one network and the walk is its shortest way through it, about 8,300 yd
  here, so Flow tells you to use your hearthstone to Freewind Post and fly to Thunder Bluff.
  - One measure for every part of Flow that weighs a walk: the arrow, walking against a flight, ride or cast, the
    hearthstone, the druids' flight out of Moonglade, the route's order, and, when Flow weighs a flight for your
    next step, the walk to the flight master and on from where you land.
  - When you do walk, the arrow points at the next way between maps (into Stonetalon), not over the mountains.
  - Two zones Flow has seen you walk out of, but never joined by any way you've crossed, count as the long way
    round, never the straight line; the arrow's panel says Flow knows no way on foot between them yet. A zone you've
    never walked out of still counts the straight line, as before.
  - A step saved with only its world spot (cooking fires found before fires kept their map) is placed on its zone's
    map by that spot, so its walk is weighed too.
  - The diagnostics' "--- transit" says which way on foot: "on foot: via Stonetalon Mountains, The Barrens into
    Mulgore, 8274 yd", or "no known way on foot from Desolace to Mulgore".

## 26.51.24

- Self-test: the Flow Top Bar location test no longer reads your own bar (with the Coordinates item on it, the
  location rightly leaves the coordinates out).

## 26.51.23

- The two self-tests that failed on 26.51.21 are fixed; the game was never affected.
  - "Keep click-cast macros up to date" now says why it stays in Flow Settings: it works on the game's own macros
    and Click Casting, not on one Flow window.
  - The rest test failed because the character was dead when the tests ran. A dead character rightly gets no drink;
    the test now stands in for Flow's own "dead or a ghost" check, so it no longer depends on the character's state.

## 26.51.22

- **The click-casting card lists the mouse buttons as they sit on the mouse**: left, middle, right, then the side
  buttons (it was left, right, middle). "The middle should be in between the left and right mouse buttons." Hold
  Shift, Ctrl or Alt over a unit frame and the card reads LMB, MMB, RMB, MB4, MB5; a mouse with more buttons gets
  its extra ones after those (MB6, MB7...), where before they weren't shown at all. `/flow clicks` lists the same
  way: the plain clicks first, then each set of keys, the buttons in that order within each.

## 26.51.21

- **Your picked zones say when they're done for now** (not checked in game yet). "flow keeps saying finishing your 9
  zones first, then the next zone.... can we have it clear these as we clear the zones?" With "Finish the selected
  zones first" on, the Flow Tracker now names the zones you're really working, the busiest first: "Finishing
  Desolace, Thousand Needles, The Barrens and 1 more first". A picked zone with nothing at your level left (no step
  you can do now, no quest to pick up there for your level) is **done for now**: it drops off that line, and a city
  with no step of yours is done from the start. Your tick stays: the zone comes back by itself when there's a quest
  there for your level again (you level into its quests, or a quest sends you back).
- The Zones list (Flow Router, Route, Zones; `/flow zones`) marks each done one, "Ashenvale 18-30: done for now, 12
  above your level", after the zones you're working; `/flow zones` also says which zones the route is finishing.
- When every zone you picked is done, the Tracker says so and names the next suggested zone: "Your picked zones are
  done: next, Feralas".
- Nothing on the route moves when a zone turns done (a done zone had no step at your level holding you there), so
  the step you're heading to stays first; the zone of that step is never counted done.

## 26.51.20

- **Flow keeps your click-cast macros up to date by itself** (not checked in game yet). "Can we have Flow keep my
  click cast spells up-to-date and the latest at all times?" A spell in the game's Click Casting keeps the rank it
  was given, and Flow can't read or change those bindings. A macro that casts a spell by its name always casts your
  best rank, so Flow now makes one per spell and keeps it right:
  - One character macro for each of your heals, cures, buffs you give others (Mark of the Wild, Thorns, Fortitude,
    Arcane Intellect, the Blessings: whatever your class gives others) and your resurrection: "F Thorns", cast on
    whoever your mouse is over, else your target, else you.
  - Made out of a fight, after login, when you learn a spell, and after a fight that was in the way. A macro that's
    already right is never written again; one you delete stays deleted (`/flow clicks macros` brings it back).
  - A character has few macros of its own (18). When there isn't room, heals come first, then cures, then buffs,
    and Flow names what didn't fit.
  - Each new one is told once in chat. **Drag each onto its click in Key Bindings > Click Casting, once**; from
    then on it casts your best rank, also after you learn the next one.
  - When a lower rank goes off that wasn't a Flow press, Flow says once which macro to bind instead: "Thorns went off
    at Rank 3 (you know Rank 4). From a click binding? Bind 'F Thorns' in Click Casting instead". The note in Flow
    Problems names the macro too.
  - Turn it off in Flow Settings, In a group: "Keep click-cast macros up to date". `/flow clicks` and the diagnostics
    list each macro, whether it's up to date, and the room left.

## 26.51.19

- **"Add to my custom route" everywhere, and hold Ctrl to start over** (not checked in game yet). "Every where we
  have the 'add to my custom route' we should make say that by default and if the user holds ctrl then it switches
  to 'set as custom route'."
  - Every place that adds to your custom route now says "Add to my custom route" and does the same thing: it adds
    beside what's on your custom route, or starts one if you have none. That's a step's right-click menu (on the map,
    in the Flow Router and in the Flow Tracker), the link at the bottom of a step's card, a link in Flow Improvements,
    "Add this dungeon to my custom route" in a dungeon's menu, "Add its quest line to my custom route (not as next)"
    and Flow Quest Line's "Add what's left to my custom route".
  - Hold Ctrl and each one reads "Set as my custom route (clears it first)" while you hold it, in an open menu too:
    your custom route (and a step you put first) is cleared, then what you clicked is all of it. Each tooltip says
    both.
  - Ctrl+click on a step's ^ in the Flow Router does the same. Before, it added the step's quest line beside your
    custom route's other lines, so on a custom route it didn't clear anything. A plain click on the ^ still only puts
    the step first.
- **Later: hide for 2 levels** (not checked in game yet). Beside "Later: hide for 30 minutes" in every step menu: the
  step leaves the route and comes back by itself when you reach that level, with no `/reload`. "Show hidden steps"
  in the Flow Router and `/flow nav hidden` say "back at level 37". Steps you hid before are kept as they were.

## 26.51.18

- **The press audit no longer gives one button's cast to another's press** (not checked in game yet). "button 2:
  it showed one thing and cast another", x22: Ferocious Bite on button 2 was refused (no combo points), then a
  press of button 1 or 3 sent Claw, Rake or Rejuvenation, and the audit put that cast down to button 2. A press of
  any of Flow's four buttons now settles the one before it first, so Flow Problems only counts a real mismatch.
- **A lower spell rank says which press it came from.** "Thorns: a lower rank went off: Rank 3, you know Rank 4"
  now says "a Flow press: button 4's Alt", or that it wasn't Flow's (a spell on your action bars or a click
  binding keeps the rank it was put there with). Before, every press of Flow's own buttons counted as "not a Flow
  press". The diagnostics now carry the spell ranks list too.
- The pull's press check marks a move seen only in pulls of an older Flow as "(an older Flow)" and says how many
  are this version's, so a fixed move doesn't read as still there.
- A self-test from 26.51.17 failed by itself ("invalid key to 'next'"): fixed. The game was never affected.

## 26.51.17

- **A press you give a spell holds in every situation of its form, and a spell stays on one key** (not checked in
  game yet). "Faerie Fire shows both for Alt and Control ... on the opening it's for Control, but then when I'm in
  battle it switches to Alt."
  - A spell you put on a press in Flow Buttons for one situation (say Cat Form, in a fight) now holds in that form's
    others too: out of a fight, and hidden (Prowl) in a fight or out. Another form (Bear Form) keeps its own. Where
    you chose something else for that press yourself, yours there wins; "Flow's default" chosen there keeps Flow's.
    Button 1's key keeps to its own situation (hidden, it opens with Ravage). Flow Buttons says where a choice comes
    from: "Yours: Faerie Fire (from Cat Form, in a fight)".
  - When a spell of yours takes the press Flow had another on, that one goes to the press Flow had yours on (a swap),
    the same every fight: Dash, which Flow had on Alt, goes to Ctrl when Faerie Fire takes Alt. It used to go to
    whatever press was left (button 1's Ctrl one fight, button 2's Ctrl + Shift the next), and Ravage, the opener,
    sometimes took Ctrl in a fight. An opener now never takes a press of its own.
  - **One time, for one layout asked for:** a character whose button 1 Alt was given Faerie Fire for Cat Form now has
    Feral Charge on button 1's Ctrl and Dash on its Ctrl + Shift in Cat Form (all its situations), unless that press
    already had a choice of theirs. They're your choices in Flow Buttons: change them there like any other.
  - The diagnostics' "--- pull" ends with a line saying whether any spell sat on two presses of one button or one of
    Flow's moved between the pulls of one form, and each one found goes into Flow Problems (kind "press").
## 26.51.16

- **Every Flow tab on the game's windows has an icon.** Flow Professions and Flow Batch on the profession window
  and Flow Talents on the talent window show the same icon as their own title bar; Flow Key Bindings on the
  spellbook shows a key, and Flow Improvements on the character window Flow's logo, as on the ! button. Flow Batch's
  tab now stands beside Flow Professions', so the wider tab doesn't run into it. A tab whose picture the game
  lacks shows Flow's logo, never an empty square.

## 26.51.15

- **Flow Top Bar: the XP item has a picture.** Its star wasn't one of the game's pictures, so the slot stood
  empty; it shows a golden glow now (a book where that's missing too), and any item whose picture the game lacks
  shows a question mark instead of nothing.
- **The XP and reputation strips are 2 pixels taller, and the reputation strip's marks show as plainly as the
  XP strip's.** Each strip lies on a dim track of its own colour, so its marks (every 5% on XP, every 10% on
  reputation) read all along it, not only over the filled part.
- **Hovering the strips: Experience and your faction each under their own gold heading.** One tooltip, the XP
  numbers under "Experience", a blank line, then the standing under "Reputation: <faction>"; with no faction
  watched, only the first.

## 26.51.14

- Self-test: Flow Meters keeps each row's name as Flow wrote it, and the "Taking part" test reads that instead of the
  row's text, which the game hands back hidden once a real player's name has been on it.

## 26.51.13

- **Waylaid Crates: a Merchant's Favor recipe two steps away is no longer counted in the Favor you want.** With your
  profession's cap at 225, a recipe that asks for 300 needs the next tier and then its last point; recipes up to
  299 still count. Fewer crates are kept for Favor you couldn't spend yet.
- Self-tests: 12 that failed on 26.51.11 are fixed. The tests no longer read your own gear, talks, nameplates or saved
  givers; the auction rule's 48-hour case uses numbers that show it; floating-point offsets are compared with a
  tolerance. The tick "Fill every Waylaid Crate ..." now says why it stays in Flow Settings (it changes every bag).
  A test no longer reads a meter row's name the game may hide (taint.log, 12/20 17:59).

## 26.51.12

- **Flow Top Bar: hide the game's XP and reputation bars from the XP and reputation items, and marks on the strips
  to judge how far along you are** (not checked in game yet). "Just like we have the ability to hide the bag bar,
  can we also hide the experience and reputation bar? ... It would be nice if it showed the segments."
  - **Click the XP or the reputation item** (or right-click it): "Hide the game's XP and reputation bars" is now in
    its own menu, as "Hide the game's bag bar" is in the bags item's. While the XP or reputation item is on the bar,
    the game's own bars down below go see-through and can't be clicked; you no longer need the thin strips on for
    it. Untick it, or take both items and the strips off the bar, and they come back as they were.
  - Flow now also hides the newer game's XP bar holders, where your client may keep the bars (the diagnostics'
    "xp bars:" line says which this game has).
  - **The XP strip has a mark every 5%, like the game's bar; the reputation strip one every 10%.** The marks are
    dark over the filled part and faint over the rest. Hover the strips: "Each mark: 5% of a level". The XP item's
    tooltip still gives the exact percentage.

## 26.51.11

- **Flow Look: its key now targets a mob by its whole name, and `/flow look` opens a set-up window that makes the
  macro and puts your key on it** (not checked in game yet). "It would not target and cast automatically ... I had to
  go and target, and then as soon as I clicked target, hitting that F12 button ... automatically then did cast."
  The diagnostics showed why. "shadowstalker" was typed, the mob is "Hatefury Shadowstalker", and the game's
  `/target shadowstalker` targeted nothing in 21 presses with one in view. Flow Look matches part of a name, but the
  game's /target didn't find the mob from that part.
  - **Flow writes the whole name into the macro.** The first time Flow sees a mob whose name holds what you typed
    (on its nameplate, the minimap's rare mark or your target), it remembers the whole name for this character. Out
    of a fight, the macro then gets `/targetexact Hatefury Shadowstalker`. This works whether or not you use the new
    window.
  - **The Flow Look window** (`/flow look`, "Set up its macro and key" in its button's right-click menu, or Flow Top
    Bar's Look item) has:
    - **the mob:** type it, or click Pick... for your step's mob, your target, the whole names Flow has seen, or a
      name you looked for before. A line says which names go into the macro, and which are still only part of a name.
    - **the spell:** Flow picks (your quick tag spell for the form you're in), or one you choose.
    - **the key:** type it or press it.
    - **two steps, each with a tick or a cross:** 1. the macro "Flow Look" (this character's) has these lines: Make it,
      Update, or Overwrite when a macro of that name holds other lines. 2. your key runs the macro: Bind puts it there
      in the game's own key bindings and saves them, and says what the key did before.
  - **The macro the player asked for:** `#showtooltip`, `/cleartarget [dead][help]`, one `/targetexact` for each mob
    (the first choice wins when both are in reach), then `/cast [harm,nodead] <spell>`. Its lines are the same
    whatever you have targeted, so spamming the key works the same in a fight. Flow changes them only between fights,
    and only when the mob or the spell changes (a new step's mob, for one). A spell whose name ends in brackets
    gets `()` so the game casts it. It stays under 255 characters, leaving out the last choices if it must.
  - **Your key is no longer put over a macro of yours.** Once it's set up, Flow binds the key for real instead of
    laying its own binding over it ("if I had a macro, it wouldn't take that").
  - **Someone else's mob:** a macro can't tell a mob another player tagged, and the window says so. When your target
    is one Flow Look looks for and it's already tagged, a line on screen and a short sound say so, once per mob.
  - **Flow Top Bar: a Look item** (right-click the bar to add it). It shows an eye that's shut when Flow Look looks for
    nothing, and while it looks, who it looks for and the key ("Hatefury Shadowstalker · F12"). A click opens the
    Flow Look window; its right-click has "Set up Flow Look...", "Stop looking" and "The mob your step names".
  - The diagnostics now say: whether this client has `/targetexact`, the set-up (macro there, whose, the key and
    what it runs), the whole names learned, and on each press whether the macro was up to date and whether
    `/targetexact` swapped to another mob of the same name.

## 26.51.10

- **Waylaid Crates: sell them empty, unless you'd use what a hand-in pays, and the reason in numbers** (not checked in
  game yet). "We have these waylaid crates that keep coming in ... Should we be turning those in?" A hand-in pays
  Merchant's Favor and a little silver, and Favor never turns back into gold; a crate you haven't filled sells at the
  auction house. So Flow now weighs each crate:
  - What it fetches empty (Flow Auctions' one rule: the price Flow would ask, after the house's cut), against what
    filling it costs: its cheapest list of materials, valued at what they'd fetch, less the silver a hand-in pays. That
    gives a price for each Favor.
  - A quest that wants crates delivered ("You're Hired!") takes the cheapest crates to fill, only as many as it still
    wants. Then the Favor you'd spend: the cheapest Favor first, until it's covered. Every other crate is sold empty
    when it fetches something, or kept when it's worth nothing empty.
  - The Favor you want is worked out, never asked: the recipes a Merchant's Favor vendor sells for your professions,
    up to the next tier above your skill, that you don't know yet, less the Favor you hold. Flow reads a vendor's list
    when you open it; until then it wants none, and the diagnostics say so.
  - What a hand-in pays is learned at your first hand-in (the quest window's reward), and what filling a crate makes
    from your bags. Nothing about crates is written into Flow by hand. Until a hand-in is learned the reason says it
    isn't known yet.
  - The reason shows in the crate's tooltip, in the Flow Seller block (hold Ctrl), in Flow Improvements and on its row
    in Flow Auctions' Sell list ("Why it's listed: ...").
  - Collectors who fill every crate anyway: Flow Settings, Loot and selling, "Fill every Waylaid Crate you have spare
    materials for" keeps the old way.
- **Things Flow keeps that the auction house pays well for** (not checked in game yet): a line in Flow Improvements
  when food, a potion or something vendors won't buy would fetch at least five times a vendor's price and 20s for all
  you carry ("12 Deviate Fish: Flow keeps them (food), but the auction house pays about 3.34s each (a vendor pays
  4c): about 38s for all 12 after the house's cut"). Flow never sells them for you.
- The diagnostics' "--- crates" now has the Merchant's Favor you hold, your standing with the supply faction, the
  Favor wanted and the recipes behind it, the crates a quest wants, what hand-ins paid, and each crate's numbers; a new
  "--- kept worth selling" lists the lines above.

## 26.51.8

- **The ^ in Flow Router puts a step first and keeps your route** (not checked in game yet). "If I send Cork
  Gizelton back to the top, it just clears everything, which I really do like for certain cases. But other cases ...
  I just want to do that one because I'm here and I'm going to wait for them." Since 0.35.358 a click on a step's ^
  made your custom route that step's quest line and nothing else.
  - A click on the ^ now puts that step first, and the route you were on carries on after it: Most XP, Shortest, or
    your custom route with its lines as they were. The order doesn't change and nothing is added. Once the step is
    done, your route is exactly what it was before.
  - Ctrl+click on the ^ does what the click used to do: it clears the route down to that step (a Custom route of its
    quest line, in orange).
  - The ^'s tooltip says both: "Click: do this first, then carry on with your route (Most XP) ... Ctrl+click: clear
    the route and do only this".
  - The right-click menus of a step in Flow Router and Flow Tracker have the click's choice too: "Do this first (then
    your route as it was)", above "Add to custom route".
  - A step you put first is your pick, so the route keeps it first and the change never counts as a broken promise.

## 26.51.7

- **A caravan or other group that walks back and forth: each quest's step says which end it's offered at, and tells
  you when you've found them at the other end** (not checked in game yet). "Flow just keeps pointing me to the
  beginning of the escort, not down here at the bottom of the trail where they're sitting ... if I need to run up
  there, it'd be great to know that now." Flow was pointing at the right end, but nothing on the step said so where you
  stood.
  - A walking giver's step names its end: "Cork Gizelton: accept "Bodyguard for Hire" (escort, at the north end of
    their path)". Each giver on the path has their own end, and each quest's step goes to its own giver's end.
  - When you've just seen the group (pointed at, targeted, its nameplate, or talked to) where the quest isn't
    offered, the step says so first: ""Bodyguard for Hire" is offered only at the north end of their path (66.5,
    37.5), by Cork Gizelton: the arrow points there. Here at the south end (seen 16:36), Rigger Gizelton offers
    "Gizelton Caravan"." Out on the road between the ends, it says they don't offer it on the way.
  - Flow keeps when it saw the group at each end, and a new spawn of them there (they vanish and come back). Once it
    has seen them go round, the step says "Next at the north end in about 25 min". Until then it says nothing about
    time. The time round is shared with `/flow places share`, as other game facts are.
  - Two escorts on one path, one from each end, both on your route: both steps say to take them in one trip. The
    other end's escort comes onto your route even when it's one level past the quests Flow usually gives you, since
    you're there with the caravan anyway: Gizelton Caravan (level 38) for a level 35 now shows at the south end.

## 26.51.6

- **A window's cog opens its own settings** (not checked in game yet). "Can we actually have it go to the specific
  setting that we are clicking on?" The cog beside a Flow window's title (and "All ...
  settings" at the end of its right-click menu) now opens Options > AddOns > Flow > On their windows, scrolled to that
  window's settings, which glow for a few seconds. It used to open the main Flow page at the top. Every window with
  settings of its own works the same way; a window with none has no cog. `/flow settings suggest` scrolls the same
  surer way on a client without sub-pages.

## 26.51.5

- **Flow Top Bar's items each have options of their own, and do more on a click** (not checked in game yet). "Each of
  those little sections has further options."
  - Right-click any item: its own options come first, then its label and place, then the bar's options, each group
    in its own pop-out.
  - **Bags:** "Show bag slots" puts a strip under the item with your backpack, your four bag slots and the keyring.
    Click a slot to open that bag. Drag a bag onto a slot to put it on, or drag one off to swap it (not in a fight).
    "Hide the game's bag bar" makes the game's bag buttons see-through and unclickable while the item is on the
    bar.
  - **Hearthstone:** a click on its icon uses it. The tooltip says where it takes you and when it's ready. If you have
    more than one (a shaman's Astral Recall), its options choose which.
  - **Durability:** the tooltip lists every item you wear, the most worn first. It gives a repair cost worked out from
    what your last repairer asked (the game only tells the cost at a repairer). Its options set when Flow warns
    (under 10, 20, 30 or 50%) or turn the warning off.
  - **Friends online:** a click opens the game's friends list; the tooltip names who's online and where.
## 26.51.4

- **Every place Flow tells you where to send a problem now names it: GitHub's issue forms** (not checked in game yet):
  github.com/Perpetuator-LLC/flow-wow/issues. That's where reports are read. `/flow report` and Flow Feedback
  (`/flow feedback`) end with the link to the forms (a short one for a bug, one for an idea) instead of a blank
  issue page; Flow Feedback says it under the text box, `/flow help` says it under More commands and Report a
  problem, and the end of Flow Settings' main page (also under Flow in the game's Options > AddOns) says it too.
  The bug form asks for Flow's version, what happened, what you expected and the text `/flow report` makes.
- For players reading about Flow: the release notes since 0.35.745 in one short page
  ([docs/RELEASE-NOTES.md](docs/RELEASE-NOTES.md)), the feature list and the README's "New lately" brought up to
  date, and two changelog headings put right (0.35.953 was headed 0.35.957; 0.35.818 had no heading).

## 26.51.3

- **Flow Top Bar's calendar, guild, reputation and minimap-buttons items do what you'd expect** (not checked in game yet).
  "Clicks on the calendar ... it should open the calendar"; "add-on buttons ... shows like hundreds of questy frame";
  "the reputation one just says NA, even though I am tracking a reputation"; "clicking on the guild online, open the
  guild pane."
  - A click on the calendar opens the game's calendar, as the minimap's calendar button does; a click on Guild online
    opens the guild window. Both use the game's own button or toggle; in a fight they ask you to click again after it.
  - "Add-on buttons" is now "Other add-ons' minimap buttons", and it lists only real minimap buttons: each add-on by
    its name and icon, a click on a row opening that add-on's own button. Map pins (Questie's, HandyNotes', Flow's)
    and the game's own buttons no longer count. With none, it says "None".
  - Reputation also asks for the watched faction the way newer game clients answer it; it asked only the classic way,
    and said n/a when that gave nothing. Which one this game answers isn't confirmed yet: the diagnostics' new "rep:"
    line shows both answers, so if it still says n/a we'll see why.

## 26.51.2

- **Your bag marks and Flow Auctions' Sell list agree on what to post** (not checked in game yet). "It looks like it
  wants me to sell them, but then it doesn't give me the option when I'm at the auction house. So there's Silverleaf ...
  Same as going with Raptor Hide." The two used different rules: your bags said "auction house" for every material none of
  your professions use, while the Sell list left out what barely beat a vendor. Now both use one rule:
  - A thing is worth posting when what it leaves after the house's cut and the deposit beats a vendor by a tenth. If it
    doesn't, it's marked for the vendor, and its tooltip gives the numbers.
  - With no auction price yet it stays marked for the auction house and says "no auction price known yet"; Flow looks
    it up at the auction house first and never shows a guessed price. The Sell page names those it's looking up.
  - The Sell page showed only its first ten rows and couldn't scroll: Silverleaf was 13th of 18. Scroll it with the
    mouse wheel now; it says "Rows 1-10 of 18".

## 26.51.1

- **Flow's version is now the year and the week it was built**: 26.51 is 2026's 51st week, and the last number counts
  the changes within that week (26.51.1, 26.51.2, then 26.52.1 next week). It comes straight after 0.35.1053; nothing
  else changes.

## 0.35.1053

- **At the auction house, Post gets a fresh price again** (not checked in game yet). "Every time I click post, it says
  Flow's price for it is from 6 days ago. Looking it up now. Click again in a moment." Flow looks prices up one search at a
  time, and a click on Post while it waited for the game's search slot started a second round of searches beside the
  first. The two kept wiping out each other's search, so the price that came back was thrown away and the next click
  asked all over again. Now there is only ever one round:
  - The click after "looking it up now" waits for that answer ("still looking up"), then posts at the price that came
    back. A row still showing the old price is priced again before it goes up.
  - The items in your bags Flow would post are looked up first, then the rest of your bags, and only then the whole
    auction house and your own auctions.
  - A search with no answer is asked once more before Flow posts at the price it has.
  - The diagnostics keep each auction house visit on its own (the last two): every search, what kind it was, its answer,
    any wait for the game, and the price each post went up at with how old it was.

## 0.35.1052

- **Flow Top Bar's clock: server time, local time or both** (not checked in game yet). "It'd be nice if I could say
  show both server and local time, and or pick one ... with the single click option on there."
  - Click the clock to go from server time to local time to both, and round again. Right-click the bar, Clock, to pick
    one. Your choice is kept; if you had ticked "Clock: local time" before, it starts on local.
  - A small S or L after the time says whose it is; the tooltip names both ("Server time (S): 18:05, Local time (L):
    19:07") and what a click does.
  - Why the tooltip said server time while the bar seemed not to show it isn't known yet: the diagnostics' "--- top
    bar" now has a "clock:" line with the game's server time, your local time and what the bar shows (or that the clock
    was left off for room). A `/reload` puts it there.

## 0.35.1051

- **The diagnostics tell what Flow Top Bar finds in the game** (not checked in game yet): a "--- top bar" section
  says which of the game's XP bars, bag and keyring buttons, minimap frames and functions (open all bags, the
  keyring, new mail, the calendar's invitations, the chat box) this client has, how many add-on minimap buttons
  were found, what Flow has faded now, and Flow Unit Frames' choices. A tick that seems to do nothing can be read
  back from there instead of guessed.

## 0.35.1050

- Bind-on-equip pieces worth listing show their green BoE mark in the bag again (the corner picked it but drew nothing). Flow Settings' search finds a setting that lives on a window by its group's and subject's words again ("map" finds Minimap frame). Four self-tests brought up to date (the XP bonuses tick in Route includes, a profession set to Not now, Flow Dungeon Quests while Questie is still being read).

## 0.35.1049

- **A trainer's window is the answer, an empty one too** (not checked in game yet). "Flow is telling me to stop at the
  first aid trainer to see what I can learn ... I got there and there's nothing there for me." Flow kept a trainer's list only when
  it listed at least one lesson, so an empty window changed nothing and the step stayed. Now:
  - Opening a profession trainer whose window lists nothing clears "see what you can learn" at once. It comes back only once
    your skill has risen 25 points since, or your skill cap has gone up.
  - The step names the recipes it means ("... whether you can learn Clever Poultice, Strong Anti-Venom, Superior Poultice").
  - A recipe a trainer's full list didn't have is remembered as a game fact. Flow stops keeping materials for it and doesn't
    send you to ask again. It's shared with /flow places share, so other players aren't sent either.
  - A class trainer whose window lists nothing counts as visited too: Flow stops advising spells it doesn't teach at your level.
  - The diagnostics log says what each trainer window held and which step it cleared.

## 0.35.1048

- Fixes from the review of pull requests 78 and 79 (not checked in game yet):
  - **Flow Settings' sub-pages follow "settings on their windows" (0.35.1019).** The settings that live on one
    window had been drawn again at the end of every sub-page; they now have a sub-page of their own, "On their
    windows", and a topic left with nothing (Auctions and Prices: its settings are on Flow Auctions) isn't listed.
    The developer-mode button stays at the bottom of the main page only.
  - **A button whose only job is Flow Look's key** no longer has the plan's spells put on its Shift, Ctrl, Alt
    and Ctrl + Shift at all, rather than having them there with their icons hidden: hidden, they still cast when
    pressed. A spell you gave one of its presses in Flow Buttons stays, and shows.

## 0.35.1047

- **No small icons on a button whose only job is Flow Look's key** (not checked in game yet). "My 4th button
  that only has target as a job shows extra options though and they are in the way." With Flow Look's key its only
  job, nothing of Flow's goes on its Shift, Ctrl, Alt and Ctrl + Shift, so it wears no small icons beside it; a spell
  you gave one of those presses yourself stays. With any other job ticked beside it, it's filled as before.
  (Thanks, YourBIMpossible: pull request 79.)

## 0.35.1046

- **Flow Settings: sub-menus under Flow in Options > AddOns** (not checked in game yet). "I do not see any
  sub-menus, it should follow the same format as the other mods here." The game's left tree now lists Flow with
  its own sub-entries, the way Auctionator and Prat do: one for each subject (General and Appearance, Travel and
  Questing, Combat and Class, Buffs and Recovery, Gear and Loot, Bags Vendors and Bank, Professions and Crafting,
  Party and Dungeons, Advanced and Diagnostics), On their windows, and Suggested WoW settings. Each is the same rows
  as the main page, filed by subject, built the first time it's opened. The key buttons stand on General and
  Appearance. The main Flow page is unchanged (search, "Settings filed"). `/flow settings suggest` (or a subject's
  word, e.g. `travel`, or `windows`) opens that sub-page.
  (Thanks, YourBIMpossible: pull request 78.)

## 0.35.1045

- The README's "New lately" and docs/FEATURES.md lost two stray lines left over from merging 0.35.1044.

## 0.35.1044

- **Buttons 2 to 4 follow your form in a fight** (not checked in game yet). Button 1 has changed with your form
  since 0.35.326; the others kept the spells of the form you pulled in, so going Bear left Ferocious Bite on
  button 2. Now every Fight button changes too: each form gets its own table (your choices for "Bear Form, in a
  fight", else Flow's), and going back to the form you pulled in puts back what it had. Heal, cure and buff
  buttons stay as they are. "Change the key with your form in a fight" turns it off with button 1's.
- **The swing timer on every press** (not checked in game yet): while you auto-attack, a thin line along the top
  of every Flow button and small icon fills until your weapon's next swing. "Swing timer on every press" in
  Flow Settings (Your easy key) turns it off.
- The diagnostics say whether Flow Buttons' View strip fits its window, what the game calls your form while
  stealthed (a rogue's Stealth was never seen), how big the sparks are on each press, which swings the swing
  timer read, and whether buttons 2 to 4 were set up to follow your form at the last pull.
## 0.35.1043

- **A spell that needs a talent stays quiet until you take the talent** (not checked in game yet). "It says Insect
  Swarm after you take its talent ... it should tell me that after I've done that." A spell your class trainer shows
  red until you take its talent (Insect Swarm, Lacerate, and the same for every class) no longer shows in Flow
  Improvements, and the class trainer step no longer lists it. Take the talent and "Train Insect Swarm at your class
  trainer" shows up as usual. If you want to know before, hover the talent in Flow Talents: it says the trainer has
  more ranks once you take it.
- Flow now notes which trainer spells wait on a talent when you open your class trainer, and shares that with game
  facts (`/flow places share`), so it stays quiet even where the game's talent sheet can't be read.

## 0.35.1042

- Two lines of the developer notes (the XP bonuses in docs/ARCHITECTURE.md and its release-check heading) said 0.35.1040
  where they meant 0.35.1036: put back. Nothing in the game changes.

## 0.35.1041

- **Developer mode and settings on their windows: the loose ends** (not checked in game yet).
  - The auction house's progress lines ("reading every listing", "looking up prices for 12 items", "read 4000
    listings") are for developer mode only now. A typed `/flow` command still answers in chat.
  - Flow Settings' own arrow rows (its look, colour by distance, following walked paths), the map and minimap rows
    (route on the world map, path opacity, clean trail, step areas, minimap frame, profession nodes) and Flow
    Seller's auto-sell rows now stand under "On their windows", at the arrow, Flow Router and Flow Seller.
  - The diagnostics say whether developer mode is on and why, and list any chat line Flow said in the first
    minute after login that nobody typed for. On a release each one is a problem record, so a chatty line
    is found and moved. They also say whether this client reads the game's equipment sets for the gear set marks.

## 0.35.1040

- **Your profession choice says more** (not checked in game yet).
  - Level it fast says whether you can pay: "about 4g 20s at the auction house to reach 150 ...; you have 3g: 1g 20s
    short, so each buy waits until you can pay it". The plan (point at the button, or `/flow profchoice alchemy plan`)
    says the same at its top.
  - Not now counts what it sells after a reload too (the materials its recipes and levelling guide take that Flow no
    longer keeps), not only right after you choose.
  - The diagnostics list each profession's choice, whether you chose it or it was read from your old ticks, and what
    it does now; and the log says when button 1 was given "Press to open Cooking", so a report can be checked.

## 0.35.1039

- The self-test "professions: gather to sell, and keep materials for a profession you'll take up later" checks the one
  choice per profession (0.35.1025): sell all and keep for now set that choice, and the test puts your choices back
  even if it fails. On 13 Dec a reload ran it without the new file loaded; it now says "/reload once more" instead of
  failing with an error.

## 0.35.1038

- **Flow sees your own auctions** (not checked in game yet). At each visit to the auction house, and after each post,
  Flow reads the house's list of your auctions: what's still up and what has sold and is waiting for the mail.
  - `/flow posts`, Flow Prices' strip and each rung of a Flow Price Ladder now say "still up 9 h after posting" or
    "seen sold on the house 12 h after posting": a sale time to within two visits, where before only the mailbox
    said (and its time is when you read it).
  - A Flow Price Ladder learns its price as soon as the house shows its rungs sold or back, without waiting for
    the mail.
  - Fixed a self-test of Flow Auctions' Sell rows that failed when you had nothing to post.

## 0.35.1037

- **Flow Top Bar and Flow Look in Flow Edit Mode** (not checked in game yet).
  - Flow Top Bar stands up with the rest when it's set free (right-click it: where it goes) and not locked: drag it;
    docked at the top or bottom it spans the screen and stays put. Its height stays its own setting, so selecting it
    shows no size.
  - Flow Look stands up in Flow Edit Mode too (it needed Ctrl before); click it for its size and Reset size.
  - The diagnostics have a "flow edit mode" section: each element, its handle, the size Flow Edit Mode keeps and the
    size it has now, with "SIZE CLASH" where something else sizes it.

## 0.35.1036

- **Get my XP bonuses buys Well Fed food** (not checked in game yet): with nothing to cook, a step "Buy 8 Vendor Bread"
  at a vendor who sells it (a vendor first, then the auction house at the last price Flow saw there), only food you
  can eat at your level, with its price so the route waits until you can pay. Flow knows a food is Well Fed from its
  own tooltip, and only food it has seen for sale.
- The diagnostics' "xp bonuses" now say how each of the bag's quests is placed (its giver, the object from the quest
  data, or no place), a buff text Flow read but found no XP percent in, the food Flow could buy, and the step on the route.

## 0.35.1035

- **Flow Look's presses tell more in the diagnostics** (not checked in game yet): whether a press left you
  targeting a dead mob or someone else's ("your target after: dead"), and for how many mobs in sight the game
  didn't say whether they were in range. These say whether the search by name lands on corpses on Forever, and
  whether out-of-range mobs can be skipped there.

## 0.35.1034

- **Diagnostics: whether drop chances are known** (not checked in game yet). Each item whose tooltip lists the
  creatures that drop it notes once, in the diagnostics log, how many droppers Flow found and how many came with a
  drop chance, so a tooltip without percentages can be told apart from a missing chance in the quest data.

## 0.35.1033

- **On a zeppelin or boat, the route is planned from where it arrives, and held** (not checked in game yet). The
  flight fix of 0.35.1016 left crossings out, because the game doesn't say you're aboard one. Now Flow notices it
  by itself: your spot moves while you stand still, next to a zeppelin tower or dock it knows. The route is then
  planned once from the other end, the Flow Tracker says "After you arrive at Undercity", and it's planned again
  when you stand at the landing. A flight whose landing the game didn't say now takes the flight the arrow led you
  to as its guess ("After you land at Thunder Bluff (Flow's guess)"). The diagnostics' "on a flight or crossing"
  counts the seconds you were carried, so one ride tells whether the game reports it this way.

## 0.35.1032

- README and the CurseForge page now tell of the bank that's sometimes an auctioneer and "Not here: use another"
  (0.35.1012). Nothing else changes.

## 0.35.1031

- **A food Flow sells says its Well Fed buff doesn't keep it** (not checked in game yet). "I think the food buff is too low, but it's still a food buff, so why?" Food sold as outgrown or too weak now adds "its Well Fed buff (+6 Spirit, +6 Stamina) doesn't keep it on its own": Flow keeps food for its healing. Hold Ctrl over it to see it in the Flow Seller block.

## 0.35.1030

- **Get my XP bonuses** (not checked in game yet): a new tick in the route menu, off as it comes.
  - The Cozy Sleeping Bag's quest chain goes on your route though its quests are low level for you (only that
    chain, never every low quest). Its pickups are objects, placed from Questie's data; a leg in the other
    faction's land says "Alliance land: its guards attack you".
  - Fewer than 5 Well Fed dishes in your bags and the materials for a Cooking recipe you know whose dish makes you
    Well Fed: a step "Cook 7 Big Bear Steak". The Flow key still offers a dish before you pull.
  - Own the bag, its buff gone or nearly, the bag ready, and you're in a city or on a flight: a small bag icon above
    the key reminds you to lie in it a minute. Never while you're out questing.
  - How much each gives is read from the buff's own text once you have it, and shared with game facts
    (`/flow places share`). Until then the steps say "about" and the diagnostics say "from guides".

## 0.35.1029

- **"Open your Cooking window": button 1 does it** (not checked in game yet). "It says open your cooking window:
  shouldn't one of the Flow buttons show 'press here to open cooking'?" When that step is first, button 1's key (out
  of a fight) is set to Cooking and says "Press to open Cooking"; once the window is open it goes back to what it
  was. The same for "Cooking past 130: open the Cooking window so Flow learns your recipes"; Mining opens Smelting.

## 0.35.1028

- **One corner for why Flow keeps a thing; Flow Seller explains itself under Ctrl** (not checked in game yet). "Flow isn't selling my Apothecary Gloves. It has a resto icon in the top left and the herbalism icon top right, so it's conflicted."
  - Bag slots: the top left only says what Flow will do (your step, the bank, the coin, the auction house, X, DE). The top right shows one reason it's kept, the strongest: a profession's tool or gear (Fishing Pole: Fishing; Skinning Knife: Skinning; +5 Herbalism gloves: Herbalism), then a profession's material, a quest item, a gear set's picture, a spec's icon (an upgrade for it), the green BoE. No icon twice.
  - Hold Ctrl over an item: "Flow Seller: sell at a vendor" (or list at the auction house, keep, disenchant), the deciding reason first, then what else would have kept it ("Would keep, overruled: food ..."), and for a thing you cook or craft whether making more still gives skill.
  - Food sold as "outgrown" now names the better food you carry ("outgrown: food for level 25; you carry 12 Roasted Quail (level 35, restores 874)"), and a food that heals more than that one is never sold as outgrown.

## 0.35.1027

- **Flow Price Ladder: let Flow find the price** (not checked in game yet). "I have hundreds of Peacebloom and
  hundreds of Mageroyal. What if we did a stack of 20 at different price intervals so we could learn? I don't want to
  edit the price 8 times."
  - Flow Auctions, Sell: each row has a **Ladder** button. It offers stacks of 20 (or the item's stack) at 8 prices
    from just under the cheapest listing to 60% above it, fewer if you hold less; change any of it before Start.
  - Then each press of the row's Post button posts the next rung at its price ("Rung 3/8"). The game takes one post
    a click, so it's one press a rung.
  - When every rung has sold or come back (read your mail), the highest that sold becomes Flow's price for it, shown
    on the row: "Learned: sells at up to 1.6s within 12 h (8 rungs, 13 Dec)". `/flow ladder` lists each rung.

## 0.35.1026

- **Level it fast: the plan, in order, with its cost** (not checked in game yet). "Always be told what to buy, the
  optimal path, which recipes to get, and Flow guiding them through getting the recipes and the levelling."
  - A profession on "Level it fast" aims as high as its trainer lets you now, not at your level's pace.
  - Point at its button in Flow Professions (or type `/flow profchoice alchemy plan`): from your skill, in order,
    which recipe to learn and where (trainer, vendor or auction house, with its price), what to buy and where it's
    cheaper (a vendor or the auction house), and what to make, from which skill to which. The line under says the
    total: "Alchemy: fast: about 4g 20s at the auction house to reach 150 (6 things to buy)".
  - What you hold is used first; only what you're short of is bought. A thing with no price seen yet is counted, not
    guessed.
  - The route's buy steps (and Flow Auctions' Buy view) cover the whole path, and a recipe sold as an item, not only
    the next step; up to nine tenths of your gold instead of a fifth. Each step still has its price, so the route
    waits until you can pay.

## 0.35.1025

- **One choice per profession: level it as you go, level it fast, or not now** (not checked in game yet). "I toggled
  off alchemy and checked sell all: those shouldn't be two check marks. You either sell everything or keep it for
  alchemy: it's one choice."
  - Flow Professions has a button on each profession's row, "What to do with Alchemy": **Level it as I go** (its
    materials are kept, you gather them on your route, and Flow never sends you to the auction house for it),
    **Level it fast** (what it needs is bought at the auction house, as steps on your route with their price, and
    Flow Auctions' Buy view lists them; this also turns profession steps on) or **Not now** (its materials are sold or
    listed, no steps for it, its skill plan waits). Gathering professions have As I go or Not now.
  - The two can't disagree any more: Alchemy on Not now makes Herbalism sell what it gathers, Herbalism on Not now
    makes Alchemy Not now, and levelling Alchemy again keeps the herbs.
  - A line under says what the choice does: "Alchemy: not now: 38 materials will be sold, worth about 4g".
  - The same choice is in the profession arrow's right-click menu, and `/flow profchoice alchemy fast`.
  - Your old ticks carry over: Alchemy left out of your plan with Herbalism on "sell all" is Not now; "keep for" is
    As I go; everything else As I go. Being sent to buy at the auction house is now only for "Level it fast".
  - It replaces the "sell all" and "keep for" ticks.

## 0.35.1024

- The arrow's right-click lists "The arrow's text always above it" once, not twice. Five self-tests brought up to date with settings moving onto their windows and Flow Edit Mode.

## 0.35.1023

- **Flow Buttons shows what your change moved, and fits its window** (not checked in game yet). "I put Faerie Fire on
  Alt of button 1; it doesn't show that Ctrl got filled with Dash in exchange: show that as an effect of my change."
  - The press a swap filled (Dash on Ctrl) has a blue edge instead of your orange one; its tooltip says "Moved here
    when you put Faerie Fire on Alt", and the window says it as you choose. Choosing that press yourself clears it.
  - The presses and the View picker no longer run past the window's right edge: they sit further left, and the window
    measures them and widens if one still would, at any UI scale.

## 0.35.1022

- **Flow Top Bar no longer moves the minimap** (not checked in game yet). "In Edit Mode I can move the map myself, so
  if extra special code was added to move it, remove that code." Minimap's "Under the bar" (0.35.1010) is gone: the
  minimap stays where the game, or you in its Edit Mode, put it. "In the bar" stays: the minimap out of sight,
  popping out from the location item, with Mail, Calendar, Add-on buttons and Coordinates on the bar.
  `/flow infobar minimap game|popup`. If you had "Under the bar", the minimap is left where the game puts it.

## 0.35.1021

- Two self-tests fixed: the Dev section of the Flow menu is in the menu's list of sections, and the bind-on-equip test's "too cheap to list" example is one that really is.

## 0.35.1020

- **Flow Edit Mode's one options window; Grow: up, down, left, right** (not checked in game yet). "In WoW's Edit Mode,
  clicking a pane switches the options to it: click the buff bar, get the buff options."
  - The Flow Buttons window (gear and all) has a switcher on its title bar in Flow Edit Mode: Buttons, Cooldowns,
    Buffs, Unit Frames. Click an element on the screen and the window shows its options under its name (Flow
    Cooldowns, Flow Buffs, Flow Unit Frames); the Flow Tracker, the arrow and Flow Meters show their size and Reset size.
  - Flow Cooldowns and Flow Buffs: **Grow: Up, Down, Left, Right**, or **By its place** (the default): your buffs grow
    up when they're in the bottom half of the screen and down in the top half; the cooldown row grows away from the
    nearer side.

## 0.35.1019

- **Each window's settings on that window** (not checked in game yet). "Ideally each window has its own settings,
  reachable from that window (Flow Tracker's on the Tracker, the arrow's on the arrow). Flow Settings should keep
  only far-reaching things that don't belong on any one window."
  - A setting that belongs to one window has left its group in Flow Settings: it's in that window's own menu
    (the arrow's, Flow Tracker's and Flow Buttons' right-click, Flow Top Bar's, Flow Unit Frames' and Flow
    Look's menus), and at the end of Flow Settings under "On their windows", by window, where the search still
    finds it.
  - Each such menu ends with "All <window> settings in Flow Settings", which opens Flow Settings at that window's
    part. Windows with no menu of their own (Flow Banker, Flow Seller, Flow Auctions, Flow Router, Flow Dungeon
    Map, Flow Quest Log, Flow Buffs) have a small cog beside their title that does the same.
  - What stays in the groups: what your keys cast, how the route is planned, item tooltips and bags as a whole,
    things on the game's own windows, chat and nameplates, and whole-game settings (sound, menus in a fight, raids).

## 0.35.1018

- **One Flow Edit Mode** (not checked in game yet). "Change the Edit buttons context and naming to Flow Edit Mode ...
  everything movable and Ctrl+scroll sizable."
  - "Edit buttons" on a button's right-click, the Flow menu's Buttons entry and the show/hide panel's button are
    all **Flow Edit Mode** now. In it the buttons, the cooldown row, your buffs, Flow Unit Frames and now also the
    Flow Tracker, the arrow and Flow Meters stand with a quiet outline: drag to move, **Ctrl + mouse wheel** to size.
    Each is saved where it always was. Out of a fight only, as before.
  - The "drag to move · Ctrl + wheel to resize" note and the size only show on the one under the mouse (or being
    dragged), not under every element at once.
  - The show/hide panel is titled "Flow Edit Mode: what shows"; its "Move and size" button enters Flow Edit Mode.

## 0.35.1017

- **Coordinates on Flow Top Bar you can share** (not checked in game yet).
  - A Coordinates item of its own (the location item then shows just the zone): click it to put "Elwynn Forest
    (45.2, 63.1)" in the chat box, Shift-click to get it in Flow Copy.
  - The first time you put it on the bar, Flow says which of your add-ons (Mapster, Leatrix Maps and the like) also
    shows coordinates on the map, so you can turn those off there.

## 0.35.1016

- **On a flight, the route is planned from where you land, and held** (not checked in game yet). "My Flow route
  seems to update while I'm flying ... it should jump to where I will be, do the routing from there, and hold
  until I get there." It didn't: on a flight the route was planned again every 8 seconds from the spot in the air
  you were over, so the steps after the first changed as you flew (the first step itself was held). Now, when a
  flight begins and Flow knows where it lands, the route is planned once from that flight master and not again
  until you land; nothing about the route is recorded from the air. The Flow Tracker's title says "After you land
  at Thunder Bluff". On landing it's planned once more from where you stand, the step the flight was for kept
  first as before. A flight Flow can't tell the landing of keeps the route from before you took off ("On a flight:
  route held until you land"). Zeppelins and boats aren't covered: the game doesn't say you're aboard one.

## 0.35.1015

- **Bind-on-equip greens go to the auction house when it pays** (not checked in game yet). "Almost all my green
  items that are BoE are just getting vendored, and sometimes they sell for 2 or 3 times the price on the auction
  house; why aren't we trying to sell those?"
  - They went to a vendor because Flow wanted about 2.4 times the vendor's price before listing gear. Now a green
    (or better) that isn't bound and that none of your roles wants is kept for the auction house when, after the
    house's cut and the deposit (as if it came back unsold), it still brings 1.5 times the vendor's price and a
    silver more: from about 1.8 times the vendor's price at the cheapest listing.
  - It shows a green "BoE" mark in your bags, and its reason says "list it" with the numbers. Flow Auctions' Sell
    view lists it; the Flow Seller leaves it.
  - An enchanter still disenchants greens first, and one that kept coming back unsold goes to a vendor as before.

## 0.35.1014

- **The minimap in Flow Top Bar; mail, the calendar and add-on buttons on it** (not checked in game yet).
  - Right-click the bar, Minimap, **In the bar: click the location**: the minimap is out of sight until you click
    the location item (it shows a magnifier); it then opens just under it. Click again or anywhere else to close it,
    or right-click the location item, "Keep the minimap open (pin)". In a fight it waits; Flow says so.
  - Three new items (picking "In the bar" puts them on): **Mail** ("New" when the minimap would show its letter, with
    the last senders on hover), **Calendar** (today's date, invitations waiting) and **Add-on buttons**: click it for
    every add-on's minimap button in one menu, as MinimapButtonButton and Titan Panel do; its "Hide them on the
    minimap" (off at first) fades them off the minimap.
  - The calendar item only tells: opening the game's calendar from an add-on would taint it.

## 0.35.1013

- **Developer mode: five taps at the bottom of Flow Settings, and a Dev section in the Flow menu** (not checked in
  game yet). "At the very bottom of Flow Settings, a button you hit 5 times; it counts down, and at 5 it says
  developer mode's enabled."
  - The developer tick is gone from the players' settings. At the very bottom of Flow Settings: "Tap 5 times for
    developer mode", counting "4 more", "3 more"... then "Developer mode on". Tapped while on, it asks once more
    and the next tap turns it off. `/flow dev on|off|auto` still works.
  - In developer mode the Flow menu has a **Dev** section: run the self-tests, self-tests at the next /reload or
    after login, problems Flow noticed, the diagnostics, performance and timing every handler, rotation debug
    lines, Flow Price Experiments, and turning developer mode off. Each developer-only view or switch is one registration ("devItem").

## 0.35.1012

- **A bank that's sometimes an auctioneer, and "Not here: use another"** (not checked in game yet). "It keeps
  telling me to go to Crossroads for the bank. Sometimes the NPC there is the auctioneer, sometimes the bank ...
  it's one or the other." At the Crossroads two NPCs share one spot (Uninspected Shipment, a bank, and Auctioneer
  Quickcoin), and only one stands there at a time.
  - A spot where Flow has seen both a bank and an auction house (yours or shared by other players) only counts as
    a bank when a bank opened there in the last 30 minutes. Otherwise "take ... out of your bank" goes to the next
    real bank (Thunder Bluff, Orgrimmar). If the bank is there when you pass, it just works.
  - At the spot: if the auction house opens, or you target or talk to the auctioneer, the bank step moves on at once:
    "The Crossroads' banker is an auctioneer now: next bank Thunder Bluff, N yd".
  - Right-click a bank, trainer or repair step (arrow, Flow Tracker, Flow Router, the map): **Not here: use
    another** skips that NPC for the service until your next reload and plans the step to the next one. Hiding a
    step works as before.
  - Which service opened at such a spot, and when, is kept; the diagnostics' "places with two services" list them,
    say a schedule only when the hours show one, and say which bank each bank step goes to.

## 0.35.1011

- **Flow Price Experiments, for developers** (not checked in game yet). "I'm not convinced you're really doing these
  pricing experiments: can I have a window that shows the pricing experiments and the data we're collecting?"
  - `/flow priceexp` (developer mode only: Flow Settings, More, or `/flow dev on`). It starts with the honest
    answer: Flow runs no pricing experiment by itself. It asks 1% under the cheapest listing it saw, or your own
    price, or the price of an experiment you started (`/flow exp`). Then the experiments, every item Flow would
    post with where its price came from, the cheapest seen, the last read's prices and how your posts of it went,
    and the latest posts.
  - Found on the way: Flow has never once heard the game's "A buyer has been found" line on this client, so the
    "ask more when it sold within minutes" rule never fired and sale times come from the mailbox. Flow now logs
    the auction house's own notices to find where that line comes, and takes any that reads as a sale.
  - Each post now keeps where its price came from: `/flow posts` says "your price" for one you typed. (Kingsblood
    went up at 1.69s seven times over twelve days while it sold for 2 to 6.69s: a price kept in its row.)

## 0.35.1010

- **Flow Top Bar goes all the way across again; the minimap moves for it** (not checked in game yet). "That's not
  the right solution. I want that bar to go all the way across."
  - At the top the bar spans the whole screen (0.35.1001's shorter bar is gone), and the minimap sits just under it:
    moved down by the bar's height out of a fight, and back where the game had it when the bar is off or not at the top.
  - Right-click the bar, **Minimap**: "Under the bar" (at first) or "Where the game puts it" (left alone).
    `/flow infobar minimap under|game`.

## 0.35.1009

- **Hiding the game's XP, reputation and bag buttons works** (not checked in game yet): the file that fades them
  had been saved empty, so the ticks did nothing. Button 2's picture, timer and sweep are there before its first
  paint. Five self-tests brought up to date with later changes (the Meters tick, `/flow frames lock`, button 1's
  key, the poisons line, the click card).

## 0.35.1008

- **Developer mode: a quieter chat for players** (not checked in game yet). "I see a lot of messages coming out in
  chat ... useful for me and Z while we're building the mod, but not for other people. Have that off by default."
  - A new tick at the bottom of Flow Settings (More): "Developer mode: chat lines and checks for people building
    Flow". On by itself only on a developer install, off on a release; `/flow dev on`, `off`, `auto`.
  - With it off, Flow no longer says in chat: errors caught in its event handlers (they stay on the problems list
    for the diagnostics), a failed menu entry, failed self-tests, "the game put a spell on your bar", "learned: a
    mob drops an item", "new in the setup table" (the table still opens), "hearthstone set to" (the game says so
    already), and each death's findings (Flow Deaths keeps every death). Answers to what you type and things you
    need to do stay.
- **Gear set marks on your bags** (not checked in game yet). "If I need to keep a piece because it's for an
  equipment set, show that equipment set's icon in the top left corner." A piece Flow keeps that's in one of your
  gear sets (the game's equipment sets, Flow's own spec sets among them) shows that set's picture in the top-left
  corner; in two sets, the first one's. Its tooltip names every set. An upgrade's arrow stays in the bottom row, so
  both show; your current step's mark still comes first.

## 0.35.1007

- **Flow Prices: what a dot was, right under the chart** (not checked in game yet). "The tooltip is in the top left
  corner and the chart is in the centre, hard to correlate: when I hover a dot, show its details in a strip under
  the chart."
  - Point at a price dot: the strip under the times says the price, when, and that it's the cheapest anyone listed it
    at when Flow looked (a dot is never a sale).
  - Point at one of your marks: "You posted 5 at 1.69s each, 11 Dec (by Flow Auctions, 48 h): 2 sold, 3 back
    unsold, first buyer 3.0 h after posting, undercut after 40 min", from Flow's record of each post; sales and buys
    the same way. No tooltip pops up far away.

## 0.35.1006

- **A reset beside each price in Flow Auctions' Sell view** (not checked in game yet). "I adjusted the price and
  there's no way back to Flow's suggestion: a little reset button."
  - Once you've typed your own price, a small round-arrow button sits left of the gold box. Click it for Flow's
    price again (the count you set stays).
  - Point at it to see Flow's price and what it's based on: the cheapest listing Flow last saw and how long ago,
    how far under it Flow asks, and whether it's raised because this item sold within minutes before.

## 0.35.1005

- **Flow Auctions' Sell rows are items you can find** (not checked in game yet). "When I hover over Kingsblood (I wish
  it showed as an item, with its icon), it should highlight the item in my bag so I can find it."
  - Each row shows the item's icon and its name in its quality's colour; pointing at it shows the game's own tooltip.
  - While you point at a row, every bag slot holding that item gets Flow's yellow frame (open your bags to see it).
  - Click the icon for its price chart and history, the same as Alt + click in your bags.
## 0.35.1004

- **Flow Unit Frames: yours to control** (not checked in game yet). "I need to be able to control and edit these unit
  frames as well."
  - In Flow Edit Mode each frame has a handle: drag it, mouse wheel for its size, and now **right-click** for its
    options: which frames show (you, your target, its target, your pet, your party), health as numbers and
    percent, percent, numbers or none, this frame bigger or smaller or the size of the others, lock them where they
    are, and back to their first places. `/flow frames menu` opens the same.
  - A new tick, "Lock Flow Unit Frames" (Flow Settings, On your screen): no handles until you untick it.
    `/flow frames lock`, `unlock`, `show party`, `hide pet` and so on.
  - Places, sizes, which frames and the numbers are now kept per character (each takes what you had the first time).

## 0.35.1003

- **One bag button** (not checked in game yet). "It's really annoying having all these bag buttons: can we collapse
  all the bags and the keyring into one button, and integrate that with the bar at the top?"
  - Click the free-slots item on Flow Top Bar to open or close every bag at once; Shift-click for the keyring.
    Right-click still gives its options.
  - A new tick, "Fold the game's bag buttons into one" (off at first; Flow Settings, On your screen, or the bar's
    right-click): the game's backpack, bag and keyring buttons go see-through and not clickable while the bag item
    is on the bar (ticking it puts it there), and come back as they were when you untick it.

## 0.35.1002

- **Experience and reputation on Flow Top Bar** (not checked in game yet). "We should consider integrating the XP bar
  and the reputation bar ... I wish it had more of a progress bar."
  - Two thin strips hang under the bar (over it at the bottom): your experience, with rested shown as a paler
    stretch ahead of it, and the faction you watch. Hover them for the numbers; right-click the bar, "XP and
    reputation strips", to turn them off.
  - A new tick, "Hide the game's XP and reputation bars" (off at first; Flow Settings, On your screen, or the bar's
    right-click): while the strips are up, the game's own bars are see-through and not clickable, never taken
    apart, and back as they were when you untick it or hide the bar.

## 0.35.1001

- **Flow Top Bar makes room for the minimap** (not checked in game yet). "My map is overlapping the Flow Top Bar;
  they need to work together."
  - At the top, the bar now stops just short of the minimap and your buffs, measured from where they really are,
    and again when the UI scale or the window size changes, after a fight and every few seconds.
  - A new tick, "Flow Top Bar at the bottom of the screen" (Flow Settings, On your screen; also in the bar's
    right-click): at the bottom it sits just above the game's action bars instead of under them.
  - A Flow frame still lying over the minimap is noted in Flow's problems list, so the diagnostics show it.

## 0.35.1000

- **Flow Look by nameplate is a setting, off at first** (not tested in game). Off, a live free one in sight is
  looked for by name as before; your live target is still kept and nothing is cast on a dead one. Flow Settings,
  Finding your way: "Flow Look targets the mob it picked by its nameplate".

## 0.35.999

- **Flow Look's key picks a live mob nobody else has** (not checked in game yet). "Every time I hit the button, it
  would take who I had targeted and detarget, then retarget them ... If one was killed, it would target it even
  though it was dead." The key's macro cleared your target and put it back on every look, and the game's search by
  name doesn't skip the dead or someone else's.
  - Your target is a live one of them nobody else has: it's kept, never cleared, and the press casts your tag spell.
  - Otherwise Flow picks the first live, free one in sight (in your tag spell's range when the game says) and the
    press targets it by its nameplate and tags it, only if it was found.
  - All in sight dead, someone else's or out of range: the press changes nothing and the button says "No live
    Silithid Invader in range"; the arrow keeps to the step's spots.
  - Each press in the diagnostics says what was picked and how many were skipped dead, someone else's or out of range.

## 0.35.998

- **The Meters tick in the Flow menu means "always shown"** (not checked in game yet). Meters set to show only in
  combat or only in a group now show unticked under Windows, so one tick brings them up, always shown, to set up;
  unticking hides them everywhere. Right-click the meters themselves for in combat or in a group again.

## 0.35.997

- **Every creature that drops an item, under Ctrl** (not checked in game yet). "If I hold Control I want the whole
  thing blown out. Stacks in their own line, every single mob that drops it shown, with a percentage drop rate next
  to each one."
  - Short, the tooltip names the two likeliest droppers with their chance: "Drops from 4 creatures: Silithid
    Searcher 34%, Silithid Hive Drone 21% ...".
  - Holding Ctrl: "Stacks of 20" on a line of its own, then every mob that drops it, one a line, best chance first,
    with elite or rare and its level; a long list ends "and N more". Vendors and the things it's found in are
    listed the same way when there are several.

## 0.35.996

- **Flow Buttons: no special button, a View picker, and a swap instead of a copy** (not checked in game yet).
  "I don't like button 1 being special and unmodifiable. It should be a setting that makes it special, that can be
  put on any button, toggled and changed."
  - **Every press can be changed, button 1's key too.** It follows Flow's pick (your rotation, your route,
    resting) unless you give it a spell; then it casts yours in that mode, out of a fight and in one (and after
    a change of form in a fight). **"Follow Flow's pick"** is a choice in every press's menu: any press of any
    button can be told to cast what Flow would have you press next.
  - **View: Cat Form, in a fight.** The mode picker stands where "Casts (click to choose)" was. The grid shows
    every button's presses for that mode; click one to change it for that mode.
  - **A spell sits on one press only.** Choosing Faerie Fire for Alt no longer leaves it on Ctrl as well.
  - **A swap, not whack-a-mole.** Put Faerie Fire on Alt and what Alt had (Dash) goes to where Faerie Fire was.
    Flow's own layout stays as it is for everyone; this is your change for that mode.
  - **Using my changes / Using Flow's choices**, a button for each mode: switch to Flow's choices and back
    without losing yours. **Reset to Flow's** clears them, for this mode or every one. Changes apply at once
    (out of a fight; in one the buttons can't change).
- **"Cooldowns in a row" is Flow Cooldowns**: "Cooldowns" in Flow Settings, the buttons' menu and Edit Mode,
  Flow Cooldowns in help and tooltips. Nothing else about it changed.

## 0.35.995

- **After Ravage, Q is Claw** (not checked in game yet). "As soon as I open with Ravage and go into combat, I'd
  expect Q to switch from Ravage to Claw, and it doesn't ... the one I should be casting all the time moves all
  the way down." Since 0.35.988 the table Flow hands button 1 for "Cat Form, no longer hidden" had no spell for
  the key, and the key keeps what it has when it's told nothing: Ravage stayed all fight (pulls #294, #295), and
  Claw was dealt to button 2's Ctrl + Shift. Now the key is the opener only while you're hidden; the moment
  stealth breaks, the game itself puts the builder (Claw) on it, in the fight. An opener never takes a press of
  its own in the fight's layout, and neither does the builder: both are button 1's key. For every class with a
  stealth opener.
- **A utility key holds a spell only while its reason is true** (not checked in game yet). "Remove Curse and
  Abolish Poison showing up as my main spell for button 4's F doesn't make sense unless I or someone in my party
  has a curse or a poison." One rule now: **each key holds the first of its button's spells whose condition is
  true now, in a fixed order; else its default.**
  - Someone dead (your target, or anyone in your group in reach): Revive or Rebirth, on them.
  - Food, a bandage or a drink wanted after a fight.
  - A curse, poison, disease or magic on you **or on someone in your group in reach**: its cure, on them. Before,
    only what was on you counted, and the cure sat on the key all the time.
  - A friend you target, then someone in your group, missing one of your buffs (and no stronger one): that buff,
    on them.
  - A buff of yours that's off: Mark of the Wild, then Thorns once it's up.
  - None of those: the button's default, **of your buffs the one that comes off next** (it stays on its own
    press too). Never a cure, never a res.
  The tooltip names who the press will be cast on. A cure or res keeps a press of its own beside the key, so
  it's always in the same place to find. In a fight a cure that's due still takes its key at the pull; buffs
  that are on stay off the keys.
- **Button 2's key isn't faded blue over a fight spell.** In a fight its picture was dimmed and greyed (the blue
  edge showing through) unless the buff rotation wanted that very spell, so Ferocious Bite looked uncastable
  with 3 combo points. A fight spell there is bright; grey means only "can't be cast yet", as on every press.
- Three self-tests that failed are fixed: two were this bug (the key for a form was empty); the third counted
  title bars other tests had made ("Flow Test 1") as views missing from the Flow menu's Windows.

## 0.35.994

- **The click-casting card comes up over Flow Unit Frames too** (not checked in game yet). "The click casting
  tooltips that show up are really nice, and I don't see them on the Flow unit frames." Hold Shift, Ctrl or Alt
  over Flow's player, target or party frame and the same small card by the cursor says what each mouse button
  casts (LMB Regrowth, RMB Rejuvenation), as over the game's own frames.

## 0.35.993

- **Flow Meters: Taking part is a choice now, and takes no room** (not checked in game yet). "My DPS meter has
  this column called Taking part. I don't understand what it is, I can't turn it on or off, and it is taking
  up way too much room." It was a list of its own beside the meters whenever they counted This run. Now it's
  off until you tick **Taking part (this run)** in the meters' right-click; then each name in the run's lists
  reads "Ana (4/6)": in 4 of the 6 fights of the run she was in the group for. Hover the heading for what it
  means.
- **Shorter names in the Flow menu's Windows**: Cooldowns (Flow Cooldowns), Buffs (Flow Buffs) and Top Bar
  (Flow Top Bar, until now Flow Info Bar).
- **Flow Unit Frames hide the game's own player and target frames** (not checked in game yet). "If I turn on
  the unit frames, how do I hide the regular unit frames?" While Flow Unit Frames are on, the game's player,
  target, pet and party frames are now out of the way at first: see-through and not clickable (never hidden,
  so nothing of the game's is tainted), and back as they were when you untick **Hide the game's own player
  and target frames** in Flow Settings, On your screen, or switch Flow Unit Frames off.
- **Flow Unit Frames stand up to be moved in Flow Edit Mode too**, your target's and party's included, with
  their handles: until now only Edit buttons (right-click a Flow button) did.

## 0.35.992

- **Every press has the same face, and one mark means "press this now"** (not checked in game yet). "That
  countdown works on all the sub-buttons and on button 1, but button 2's key itself does not show it, and I don't
  think button 3 or 4 show it ... and the things going around the outside of the button: there are 2, the sparkly
  one and the lighter overlay. Make it indicate something."
  - **One face** (`Modules/Rotation/PressFace.lua`): each button's own picture and each small icon beside it now
    has the same parts: the picture, the time left, the game's cooldown sweep, the thin bar of what it's waiting
    for (mana, rage or energy against its cost, draining away until you can cast), your cast's progress along
    its bottom edge, and the sparks. Buttons 2, 3 and 4's own pictures had no waiting bar, and 3 and 4's weren't
    greyed while they couldn't be cast: they are now.
  - **The cast bar is where the spell is.** While you cast or channel, the bar along the bottom edge is on every
    press that holds that spell, as on the game's own action buttons, not always on buttons 1 and 2. A cast no
    Flow press holds (from your own bars, the hearthstone) shows on button 1's picture as before.
  - **One mark: the sparks.** They run round one picture at a time, the fight spell to press next, on whichever
    button or small icon holds it, and only when pressing it will cast (off cooldown, paid for, its dot not still
    on your target). Before, three things went round the buttons: the sparks (buttons 1 and 2, whenever what
    they showed wasn't greyed out), a lighter glint (for looks only, it meant nothing), and since 0.35.983 an
    orange ring or edge on the fight spell to press next. The orange ring is gone (the sparks took its job), the
    glint is off unless you tick "A glint round the Flow buttons' edges" (Flow Settings, On your screen), and
    the two ticks for sparks and ring are one: "Sparks on the fight spell to press next" (Flow Settings, Your
    easy key; a button's right-click menu). The green ring on the press you're holding and the gold one on
    Flow's advice stay as they were.
  - **The swing timer stays one icon** beside button 1: a swing is your weapon's, the same for every spell, and
    the game doesn't draw it on its action buttons either, so it isn't repeated on every press.
  - A press whose face lacks a part is listed in Flow Problems (kind "press"). `/flow buttons situations` and the
    diagnostics say how many faces there are. Two functions nothing called are gone (`BB.FillTooltip`, `X.Pick`).

## 0.35.991

- **Flow Buttons shows and edits every button for any situation** (not checked in game yet). "See what's
  assigned for each mode, and maybe a toggle to see all of them: 'I'm in cat form and in combat: what all the
  buttons look like'. Then change any or all of them, copy that to another mode ... a reset to default."
  Right-click a Flow button, Edit buttons: under the keys there's now a line, **Situation**. Its button names
  the one the Casts column shows ("Cat Form, in a fight (now)"); click it to pick another, and the column
  shows every button's key and presses for that one, with yours edged in orange. Click a press to choose its
  spell for that situation: the spells you can cast there come first, the others after in grey. **Copy to...**
  gives another situation the same choices ("I'm in Bear Form, copy Cat Form"). **Reset...** puts this
  situation, or every one, back to Flow's default. **All situations** opens a list under the window: every
  situation on a line with all its presses; click a line to show it above. Button 1's key stays Flow's own
  pick. In a fight a change of form still changes only button 1; buttons 2 to 4 keep the table of the
  situation you pulled in (docs/BUTTONS.md says why).

## 0.35.990

- **One rule for what a press casts: your choice for the situation you're in, else Flow's default**
  (not checked in game yet). "Understand those cases, document them and make them clean ... reduce the
  conditions so it's very predictable what happens." A situation is two things you can name: your form (No
  form, each form or stance on your bar, and hidden by Prowl or Stealth as its own) and whether you're in a
  fight. A druid has twelve, a warrior eight, a class with no forms two. A spell you give a press is for one
  situation. Before, a press could have a spell for "Always", for a form in any situation, for a situation in
  any form, and for both, and the most specific one that could be cast won, falling through the others: four
  places to look, and no telling which was in effect. Those wider choices are written out once into every
  situation they covered (a form you learn later gets them when it first shows), so nothing you set is lost.
  Hidden is new as its own: what you give a press while prowling no longer has to be the same as Cat Form's.
  A click on a press in Flow Buttons now opens its spells for the situation you're in, straight away.
  `/flow buttons situations` says which one that is and where you chose something. Every condition Flow reads
  to fill a button, before and after, is listed in docs/BUTTONS.md.

## 0.35.989

- **A Flow button never shows a spell its key won't cast** (not checked in game yet). "It's showing me
  Ferocious Bite on E ... I'm smashing it, and nothing happens. It will not cast." The fight was pulled from
  Prowl. At the pull Flow keeps a key from holding a spell that would drop your form, and it counted stealth
  as a form: every spell but Prowl "would drop your stealth", so E's key was left empty for the whole fight
  (a key can't be changed once a fight starts), while the icon kept showing Ferocious Bite. Now stealth
  doesn't empty a key (the first hit ends it anyway; only a real form or stance is kept), and a button's
  picture is read from what its key is set to cast, never worked out apart. If the two ever differ, the
  button shows what the key casts and Flow Problems gets a "press" line.

## 0.35.988

- **Your fight presses stay where they are, and each kind of spell has its place** (not checked in game yet).
  "In the middle of the fight E becomes Rake, and that's really bad": prowling, Flow took the cat's order from
  the prowl list (Ravage and Shred at the front), and since 0.35.983 the presses were dealt by place in that
  order, so one spell more moved every press along. Now every fight spell has a kind, the same for every class:
  button 1's key holds your opener, then your builder (Ravage, then Claw); its Shift and Ctrl the debuffs you
  keep up (Rake, Faerie Fire, Sunder, curses, dots); button 2's key, Shift and Ctrl your finishers (Ferocious
  Bite, Rip, Eviscerate); then fillers, interrupts and holds on the easy presses left; and the rare ones
  (getting away, staying alive, closing in: Dash, Cower, Feral Charge) on Alt and Ctrl + Shift, never Ctrl.
  Each spell keeps its press from then on: one you learn takes a free press, prowling changes only button 1's
  key, and nothing moves in a fight. Each press's tooltip says what kind of spell it is.
- New in Flow Settings, Easy keys: **"Keep my fight presses where they are"** (on). Untick and tick it to lay
  them out afresh.
- A spell your form can't cast (Feral Charge: "Requires Bear Form") is on that form's presses only; the
  diagnostics' "fight order" names it. Cat Form gets Feral Charge (Cat) and Shred on its presses.

## 0.35.987

- **Every Flow window and bar in the Flow menu's Windows** (not checked in game yet). "We now have a cooldown
  bar and a buff bar, and those should be showing up under the windows on the Flow context menu": the list was
  written by hand and every bar added since was missing. Now each window and bar puts itself there: the windows
  you open by hand (Settings, Improvements, Professions, Quest Log, Talents, Banker, Seller overrides, Buttons,
  Look, Deaths, Whispers, Feedback), a line, then a tick for each bar (Tracker, Meters, Cooldowns in a row, Your
  Buffs, Info Bar, Unit Frames). A tick is the very switch Flow Settings and the bar's own right-click use, and
  the bar shows at once. Views that open from somewhere else (Flow Auctions, Flow Seller, Flow Dungeon Map, ...)
  stay out on purpose; a self-test now fails when a new view is in neither list.
- **Six self-tests that failed on 0.35.986, fixed:** Flow Unit Frames wrote 2000 as "2.0k" (now "2k", and
  "3m"); "the names are read ... a search waits for a pause" failed by a rounding hair (10.2 - 10 is just under
  0.2: the wait now has a hair of room); the Prowl test read the character playing through the new fight order
  (0.35.983) instead of its own stand-in druid; the perf test read the game's whole heap, which the collector
  can empty mid-part (it now reads a heap of its own); the Flow Info Bar test turned labels on for the whole bar
  before checking one item's label; and two help lines (`/flow paths`, `/flow reveal`) had a pipe the chat
  window reads as a colour code.

## 0.35.986

- **Every place a quest's mob can be, at once, and the path it walks** (not checked in game yet). "I need to see
  all the areas that this guy's in. It just keeps shifting": for the step you're on, and the one you point at
  in the Flow Tracker or Flow Router, the world map and the minimap show every spot of it: the spot the arrow
  goes to as before, the others as smaller pins, and the ones you've been to without finding it greyed. A mob
  the quest data says walks a path gets its path drawn, with chevrons the way it walks; many spots get one
  outline round them all. Near a patrol the arrow goes to the nearest point of its path ("On its path: 120 yd")
  instead of hopping from end to end. The tooltip says "Rok'Alim the Pounder (elite): seen at 2 places ..."
  and how many you've checked. `/flow mob <npc id>` says what the quest data has for a mob; diagnostics
  "area spots" add its spawns, waypoints and the drawing used.

## 0.35.985

- **The feature list, the CurseForge page and the release checklist cover everything to 0.35.984.**
  For players reading about Flow; nothing changes in play. docs/FEATURES.md gains the features of
  0.35.954 to 0.35.984 (287 lines, newest first in each group) and a "To decide" section of what
  looks like two features doing one job; README and docs/CURSEFORGE.md say what is new lately;
  docs/RELEASE-CHECK.md has a section 0d for what landed besides the pull requests (110 boxes in all).

## 0.35.984

- **A collect step names who drops it, and the arrow, minimap dot and world map point at the same spot**
  (not checked in game yet). "It says elite Test of Strength 0/1 Fragments of Rok'Alim ... I went to where
  I dropped the dot. I don't see anybody here. The arrow is telling me to go another 480 yards versus the
  map. The mini map has the dot right here." For every quest:
  - a collect objective whose item drops from mobs starts with them: `Kill Rok'Alim the Pounder (elite) for
    Fragments of Rok'Alim 0/1` (it was `[Elite] Test of Strength: 0/1 Fragments of Rok'Alim`). Several mobs:
    the one or two that drop it most, then "or others"; elite, rare elite, rare and boss are said. The quest
    log's own words are in the step's tooltip ("Quest log: ...");
  - one named mob seen at a few places says so in the tooltip ("is at one of 2 places it's seen"), and when
    you've stood at one a while with nothing there the arrow says `Not here: the next place it's seen, 480 yd`;
  - why they differed: in a quest's area, once a group of spots was worked (20 seconds there with no fight
    and nothing looted), the arrow went on to the next group, but the minimap dot and the world map's pin
    stayed on the route's spot, the one you stood at. Now all three use one choice (`N.LeadSpot`), the spot
    of the next group the arrow goes to;
  - the diagnostics' new "--- area spots": each spot of the step you're on, which of the arrow, minimap and
    map use it, and whether you've been there.

## 0.35.983

Your fight spells in priority order across your easy buttons, the press to use next ringed, your pet
sent as you cast (if you want it), and the first-time set-up fixed. None of it checked in game yet.

- **Fight spells best first, easiest presses first.** With Fight on two buttons (Q and E), your fight
  spells now go Q, E, Shift + Q, Shift + E, Ctrl + Q, Ctrl + E, then Ctrl + Shift and Alt: the
  highest priority on the easiest press. Before, a new warlock had nothing on Q and its spells dealt
  by name onto button 2. Button 1's key holds your first fight spell for the whole fight. A spell you
  gave a press stays there. The druid's forms and the paladin follow the same rule. *Flow Settings,
  Easy keys: "Fight spells in priority order across your Fight buttons" (on).*
- **Button 1's key always casts, for every class.** Hunters, mages, priests, rogues, shamans,
  warlocks and warriors (whose first rotation is still off by default) now get their buttons and
  button 1's key from their class's list, instead of an empty key. Those lists are first guesses: the
  tooltips say "not checked in game yet".
- **The press to use next is ringed in orange.** In a fight, or with an enemy targeted, the first of
  your fight spells you can cast now is ringed on its button: a damage over time still on the target
  steps aside, a spell on cooldown waits. *Flow Settings, Easy keys: "Ring the fight spell to press
  next" (on).*
- **Warlocks, priests and hunters: their damage over time spells** (Corruption, Curse of Agony,
  Immolate, Shadow Word: Pain, Serpent Sting) are in their first rotations now, each only while it
  isn't on the target.
- **Your pet goes as you start to cast** (warlock, hunter; off until you tick it). Button 1's own key
  runs a macro of the game's ("Flow Pet": `/petattack`, then the key's spell), so the pet starts with
  your cast instead of after it lands. Flow also measures how late your pet starts and, if it keeps
  starting after your first spell lands, says so once in Flow Improvements. *Flow Settings, Easy keys:
  "Send my pet as I press button 1's key (not checked in game yet)".*
- **First-time set-up:** the guide offers 1, 2, 3 **and 4** buttons, each saying what it does. Once
  you've picked and bound your keys, every button you picked shows straight away (until your first
  fight is over), and one line says what button 1's key casts, or what to do if it has nothing.
- Diagnostics: "fight order" (the order, where each press goes, what's ringed) and "pet" (the macro,
  the pet bar, how late the pet was in each pull).

## 0.35.982

- **Every spec's upgrade mark has a picture** (not checked in game yet). A warlock's or priest's marks on
  items were plain green, red and blue squares: only paladins and druids had spec icons. Now each spec shows
  the game's own icon for its talent tree where the game gives one, else an icon of the spec's signature
  spell (Shadow Word: Pain for Shadow, Greater Heal for Holy, Death Coil for Affliction and so on), and a
  role your class hasn't got shows a sword, a heal or a shield. The same pictures are in tooltips, Flow Boss
  Drops and gear sets. The diagnostics' "spec icons" says where each one came from.

## 0.35.981

Fixes from the review of pull requests 62 to 77 (none of it checked in game yet). The entries
below say how each one ships; this is what the review changed.

- **Nothing new is on by itself.** Flow Info Bar, Flow Unit Frames, Your Buffs, the macro icon
  search, the minimap frame's markers, the only-line pick at an NPC, the "Used in" tooltip lines and
  the profession arrow's echo are each off until you tick or choose them, and say "not checked in
  game yet". With them off Flow does nothing for them: no frames, no hooks, no timers.
- **Your choices stay yours.** Flow Improvements stays on (a new tick turns it off); the faint needle
  and the small profession arrow beside the main one are back as they were, the echo is one more
  way; a job can still be on several buttons unless you tick "one button only"; the minimap's rim
  arrow is as before unless you tick a marker.
- **One of each.** The group finder's tab is one of Flow's tabs on the game's windows. Flow Dungeon
  Quests takes its bosses and run times from the same record the chat line uses. "Almost" in Flow
  Batch counts your bank and what you can smelt, as Flow Crafting Plan does. The only-line pick and
  the shop pick are one decision. Flow Info Bar reads durability, bag room and experience from the
  parts of Flow that already knew them, and its items are a registry (`infoBarItem`).
- **Windows.** Flow Dungeon Map and Flow Dungeon Quests are on one layer through Flow's own window
  stacking; Flow Buttons and Flow Feedback join it too.
- **Safer.** Flow Info Bar no longer opens the game's windows from a click, and moves the game's
  frames only under its own tick. The macro icon search never redraws the whole macro window, and
  puts the game's list back when turned off. Flow Unit Frames leave the game's frames alone unless
  you tick "hide the game's own". A self-test no longer stands in for the game's quest tracking (it
  would taint it for the session). The only-line pick never picks a line saying unlearn, reset,
  forget, bind or home. Settings import shows every change before Apply.
- **Flow Look's key on button 3 or 4** keeps that button's other spells on the same presses in a
  fight as out of one, and the key does nothing (not the game's own binding) when there is no name.
- **Help lines that lost letters in chat** (`on|off|reset` read as "onoffeset") are written with
  commas and "or", everywhere.
- **Self-tests** that failed on a new level 1 character (a route test that went by your level, the
  Lower level dungeons menu, two that needed the hearthstone's item loaded) no longer depend on it.

## 0.35.980

- **Flow Unit Frames** (off until you tick it in Flow Settings, On your screen; not checked in game
  yet). Flow's own frames for you, your target, its target, your pet and your party: health and
  power bars, buffs and debuffs, a cast bar. The game's own frames stay unless you tick "Flow Unit
  Frames: hide the game's own", and come back exactly as they were. Move and size them in edit mode
  (drag, mouse wheel). `/flow frames on`, `off`, `reset`, `scale`, `text`, `game hide`, `game show`.
  (Thanks, BIMpossible: pull request 77.)

## 0.35.979

- **Flow Info Bar** (from Z-Flow; off until you tick it in Flow Settings, On your screen, or type
  `/flow infobar on`; not checked in game yet). A full-width bar at the top or bottom, or one you
  place yourself, with the items you pick: gold, bag room, durability, experience, the clock and
  more. Click an item for its options; right-click the bar to choose items and where it sits. A
  second tick, also off, moves the minimap and buffs down under a bar at the top.
  (Thanks, BIMpossible: pull request 67.)

## 0.35.978

- **Flow Look's key can be a job of button 3 or 4** (not checked in game yet). Tick "Flow Look's
  key" in the button's "Its jobs" menu and that button's key targets the mob your step names, as
  Flow Look's own small button did; the button wears Flow Look's picture and its other spells are
  on Shift, Ctrl and Alt. The key only: a mouse click on the button can't target. The quest you selected in the
  game or in Questie's tracker comes first (any count of mobs left), then your step.
  (Thanks, BIMpossible: pull request 76.)

## 0.35.977

- **A class's own buffs belong to the Buffs job.** A button with Buffs and "Only these jobs" keeps a
  paladin's blessings, seals, aura and Righteous Fury (forms and stealth are not buffs for this).
- **A job on one button only, if you want it.** A new tick, off: with it on, ticking a job on a
  second button moves it there. Off, a job can be on several buttons and its spells are dealt
  across them, as before.
  (Thanks, BIMpossible: pull request 63.)

## 0.35.976

- **Markers in the minimap frame's groove** (each off until ticked in Flow Settings, Finding your
  way; not checked in game yet). With Flow's minimap frame on, a small marker toward your step,
  your profession step, a party member, or the entrance of a dungeon you prepared in Flow Dungeon
  Quests. A tick makes them small arrows instead of dots (`/flow nav markers dots` or `arrows`).
  With a tick off, the ring and the rim arrow are exactly as before.
  (Thanks, BIMpossible: pull request 66.)

## 0.35.975

- **The profession arrow can be an echo of the main arrow** (not checked in game yet). One more way
  to show it: a violet, see-through copy behind the main arrow that tucks under it when the two
  point nearly the same way and slides out below otherwise. Choose "Echo of the main arrow" in the
  profession arrow's right-click menu, in the Flow menu under Route, Profession steps, or with
  `/flow nav profarrow echo`. The faint needle and the small arrow beside the main one are as they
  were.
  (Thanks, BIMpossible: pull request 64.)

## 0.35.974

- **Your Buffs** (from Z-Flow; off until you tick "List my buffs and their time left" in Flow
  Settings or type `/flow buffs on`; not checked in game yet). A plain list under your player frame:
  the buffs on you with the time left, soonest first, at most 7 rows and then "+N more". In a fight,
  while the game hides what a buff is called, the rows stay and keep counting down. Move it in edit
  mode. What is due to be cast again is still the self button's job.
  (Thanks, BIMpossible: pull request 68.)

## 0.35.973

- **What you're missing for recipes you know.** Flow Batch has a section under Make, "Almost: what
  you're missing": recipes at most two kinds of material short, or short only of things a vendor
  sells, with how many and who sells it. A tick (off; not checked in game yet) adds "Used in" lines
  to a material's tooltip.
  (Thanks, BIMpossible: pull request 73.)

## 0.35.972

- **Flow Dungeon Quests shows this visit and your runs** (from Z-Flow): the bosses you've beaten
  this visit, your last run there and how long your runs take, each on its own line. A dungeon
  you've never run shows nothing.
  (Thanks, BIMpossible: pull request 70.)

## 0.35.971

- **An NPC with one line can have it picked** (off until ticked in Flow Settings, Loot and selling,
  or `/flow onechoice on`; not checked in game yet). A banker, trainer, flight master or auctioneer
  whose window holds exactly one line has it picked, so the service opens at once. Not with Ctrl or
  Shift held, not with a quest there.
  (Thanks, BIMpossible: pull request 75.)

## 0.35.970

- **Settings as a line of text** (from Z-Flow). `/flow export settings` shows your on/off ticks as
  one line to copy; `/flow import settings` opens Flow Settings Import, where a pasted line lists
  every tick it would change before you press Apply. On/off ticks only: not sliders, choices, keys
  or where windows are.
  (Thanks, BIMpossible: pull request 71.)

## 0.35.969

- **A search box on the macro icon window** (from Z-Flow; off until ticked in Flow Settings, On your
  screen; not checked in game yet). Type part of the name of a spell you know or an item in your
  bags; All, Spells and Items filter.
  (Thanks, BIMpossible: pull request 69.)

## 0.35.968

- **A Flow Dungeon Map tab on the group finder.** Click it for Flow Dungeon Map. "Flow buttons on
  WoW's windows" turns it off with the others.
  (Thanks, BIMpossible: pull request 65.)

## 0.35.967

- **Flow Improvements off means off.** With it off nothing is said in chat by itself either
  (`/flow advice` still lists it). It stays on unless you turn it off: a new tick in Flow Settings
  (On your screen) and in the ! button's menu, or `/flow advice off`.
  (Thanks, BIMpossible: pull request 72.)

## 0.35.966

- **Flow Dungeon Map and Flow Dungeon Quests share one layer.** The map covered the quests window
  with no way to raise it; now clicking either brings it to the front.
  (Thanks, BIMpossible: pull request 74.)

## 0.35.965

- **`/flow spec` leads with your own spec.** A Protection paladin reads "your spec: Protection; Flow
  plays you as this", with the fastest levelling spec as a note, and where to see your talents
  point by point.
- **Self-tests no longer depend on your character** (your form, your heal spell, a flight you are
  on, a saved "Upgrades only").
  (Thanks, BIMpossible: pull request 62.)

## 0.35.964

- **For contributors: one pull request for all your work.** Don't split it by feature: the maintainer prefers
  one large pull request to several small ones. One branch, as many commits as you like, a line under
  `## Unreleased` for each change; while it's open, push more commits to it rather than opening or stacking
  another (CONTRIBUTING.md, docs/ASK-CLAUDE.md; docs/MERGING.md says how one large pull request is merged).
  Nothing changes in game.

## 0.35.963

- **Flow Meters can be hidden.** Right-click them: under Show there's now **Hide**, beside Show in
  combat, Show in group and Always show. Hidden, they stay hidden in a group, in a fight and at a
  training dummy, through reloads. The Flow menu's Meters tick (Flow windows) goes with it: unticked
  exactly when they're hidden; tick it and they're back, always shown; untick it to hide them. With
  "in combat" or "in group" chosen the tick is on, and its tooltip says when they show. To get hidden
  meters back: that tick, or `/flow meters on`. A dungeon run is still recorded while they're hidden.
  Not checked in game yet.

## 0.35.962

- **Judge the drops for every spec you play** (not checked in game yet). "Judge the drops for should allow the
  user to check boxes for each spec in case they play more than 1." "For:" on Flow Dungeon Map's boss list now has
  a tick box for each of your class's specs: tick any number (one always stays ticked). A drop counts as an
  upgrade when it's better than what you wear for any ticked spec, and the Upgrade column, the tooltip, Flow Boss
  Drops and the Flow Tracker in a dungeon say for which ("+12.0 Cat, +4.0 Restoration"). "Upgrades only" follows
  the same rule. Your ticks are kept per character; they start at the spec you picked before, or the role Flow
  plays you as.

## 0.35.961

- **A self-test no longer fails on a new character** (nothing changes in play). Since 0.35.952 a recipe you
  learn at a trainer takes its materials from the recipe book when the book has them; the test "recipes:
  learning one at a trainer clears its step" still asked for "materials not read yet", so it failed wherever
  a book had the recipe. The test now checks the rule on tables of its own, and learning one recipe fills
  only that recipe.

## 0.35.960

- **The arrow's "Quicker:" line can say "cast, ride, then fly".** The route already knew that a
  druid can cast Teleport: Moonglade, take the druids' flight to Thunder Bluff (or Rut'theran
  Village) and fly on from there, but the line beside the arrow couldn't offer it: someone who
  carries you wasn't one of the ways it weighed. Now it is, priced the same way the route prices
  it: "Quicker: cast Teleport: Moonglade, then talk to Bunthen Plainswind (the druids' flight to
  Thunder Bluff), then fly from Thunder Bluff to Orgrimmar". `/flow transit` lists who carries
  you. Not checked in game yet.

## 0.35.959

- **A zone's level range is the game's own when the game gives one** (not checked in game yet). The level range
  on the world map's zone card and on the Flow Router's zone rows was a list typed in from Classic. Flow now asks
  the game first and uses the list only where it has no answer; whether this client answers at all is in the
  diagnostics ("zone levels"), with every zone where the two differ.
- **A list of what else in Flow is typed in and could come from the game** (`docs/DATA-SOURCES.md`): riding and
  mount prices, trainer spells, profession tiers, vendor prices, fishing, inns and more, each with what could
  replace it and a recommended order. A report: nothing else changes yet.

## 0.35.958

- **Flight connections are checked, and the doubtful ones aren't flown over by guesswork.** A few
  saved flight routes looked wrong ("Kargath to Undercity" and "Crossroads to Camp Mojache" as one
  hop). Whether they are isn't known yet: Flow saved exactly what the game answered at the flight
  map. So Flow now checks each answer two ways. The game says where every hop of a route starts
  and where it ends: they have to join up. And when you fly one connection, it should take about
  as long as a straight flight. A connection that fails either is unconfirmed: Flow still flies a
  route its own flight map showed, but no longer chains other flights through that hop. Nothing
  changes for connections that pass, or for ones saved earlier until their flight map is opened
  again.
- The diagnostics' "flight routes" now say when each of your flight maps was read and whether it's
  fresh enough to say "no flight", how each connection was read, which are unconfirmed and why,
  and each connection you've flown with its time against a straight flight. Not checked in game yet.

## 0.35.957

- **A dungeon's levels are the game's own now** (not checked in game yet). "Our dungeon levels don't align with
  what the game shows." Flow had no level written down for any dungeon: it took the levels of the dungeon's
  quests from Questie (and of its wings' bosses), so one level 1 quest made it "Blackrock Depths 1-60", and a
  dungeon with no quests had no level at all.
  - Flow now asks the game: the group finder's own list first, then the older dungeon list. It only reads them,
    a few a frame after you log in, never in a fight.
  - What the game said is kept, so a dungeon it doesn't list for you today still has the game's levels, and it
    can be shared with every Flow player (`/flow places share`; game facts only).
  - Only when the game has never listed a dungeon does Flow fall back to its guess from the quests, and the
    row's tooltip says it's a guess.
  - The Dungeons menu, Lower level and finished dungeons, and Flow Dungeon Quests' list all use the same answer.
  - `/flow dungeonlevels` lists every dungeon with the game's levels, Flow's guess and which is used. The same
    list is in the diagnostics, and a difference is noted as a problem. Which of the game's two pairs of numbers
    (its limits or its suggestion) matches the list you see isn't known yet: the list prints both.

## 0.35.956

- **Every buff of yours that's off is on its button's key, one after another, and so is one your group
  lacks** (not checked in game yet). "Button 4 (buffs) seems to switch to pow buff when it is down, but it
  doesn't switch to thorns ... it should show thorns when it is off. It should also show me to buff my
  party members when any one of them within casting range are missing my buff."
  - Why Thorns didn't show: only the first buff that was off was handed to the buttons, so with Mark of
    the Wild and Thorns both off they knew of one. And a buff that was due went back to its own press
    (Ctrl, a small icon) while the key stayed Remove Curse. Now each buff that's off is due, the first
    takes the key of the button with the Buffs job, and the next takes it once that one is cast. When
    they're all on, the key's own spell is back. For every class.
  - A cure for a poison or curse on you keeps the key; the buff shows on another press until it's gone.
  - Out of a fight, a buff someone in your group near you lacks takes the key the same way, cast on
    them (Flow already worked this out; it sat on a small icon). Someone with the group version (Gift of
    the Wild) or a stronger one the game refused yours for is left alone. Where the game hides their
    buffs, Flow goes by what you cast on them. Not in a city or inn, as before ("Target button buffs
    your group" in Flow Settings, In a group, still turns it off).
  - A buff nobody presses for half a minute still goes quiet, as any button does.
- **Food and drink on a class whose rotation isn't in use.** Flow's own check ("food was offered but no
  button on screen showed it") fired 56 times on a level 1 warlock. With a class's first rotation left
  off nothing worked out healing up for the buttons at all, while the check worked it out on its own.
  Now it's worked out with or without a rotation.
- For the diagnostics: "your buffs" lists each buff, on or off, due or why not, and how often the game
  showed or hid other people's buffs; "rest after a fight" says whether a rotation was in use and whether
  the buttons were ever given the food.
- Two self-tests that failed on a character who isn't a druid no longer depend on who is playing.

## 0.35.955

- **For the diagnostics: a Lua error in Flow really is kept with who called it now** (not checked in
  game yet). An error in a small helper with 58 callers ("Nav.lua:32", twice on 0.35.935) named no
  caller, so 0.35.938 made error records keep the lines they were called through. The error hasn't
  come back. Checking whether the record would have worked found that on a developer install it
  wouldn't: everything Flow runs often is timed there, and the timing caught the error and raised it
  again from its own line, so the record would have read "called through" the timing and nothing else.
  - The callers are now read where the error happens, before it's raised again.
  - An error in one of Flow's event handlers was only printed in chat. It's on Flow's problems list
    now too, with its callers.
  - The cause of the Nav.lua:32 error itself is still not known. If it comes back, its record will
    name the caller.

## 0.35.954

- **In a party, Flow no longer blames its route planner for your party's shared route** (not checked
  in game yet). On a new character in a party Flow noted "the route was asked to start with one step
  (arrived) and started with another" 125 times in an hour. The check was wrong, not the route: with
  a party the route shown is the shared one, which asks the planner nothing, and the check compared
  it with the last thing asked of a plan of your own. All eight cases kept said the planner had put
  the asked step first. It's now noted only when the planner itself didn't.
- **The arrow has some give at a doorway and at the end of a trail** (not checked in game yet).
  0.35.951 held "indoors or not", but the arrow still swapped back and forth in two places, both
  decided at 12 yards exactly: at the end of a walked trail ("the trail ends here", then the trail
  again, three times in two seconds) and at the way into a building. Once at a trail's end it now
  points straight at the step for as long as that trail is kept; once through a way in, it stays
  straight on until you're 60 yards away from it again.
  - Two flips of 13 Dec aren't covered and are left as they are: a trail dropped for leading off at a
    wide angle a moment after it was picked up, and a gate passed close by. One case each.
- For developers: two self-tests added in 0.35.947 and 0.35.951 failed through their own fault (a
  list of four asked for its fifth; made-up readings that never stood still). Fixed.

## 0.35.953

- **Every feature in one list, and where to report a problem.** For players reading about Flow, not
  a change to how it plays.
  - [docs/FEATURES.md](docs/FEATURES.md) is new: every feature in one line, with where to click or
    what to type and the version it came in, newest first in each group. It was read from the code:
    255 features, 34 views, 167 commands, 149 settings.
  - The README starts with the link to file a problem or an idea, then "New lately", newest first.
    Its Commands section lists every command; it named `/flow nav northup`, which never existed.
  - `/flow help` has a "More commands" topic for 46 commands it never named (`/flow zones`,
    `/flow find`, `/flow accept`, `/flow market` and the rest), and two lines that had gone stale are
    right again (holding a modifier rings its small icon; when the self-tests run).
  - On CurseForge, each version's changelog now starts with the link to file an issue, and the page's
    description is kept in the repository (docs/CURSEFORGE.md), with the link first and the newest
    features on top.
  - For developers: docs/RELEASE-CHECK.md is the list to walk through in game before a release (81
    boxes, the risky ones first); docs/ARCHITECTURE.md's registry table gained the 13 kinds it lacked
    and no longer names `/flow diag` (it is `/flow dump`); CLAUDE.md's list of views has Flow Buttons
    and Flow Copy.

## 0.35.952

- **What you already hold comes first, and Flow stops hoarding for recipes you can't make** (not checked in game
  yet). "I also have a lot of cooking stuff, and it's like, why have we not told me to go sit down and do cooking
  stuff for a while?" Flow kept a material whenever some recipe in a profession's list took it, learned or not,
  and the skill plan only made the levelling guide's recipes.
  - The plan now makes what gives skill from your bags and bank first ("Cook 12 Soothing Turtle Bisque (Cooking
    130 to 142)"), with the bank fetch before it and spices bought on the way, at a fire or trainer on your route.
  - Recipes you hold the materials for and haven't learned: one step at the trainer, with the price. Flow reads a
    profession trainer's list when you talk to one (it never kept one before); until then one step asks you to.
  - A material for a recipe you haven't learned is kept for 20 crafts while a trainer can teach it, and not at all
    when no trainer you've seen does or it would be grey: it's sold or posted, and the reason says why.
  - A profession you haven't learned (ticked "keep for") keeps only what its guide's first 75 points take, the
    reason names the tick, and Flow Improvements says what those materials would fetch.
  - `/flow held` and the diagnostics list each material, its recipes, where to learn them and what was decided.

## 0.35.951

- **The arrow no longer goes back and forth between "straight" and "along your trail" in a doorway**
  (not checked in game yet). Flow had noted "the arrow's way for one step flipped back and forth" 90
  times. Every one kept since 0.35.936 was the same kind: the step under 50 yards away, the arrow
  straight at it, then along a walked trail, then straight again within seconds (Sovik in Orgrimmar on
  13 Dec; the Teleport: Moonglade step twice on 12 Dec).
  - Why: a step indoors gets a trail in while you're outside (straight at a cave leads on top of it),
    and a step that isn't gets the straight line once it's close. Which rule applies went by the
    game's "are you indoors", and that answer changes back and forth in a doorway or under a half
    roof.
  - Now the answer for a step changes only once the new one has stood 12 seconds. Walking in, the
    arrow follows the trail a few seconds longer before it points straight; it no longer swaps.
  - For the diagnostics: a flip's record now says whether the step counted as indoors, and whether
    the arrow was on a walking giver's path, so a flip of another kind can be told from this one.

## 0.35.950

- **Tidy up: one list for a full quest log and the quest things you hold** (not checked in game yet).
  "I'm getting lots of quests and lots of zones, and it's just getting very messy." Flow Quest Log has
  a **Tidy up** button, and `/flow tidy` prints the same list:
  - **Ready to hand in**, with who takes each and where, and what to take out of your bank first.
  - **Flow can't place**, with what your quest log says of each.
  - **Could drop**, with the reason and what dropping frees: the quest log slot, and the bag and bank
    slots its things hold. The Drop button still asks first. Flow never drops a quest by itself.
  - **Every quest thing you hold**, in your bags and in your bank, with how many and the quest it
    waits for. Point at a quest in Flow Quest Log and the panel says what you hold of it.
  - Flow Improvements carries one line while a finished quest isn't on your route or there's
    something to drop; clicking it opens the list.
- **Quests your party shares are chosen, not all taken.** A whole quest log shared in a dungeon group
  put 13 quests of five zones and levels 32 to 42 into one player's log in 21 minutes. Now a shared
  quest is accepted when it's on your route, or it's about your level (up to 3 above, 5 below), your
  log keeps more than 5 slots free, and it's a dungeon's quest or is done in a zone you've picked or
  the one you're in. Any other stays on its window for you to accept or decline, and one chat line
  says which were left and why. A quest that undoes one you're on is never taken. To take everything
  as before: Flow Settings, In a group, **Accept everything my party shares** (or `/flow questshare all`).
- **Flow Quest Log reads right in three more cases.**
  - A finished dungeon quest said "Run"; it says "ready to hand in", with who takes it and where.
  - With a custom route on (one dungeon run, say), every other quest said "not on your route now
    (outside your zones?)". It says your custom route leaves it out, and that clearing it brings it back.
  - A dungeon's quest more than 5 levels under you, a battleground's quest while battlegrounds are off
    your route, and a quest on its own 10 or more levels under you now read "Could drop".
- For developers: the diagnostics have "--- tidy" (the list) and "--- shared quests" (each quest
  shared this session, taken or left, and why).

## 0.35.949

- **Fewer hitches while you travel** (not checked in game yet). Three were still on the list of
  problems Flow notices by itself.
  - **The arrow, about twice a minute.** To price a flight Flow asks "can you fly from this flight
    path to that one?" for every pair of yours, about a thousand, and keeps the answers. Since
    0.35.943 it threw them all away every 30 seconds, whatever had happened, and worked them all out
    again in one frame. They're now kept until something is learned (a flight map read, a new flight
    path, a flight flown). This is the likely cause of the 50 ms hitch, not a proven one: the arrow's
    "way there" is now timed part by part, so the next diagnostics say if it was something else.
  - **Opening the auction house, once a session.** That is the game reading the price history's file,
    one call Flow can't spread over frames. It now has a line of its own in `/flow perf` that says
    so, and isn't listed as a problem of Flow's each session. Only a smaller history would shorten it.
  - **Planning the route** (50 ms and more, now and then): not fixed. Ordering the steps is one piece
    of work in one frame. Flow now keeps the last slow plans with what they were (how many steps,
    how many distances asked, what was asked first), in the diagnostics under "slow plans", so the
    work to spread it starts from the plans that are slow.

## 0.35.948

- **Food is back on a button after a fight, and buttons stay while you use them and go when you
  don't** (not checked in game yet). "I'm also not being told to do food anymore ... my fourth button
  seems to always stay activated ... after a battle it would keep showing for a little while, and if I
  start healing myself it keeps showing ... and some of the buttons we should be able to pick that
  they're going to stay visible forever."
  - **Food, a bandage or a drink is on the key of the button with the Rest job.** Two rules had hidden
    it wherever Rest was on button 3 or 4. Those buttons took food for "a heal kept ready" and never came
    up for it (since they learned to hide). And since each spell keeps its own press (0.35.878), food
    arrived to find only the last press free: a small Alt icon, the big one still Remove Curse. Now what's
    only there while it's wanted (food, a bandage, a drink, the campfire, a weapon stone, your route's
    thing to use) takes the button's key for as long as it's wanted; the key's own spell waits on a free
    press and is back the moment you've eaten. Button 1's key stays Flow's pick, and a key you gave a
    spell stays yours.
  - **A button nobody presses goes away after half a minute.** A button up for something that's due (Mark
    of the Wild in Orgrimmar held button 4 up for the whole visit) goes away when it has been shown 30
    seconds and you haven't pressed it. It comes back at a fight, when you leave a city or inn, when
    something else is due, when the same thing is done and due again, or when you press its key. An enemy
    targeted never counts as waiting. Flow Settings, On your screen: "A button nobody presses goes away
    after half a minute" (on; untick it and a due thing holds its button as before).
  - **Every press keeps the button.** After a fight the buttons stayed 7 seconds, and only a heal that
    landed started that again. Now any press of buttons 2 to 4 does (a cure, a buff, food, a drink), and
    a button you press at any other time stays 7 seconds from each press, so it's there while you keep
    using it. The same tick as before turns both off ("Keep the buttons up after a fight while you heal").
  - **Hide when there's nothing to do, or Always show**: on the right-click menu of buttons 2, 3 and 4,
    and in Flow Settings, On your screen ("Button 2 always shows" and so on). An always-shown button with
    nothing due shows what its key casts. Button 2's is the tick it had ("Button 2 always shows its
    key"), which now also works when button 2 has no heal of its own. Buttons are only shown and hidden
    out of a fight.
  - **The diagnostics say why**: "rest after a fight" writes down after every fight whether food was
    offered, on which button and press, or why not (not hurt by Flow's estimate, only a little hurt, a
    bandage first in your order, an enemy targeted, no food, turned off), with the estimate; food offered
    with no button on screen showing it goes on Flow's problems list. "buttons up" says when a button has
    gone quiet, was kept by a press, or is set to always show.
  - Not known from the saved data: whether, in your fights, Flow's estimate of how hurt you are reached
    the mark for food at all (your health is hidden on this game, and the log lines that would say had
    been pushed out). The new section will tell after the next few fights.

## 0.35.947

- **For developers: the self-tests at a reload should take less time, and say where it goes** (not
  checked in game yet; players never run them). They took 8.5 s of a 9.4 s reload on 0.35.945.
  - The slowest were the Flow Banker click tests, and what they share is this: a test that flips a
    selling choice makes Flow forget what it decided for every item, and the next test that fills a
    list decides your whole bags and bank again, about 1 ms an item. The answers from before a test
    are now put back after it (the tests put back what they change, so those answers hold). Each test
    still decides afresh whatever it changes itself, so nothing is checked less.
  - Whether that was most of the 8.5 s isn't known yet: 12 tests were named, 3.5 s of it. The run now
    names its 25 slowest tests, its time by area ("click 3100 ms (212)"), and how many tests forgot
    the answers and what they took together, so the next cut is made from figures.
  - Not changed: the tests still run once a version at a reload on a developer install.

## 0.35.946

- **Flow Banker's lists no longer run before the bank's things are decided** (not checked in game
  yet). After a bag change Flow decides what to do with each item again, a few each frame, and the
  lists that need every answer wait for it. When your bags changed again while that was going on, Flow
  started over with your bags only and forgot it had been asked about the bank too: the lists waiting
  ran anyway, and whatever asked next was told "not decided yet" (a self-test caught it on 0.35.945,
  with 59 things in the bank left over). Starting over now keeps the bank's things in the queue.
  - For the diagnostics: `/flow bags` says how often the verdicts were forgotten while Flow was still
    deciding.

## 0.35.945

- **A quicker way is taken by itself after 5 seconds** (not checked in game yet). "What if the auto
  accept the faster route had like a burn down timer that would auto accept after 5 seconds, so the
  user can cancel, or it'll just auto accept?" The bar under the Flow Tracker now says "Taking the
  quicker way in 5..." and counts down, with a line under it that shrinks; at zero it does what
  Take it does, and says so in chat.
  - **Keep mine** cancels it and keeps your route. **Take it** takes it at once. **Show** still draws
    it on your map.
  - It can't run out while you can't answer: it doesn't count down in a fight ("Taking the quicker
    way 5 s after the fight"), while your mouse is over the bar or while Show has it on your map, and
    it starts again from 5 after each.
  - You're not asked more often for it: one held step still gets one offer.
  - Rather be asked? Flow Settings, Finding your way: untick "Take a quicker way by itself after 5
    seconds". Then your route stays until you choose, and an offer left alone for two minutes goes
    away, as before.
  - For the diagnostics: a route changed by the countdown is recorded as that (not as your pick), and
    the "quicker way" lines count how many were taken by the countdown and how many by a click.

## 0.35.944

- **A step that sends you to someone now starts with their name** (not checked in game yet). "I'm over
  here where it says to accept Chief Engineer Scooty's quest, and I don't see him. Is he a patrol or
  something?" The step read "Accept: Chief Engineer Scooty from Sovik (for Gnomeregan) (D)": the quest
  is *named* Chief Engineer Scooty, and the one standing there is Sovik, who came last. Under the ring on
  the flight map, which shows 34 characters, he was cut off altogether ("Accept: Chief Engineer Scooty...").
  Now, for every quest:
  - a pickup is `Sovik: accept "Chief Engineer Scooty" (for Gnomeregan) (D)`;
  - a hand-in is `Azore Aldamort: turn in "Sceptre of Light"` (it was "Turn in: Sceptre of Light to
    Azore Aldamort");
  - with nobody known the quest's name is still in quotes, so it reads as a name: `Accept: "Chief
    Engineer Scooty"`;
  - a profession's quest says it the same way: `Nat Pagle: accept "Nat Pagle, Angler Extreme" (Artisan
    Fishing)`.
  The person is the first word, so wherever a row is cut short (the Flow Tracker, the Flow Router, the
  flight map) it still says who to walk to. The arrow shows the whole line, as before.

## 0.35.943

- **Flow no longer sends you by a flight you can't take, or a teleport with no way on** (not checked in
  game yet). "Flow just told me to use my Moonglade portal and fly to Org, but I don't have the
  connecting flight path!" A druid in Dun Morogh with one step left in Orgrimmar, the hearthstone ready
  and set to Freewind Post, was told "Cast Teleport: Moonglade", and in Moonglade "Fly from Moonglade to
  Orgrimmar". Two things were wrong:
  - **Which flights there are.** Moonglade's flight path is a druid's from level 10, but its only
    flights go to Everlook and Bloodvenom Post; until you've learned one of those, nothing joins it to
    your other flight paths. Flow went by the flight map's own mark for each place, "reachable", and on
    this game that mark only means "this flight path is yours": every flight map called Moonglade
    reachable, while none had a route to it. **Now a flight is planned only where a flight map has shown
    the route**: a route it gave from either end, or a chain of connections it drew through flight
    paths you have, or a flight you've flown. A flight map read since you last learned a flight path,
    with no route to a place, means no. Where nothing shows a flight, the trip costs the walk. (Only
    with no flight map read at either end, on data from before last week, does Flow still guess by how
    near two flight paths are.) The world map's flight lines say the same: a line between two flight
    paths of yours that nothing joins is red and says why.
  - **Which way across the sea.** Your hearthstone, a travel spell and the zeppelin were compared by the
    straight line from where each lands to your nearest step. Moonglade is 6,200 yards from Orgrimmar
    and Freewind Post 7,300, so the teleport won, though Freewind Post is one flight away and Moonglade
    was a walk through Felwood. **Now each is weighed by the way on as you can really travel it**: on
    foot by the ways between zones, by the flights you can take from there, or by the druids' own
    flight out of Moonglade (to Thunder Bluff, or Rut'theran Village), which is now counted with a
    flight on from where it lands. Here the hearthstone wins.
  - **The step says what it counts on**: "Hearthstone to Freewind Post, then fly Freewind Post to
    Orgrimmar (1 step waits in Kalimdor)", "Cast Teleport: Moonglade, then the druids' flight to Thunder
    Bluff", or "..., then 6200 yd on foot". Its details give the way on leg by leg, and for each flight
    why Flow takes it to be one. A zeppelin's or boat's details say the same.
  - In Moonglade, a step in Orgrimmar now leads you to Bunthen Plainswind (his flight, then a flight
    on from Thunder Bluff) instead of to a flight master who can't take you there.
  - Teleport: Moonglade is no longer marked as a place no flight leaves from: once you have Everlook or
    Bloodvenom Post, flying on from Moonglade is planned like any flight.
  - For the diagnostics: "flight routes" counts your pairs of flight paths by the rule that decided
    each and names the flight paths nothing joins ("Moonglade (its flight map showed routes only to
    Bloodvenom Post, Everlook: not yours yet)"); `/flow crossings` lists every way across that was
    weighed with the way on it was priced by; and a flight step the flight map turns out not to offer
    is kept as a problem by itself.

## 0.35.942

- **Shift + your key (and Ctrl + Shift + your key) work after you change form in a fight** (not checked
  in game yet). "I was just in combat casting and it would not cast my shift + bind on button 1." The
  fights before it began in Travel Form, where button 1 has nothing on Shift or Ctrl + Shift, and Flow
  only gave a modifier its key while something was on it at the pull. Going Cat Form mid-fight put
  Ferocious Bite and Rip on the button, but the game won't let a key be bound in a fight, so pressing
  them did nothing.
  - **Now a modifier key is bound whenever any form you can change to has a spell for it**: your caster
    spells, Bear Form's, Cat Form's, and Cat Form's while prowling, your own spells per form from Flow
    Buttons included. It's decided before the fight, for every class with forms or stances, and set
    again when it changes (a new spell, a spell you gave a press, the "key follows your form" setting).
  - **A modifier that has nothing on it in any form stays unbound**, so a key binding of your own on,
    say, Alt + Q keeps working. In a form where one press is empty but another form has a spell for it,
    that press casts what your key casts.
  - **After a fight you changed form in, an emptied press is really empty**: it no longer keeps the
    spell and icon the last form left on it.
  - Buttons 2 to 4 always bind all four presses, so they didn't have this.
  - **Flow checks it by itself now**: at every pull it asks the game what each of those keys is bound
    to, and a key that should press Flow's button and doesn't becomes a line in `/flow problems` naming
    the key and the forms. `/flow key test` says for each modifier whether it should be bound and
    whether it is, and each pull in the diagnostics ends with "b1 keys: S bound, C bound, A bound, CS
    bound".

## 0.35.941

- **You can see where the Need / Greed roll window comes up, and move it** (not checked in game yet).
  "I can't seem to move the roll window, where is it? how can I show it and move it?" The roll window is
  the game's own and only shows during a roll, so Flow shows a sample of its own in its place.
  - **Flow Edit Mode** (`/flow edit`) now lists "Roll window", and `/flow roll window` opens it by
    itself: a small window titled "Roll window (a sample)" stands where the game's roll window comes up.
  - **Drag the sample** where you want it. From then on the game's roll windows come up there, on every
    character. Several rolls at once still stack upward, as the game stacks them.
  - **"Game's place"** on the sample (or `/flow roll window back`) forgets your spot: the game places the
    window itself again.
  - Until you drag the sample, Flow touches nothing of the roll window. If the sample says "a guess",
    no roll has come up yet, so Flow doesn't know the game's place; drag it anyway.
  - Flow still never rolls, shows, hides or clicks the roll window. In a fight it only moves it if the
    game allows; otherwise the move waits for the fight to end.
  - If a roll comes up somewhere other than your spot, Flow notes it by itself (`/flow problems`), and
    `/flow roll window why` says what it found.

## 0.35.940

- **Flow Auctions has a Market view: the whole market in one table.** After Summary, Sell and Buy
  there is now Market. It has one row for each item you sell, have posted in the last 30 days, or farmed
  in the last week, and the columns are:
  - **Have**: how many are in your bags and bank.
  - **Price**: what a quarter of the units listed cost or less at Flow's last look (else the cheapest).
  - **Over vendor**: that price after the house's cut, less what a vendor pays. Red when a vendor pays more.
  - **Gone/h**: how many went an hour between two looks (bought or taken down). A "?" until Flow has
    looked twice.
  - **Gold/h**: what buyers pay an hour for it here. The list is sorted by this. It is the most the item
    can earn, shared by everyone who sells it, not what you alone would make.
  - **Sellers**: how many sit at the cheapest price, and after how many minutes your posts at the front
    were undercut.
  - **Farming/h**: what an hour in your best zone for it brought of this item, at today's price.

  Point at a row and the tooltip says where each number comes from. Shift-click (or Ctrl-click) puts the
  item's link in your chat line, and the mouse wheel scrolls. The view only lists: nothing is posted or
  bought from it. It fills in as you visit the auction house, so it starts nearly empty.
  On Sell, Buy and Market the Post next and Buy next buttons on the bar are a little narrower, to make
  room for the fourth word.

## 0.35.939

- **A quest chain you're in the middle of stays on your route, even when its next part is low level for you.**
  - The Cozy Sleeping Bag chain is the case: begun at level 34, its first hand-in was on the route, and the
    two level 24 parts after it would never have been offered ("Low-level quests" is off as it comes), so the
    chain would have stopped there without a word.
  - Now a quest under the low-level limit is still offered when the part before it is in your log, or you
    handed that part in within the last three days. Its step says why: "The next part of a chain you're doing".
  - Grey follow-ups of chains you left long ago stay off, as before.
- **`/flow boons`: what the game itself says about the bonuses worth a detour.** Guides say the sleeping bag
  gives +3% XP and Well Fed +5% from kills, and they don't all agree; nothing had been read from the game. Flow
  now gathers it, and changes nothing on your route yet:
  - each buff on you whose own text speaks of experience (and the bag's and Well Fed, whatever they say): its
    text, its time left, how long it lasts;
  - food in your bags whose tooltip speaks of experience or Well Fed;
  - the sleeping bag: in your bags or bank, its tooltip and cooldown, and its quest chain with each part done,
    in your log or still to take (the chain is read from Questie when it's installed);
  - what kills paid, by the creature's level and yours, with and without those buffs: the same kind of kill
    both ways says what a buff is really worth, and whether two add up.
  - The same is in the diagnostics ("xp bonuses"). To help: once you have the bag or eat a cooked dish, kill a
    few of the same creatures with and without the buff, then type `/flow boons`.

## 0.35.938

- **From the diagnostics of 12 December (on 0.35.935): the route keeps the step you reloaded on, and
  several records now say what really happened.**
  - **After a reload or login the route goes back to the step it was on.** At a reload in Undercity the
    route was "Fly from Undercity to The Sepulcher"; a few seconds later it said "Zeppelin to Grom'gol".
    The game hands Flow your quests a few at a time after a load, so the first plan had four steps and
    put one of those first, and that step was then held for a minute as "only just became first". When
    your real step came in a second later, it was never weighed. Now nothing is held first that way until
    the step you logged out on has come in (up to 90 seconds), and then it, or the flight to it, leads
    again unless another order saves clearly more. An urgent step and a step you picked still come first.
    You may still see another step for a second or two right after the load.
  - **A step that is done isn't "the route going back and forth".** Learning a flight path on the way and
    then carrying on was counted as a flip of the first step. Only two steps that are both still on the
    route and swap places count now.
  - **Cooldowns in a row: a click on a face goes through to the world again**, as 0.35.935 meant it to
    (the tooltip's hover had quietly made the faces take clicks too). A spell that is on you, such as
    Prowl while you're hidden, still shows "on" for as long as it's on you, and then its cooldown; Flow's
    own record now keeps the two apart, so being hidden no longer reads as a face that overstayed.
  - **Opening the bank no longer stalls a frame**: Flow Banker's window comes up a few frames after the
    bank's, once Flow has decided what's in it a few items at a time (it decided the whole bank at once,
    51 ms).
  - **A Lua error in Flow now says who called it.** One was recorded twice in the route's distance
    helper, which fifty-eight places use, and nothing said which. The cause isn't known yet; the places
    that could hand it a flight point, a dock or a step with no known spot now check first, and the next
    error of any kind keeps the file and line of each caller (nothing else: no names, no values).
  - Two self-tests that failed were looked at: the Flow Dungeon Map one was the test's own fault (it
    didn't allow for your "upgrades only" tick); the cooldown one had found the click problem above.
    Flow Banker's click tests, the slowest of all (5 s of a developer's reload), no longer redraw the whole
    window after every click.

## 0.35.937

- **Flow Meters can show the whole dungeon run, and who took part in it.** "I just want to see if people are
  participating throughout the whole dungeon ... maybe they have a high DPS, but they're not participating in
  a lot of fights." **Not yet checked in a dungeon:** it was built without one to run, so look at it on your
  next run and say what reads wrong.
  - **A Fight / All / Run switch** stands above the meters while you're inside a dungeon or raid: one click.
    Fight and All are what the meters showed before. Outside an instance nothing changes (the same choice is
    in the right-click menu under Counting, where a finished run can be looked at again).
  - **Run** makes every meter count your whole stay: total damage, total healing, interrupts, damage taken
    and deaths per member. DPS and HPS become the total over the run's time in combat; per fight they are
    under Fight as before.
  - **Taking part**, a list the run view adds: "3/10  15%" means in 3 of the run's 10 fights, and doing
    something for 15% of the time in combat. Whoever took part least is on top, in red when under 60% of the
    fights. Hover the meters for each member in full: "3 of 10 fights, active 30s of 3m 20s; 12.0k damage,
    0 healing, 0 interrupts". Someone who joins late is counted from the fights fought while they were in
    the group.
  - **What a run is:** one stay in a dungeon or raid. Dying and walking back in, a `/reload`, a logout or a
    step outside keep the same run, as long as it's the same dungeon within 30 minutes. Another dungeon, a
    longer break, resetting the instance or leaving the group starts a new one, and so does "Start a new run
    now" in the menu. Your last 5 runs are kept, per character; the menu lists them.
  - **Where the numbers come from:** the game's own count of each fight, the same one "This fight" shows,
    added up fight by fight, so the two can't disagree. A fight is your own time in combat. If the game hides
    a fight's numbers from add-ons, that fight is counted apart and nobody is judged by it.
  - `/flow meters run` shows the run, `/flow meters runs` lists the kept ones; the diagnostics carry them.

## 0.35.936

- **Fewer hitches around your bags and the bank, and two things off Flow's problems list that weren't
  Flow's.** From the diagnostics of 12 December:
  - **Opening your bags or the bank, and looting, no longer stall a frame.** Every time your bags changed,
    Flow forgot what it had decided about each item, and the next thing that asked (the marks on your bag
    slots, Flow Banker's lists, the Flow key's "equip this upgrade", its selling errand at the bank) decided
    your whole bag or your whole bank at once: 45 to 63 ms in one frame, twenty times in a session. Flow now
    decides them again a few each frame, and those lists wait the fraction of a second it takes. The marks
    on your slots can come a moment later than before after a change.
  - **The route is gathered again less often.** The once-a-minute refresh is skipped when something else had
    the route gathered in the last minute, and Flow Banker's look at your bags asks for a refresh only when
    it found something new. (A refresh was never one long frame: /flow perf listed each refresh's whole
    cost, spread over some 16 frames, in a way that read like one. It says so now.)
  - **"Internal mail database error" is no longer counted against Flow** unless Flow read the mailbox in the
    second before it. Flow only reads your letters, it takes nothing out of them; the one on record came
    while things were being taken out, four seconds after Flow's last read. Each one is still written in
    the log.
  - **The arrow passing through a gate isn't a "flip".** Following a trail to a city's gate, then the gate,
    then the trail on the other side was counted as the arrow changing its mind. And a trail you're
    following is now kept until you're 80 yards from it (it was dropped at 60 and only picked up again
    within 40, so it could come and go beside you). A real flip now records both ways, both reasons and how
    far the step was.
  - Checked, nothing to fix: the 183 ms on opening the auction house was the last read of the old price
    history file. The file saved since is in the packed form (0.35.930), so the next visit should be quick.

## 0.35.935

- **Flow's buttons and the cooldowns row go away when they have nothing to say, and say how long is left
  when they do.** Four reports from one evening:
  - **The cooldowns row empties when a spell is ready.** ("The cooldown thing never goes away. After the
    thing's off cooldown, I don't want it to show anything anymore.") A spell cast out of a fight could leave
    its picture standing, with no number, long after it was ready: until your next fight ended, or 15
    minutes. Now a picture stands only while its spell is cooling. With nothing cooling, nothing is on
    screen.
  - **Point at a cooldown for its tooltip.** The spell's own tooltip, and "Ready in 4 min 20 s." under it,
    kept up to date while you point. The pictures take your mouse's hover only: a click goes through them.
  - **Button 2 goes away when nothing of its jobs is due.** It used to stay, dim, showing what its key
    casts ("Button 2 always shows its key" was on unless you unticked it). That option is now off unless
    you tick it: right-click a Flow button, More for the buttons. Its key still casts the same spell while
    the button is away.
  - **A spell or item you gave a press yourself no longer keeps buttons 3 and 4 up.** (Flow Buttons: a
    press you fill in.) It counted as "something to do", so a button holding one never went away. A button
    still shows for what is due: a buff that's off, food after a fight, a cure for what's on you, or an
    enemy targeted.
  - **Every button and small icon shows its cooldown.** ("I cast Tranquility and it doesn't show the
    cooldown timer on the hot key or on the smaller buttons.") Buttons 3 and 4 had the dark sweep but no
    number, and their small icons had nothing. Now each shows the sweep and the time left, and a small
    icon greys while its spell can't be cast, as on buttons 1 and 2. Button 2 writes the time left for an
    item (a potion, a bandage) too.
  - If a button still stays up when you think nothing is left, `/reload` and tell Claude: the diagnostics
    now say which press keeps each button up and since when ("buttons up"), and what stood in the
    cooldowns row and for how long ("cooldowns row").

## 0.35.934

- **"A quicker way" asks once, not over and over.** ("I keep getting this pop-up that a quicker way was
  found ... it keeps popping up.") The bar under the Flow Tracker, shown while a step is kept first after
  your hearthstone or a flight:
  - **One offer for the step you're held to.** Before, each other step that could go first counted as a new
    offer, an offer that dipped under 300 yd and came back was announced again, and "Keep mine" was forgotten
    at every reload.
  - **"Keep mine" lasts as long as the hold does**, over a `/reload` and a logout. You're asked again for
    that step only when the new way is clearly better: it saves at least twice what the one you turned down
    did, and at least 1000 yd more (you kept yours over 400 yd shorter: the next offer needs 1400 yd).
  - **Leave it alone and it goes away** after two minutes on screen, and counts as "Keep mine". Clicking Show
    starts the two minutes again.
  - **A tick to turn it off**: Flow Settings, Finding your way, "Offer a quicker way while your route is
    held". On unless you untick it.
  - Which of these was behind your pop-ups isn't known yet (the last snapshot had no offer in its log); the
    diagnostics now say how many offers each hold made, your answer, and why none is showing.

## 0.35.933

- **Flow Dungeon Quests shows how far you are with every dungeon, and puts one on your route.** (The first
  step of making Flow's quest views work like one journey.)
  - **Each dungeon on the left has its count**: "2 of 4 done", then how many are in your log and how many you
    could get for a run at your level. It counts the dungeon's quests for you (not the ones for another class,
    race or faction). Point at a dungeon for the same in full. The counts fill in over a moment after the
    window opens.
  - **A map icon on each dungeon** opens Flow Dungeon Map on it in one click: its inside, its bosses and
    their loot, without picking the dungeon first.
  - **The dungeon you pick says two counts on two lines**: the whole dungeon ("2 of 4 done") on top, and under
    it this run ("This run: 1 in your log, 1 to pick up, about 1.4x your questing XP an hour").
  - **Three choices put it on your route**, the same three as a dungeon's menu: Off my route, With my
    questing, and Clear custom route, add this dungeon. They take the place of the "Plan the run" button
    ("With my questing" is what it did). A dungeon on your route has a tick in the list.
  - The window is a little wider for the counts.

## 0.35.932

- **What an hour of farming brings in: `/flow farming`.** Flow now counts what you loot and how long you're out,
  zone by zone, for each character. `/flow farming` lists the last 7 days (`/flow farming 30` for 30):
  - the hours you were out in each zone. Resting in a town or inn, a flight, being dead and more than 5
    minutes without moving, fighting or looting don't count;
  - what you looted there, at today's auction prices after the house's cut (a vendor's price when that's more,
    and for grey and bind-on-pickup things), and what that makes an hour;
  - where it came from: kills, skinning, herbs, mining, fishing, chests, and the coin you looted;
  - the three things that brought most.
  It counts from this version on. Time is kept by zone: Flow can't say which minutes were the skinning.
- The diagnostics carry the same list.

## 0.35.931

- **Changing your route yourself is never counted against Flow.** When you pick a step, choose another
  order, or add or remove lines of your custom route (a dungeon run, say) after logging out, or while
  heading somewhere, the route follows your choice and Flow no longer records it as a promise it broke.
- The diagnostics' "logout and login" section says why the first step changed at a login: your own
  choice, a hold that had run out, a rule of the route (urgent, clearly quicker), or the step being done.
  It also shows your route's order and custom route at logout and now.

## 0.35.930

- **Fewer stutters.** Four things that froze the game for a moment now spread their work over several frames, or
  do less of it:
  - **Opening the bank**: Flow's marks on the bank's slots fill in over a few frames instead of all in one
    (up to 54 ms).
  - **Joining your walked trails** (after login, and every 300 new points) is done a few milliseconds a frame
    (it took 100 ms and more). Walking isn't recorded on that continent for the moment it takes.
  - **Opening the auction house**: the price history is saved packed (each item's prices as one line), so
    the game reads it much faster the first time each session (190 ms). Your history is packed as it is the
    next time you reload or log out; nothing is lost.
  - **Flow Banker's look at your bags** for the bank step happens in two later frames, never while the route
    is worked out, and waits until you're out of a fight (up to 67 ms).
- **A leftover's line in Flow Improvements** opens the item's tooltip even when the game hadn't loaded that
  item yet: Flow asks for it and shows it as it arrives.
- Three self-tests that failed on 0.35.924 are fixed (the tests were wrong, not Flow): the one about how much
  memory a timed part made, the leftover's tooltip, and the Flow Seller row's tooltip.

## 0.35.929

- **Every dungeon at your level is in the Dungeons menu.** The list (right-click the Flow Tracker, or the
  arrow's menu) stopped after 6, so with 10 at your level some never showed: Scarlet Monastery was one of
  them. All of them are listed now, and so is `/flow dungeons`.
- **A dungeon or wing with no quest for you is listed too**, instead of vanishing: "Scarlet Monastery
  Library 34-38: no quests for you". Point at it for why (for later, another faction's, a long chain);
  click it to send the arrow to its entrance or add it to your custom route: its entrance is the step.
  Lower level ones (The Hall of Thanes for a Horde player in their 30s) are under "Lower level and
  finished dungeons" the same way.
- **Each dungeon says its level and where its door is**: "Scarlet Monastery Graveyard 32-34: ...
  (Tirisfal Glades, northeast of Brill)". A wing's level counts its bosses as well as its quests.
- The diagnostics now say, for every dungeon, whether it's listed and why not.

## 0.35.928

- **Flow Dungeon Map in one press, on the quest you need next.** Inside a dungeon the Flow Tracker has a map
  button on its title bar and a **Map** button on the dungeon's line: click either to open Flow Dungeon Map,
  click again to close it. It works in a fight.
- **A key for it**: "Flow Dungeon Map" is on the Flow Key Bindings panel (`/flow bind`: point at it and press a
  key) and in the game's own Key Bindings, under Flow. The key opens and closes the map, in a fight too.
- **The map opens on your next quest there**: a bar across the top says it and what's left ("Next: Blueleaf
  Tubers  3/6 Blueleaf Tuber"), and, when Flow knows, the boss that drops what it needs or that it asks you
  to kill. That boss is lit in the boss list (scrolled into view) and on the plan; the quest's marks are lit
  and the others dimmed. Click the bar for Flow Dungeon Quests.
- **Map on each quest in Flow Dungeon Quests**, and Shift-click on a quest's line in the Flow Tracker, show that
  quest on Flow Dungeon Map.
- Fixed: inside a dungeon the Flow Tracker's title said "updating route..." while the route was being worked
  out, instead of where you are ("in Razorfen Kraul, 2 to do").

## 0.35.927

- **The route keeps its word over a logout.** Flow told you to hearth for a step, you hearthed and logged
  out, and the next day it sent you somewhere else: the two hours a hearthstone trip is held for ran on the
  clock while you were logged out. Now a hold counts only time in game, so the step you hearthed, flew or
  sailed for is still first when you come back.
- **The step first when you logged out stays first when you log in**, under the same rule as while you
  play: another step goes first only when it's clearly quicker (and a trip you spent your hearthstone on
  needs much more than that), or when something urgent comes up (full bags, broken gear). The step you'd
  arrived at is held again after a long logout too, if you're still there.
- The diagnostics have a "logout and login" section: what was first when you logged out and why it was
  held, what the login did with it, and what's first now. A step that lost its place at a login is a
  broken promise of its own kind ("login"), so it can't happen again unnoticed.

## 0.35.926

- **Flow now comes with a recipe book of 1,688 recipes and their materials**, read from WoW: Forever's own
  profession windows (Forever's new recipes too, such as the housing crafts). A recipe of yours whose
  materials Flow couldn't read takes them from it, so it can be planned and made without opening that
  window again. Your own windows still come first.
- Share your recipe book with every Flow player the way you share places: `/flow places share`, then
  ask your Claude "share my Flow places" (docs/SHARE-PLACES.md). Only recipes and their materials go
  out, nothing about you.

## 0.35.925

- **Flow Batch lists nothing to make in another player's profession window.** With a linked Cooking window
  open it listed your own Cooking recipes, and Make couldn't start them there.
- The self-test of the Flow tabs on game windows no longer fails after you've opened a profession window:
  it clicked Flow Batch's tab at the reload with no profession open, where Flow Batch rightly stays shut.

## 0.35.924

- **Clicking a profession another player linked in chat no longer saves their recipes as yours.** Flow read
  every profession window as your own, so a linked one would have replaced your recipes with theirs and
  kept their materials for you. Flow now asks the game whose window it is (and, where the game can't say,
  goes by whether you have that profession at that skill).
- **A recipe book for all your characters.** Every profession window you open, your own, the recipes
  you haven't learned yet, and anyone's linked profession, teaches Flow what each recipe is made from.
  A recipe of yours whose materials Flow couldn't read takes them from the book, so plans, Flow Batch and
  the crafting margins can use it. Open linked professions freely: the more you open, the more it knows.
- The diagnostics' "recipes read" section counts the book and says whose the last window was and what
  the game's calls answered.

## 0.35.923

- **What sells, and how fast: `/flow market`.** The game shows listings, never purchases. Now Flow compares each look at an
  item with the one before at the same auction house: the units gone from each price were bought, or taken down.
  While the auction house is open, Flow looks up what you have for sale and what you hold again every 5 minutes
  (at most 15 items, and not while you search yourself), and looks minutes apart are nearly all purchases. A tick
  box under Loot and selling turns that off. `/flow market` lists, item by item:
  - how many units went an hour, and over how many hours of looks;
  - how many sellers list at the cheapest price, and within 5% of it (a count: no names are kept);
  - for your own posts of it: how many sold within a day, how soon the first sale came, and how soon someone
    listed under you (`/flow posts` shows it for each post).
- The diagnostics carry the same list, so a report shows what sells.

## 0.35.922

- **A recipe Flow saved with no materials is no longer taken as made from nothing.** Blacksmithing and
  Mining recipes read by an older Flow (Copper Rod, Rough Sharpening Stone, Smelt Copper and three more)
  were saved with an empty list of materials. Now a recipe whose materials Flow doesn't know is marked as
  not fully read, so plans, Flow Batch and the crafting margins leave it out until you open that
  profession's window again, which reads it afresh. A recipe learned at a trainer is marked the same way
  until you open the window, and a later read that comes back short keeps the materials read before.
- The diagnostics have a "recipes read" section: each profession, when and how its window was read, and
  the recipes whose materials are missing.

## 0.35.921

- **Flow Auctions posts only from a price it read at this visit.** On 5 December seven Medium Hide went up at
  3.93s from a price Flow had read 19 hours before; its own look-up of the item came back 18 seconds later
  with 4.88s as the cheapest. Now, when Flow's price for an item is older than this visit (and over 15
  minutes old), a click on Post or Post next looks it up first and says so: "Flow's price for it is from
  19 h ago: looking it up now, click again in a moment". A price you typed yourself is posted as you set it.
- **A neutral town's auction house keeps its own prices.** Booty Bay, Gadgetzan and Everlook have one house
  for both factions, with different listings. Flow kept every house's prices together, so Flow Prices
  showed a cheapest Medium Hide of 3.25s that only Gadgetzan had. Now a neutral house's prices are kept
  apart while you stand at it; your own faction's are used everywhere else. Prices read before this
  version are still mixed in.
- **Each post, and what became of it.** `/flow posts` lists your posts (the last 1,000 for each
  character). Each one shows:
  - how the listings stood when you posted: the cheapest, the prices at 10%, 25% and half of the units
    listed, and how many units were cheaper than yours;
  - how old Flow's price was, and at which auction house;
  - when the game said "A buyer has been found" (how long it really took to sell, not when you next
    opened the mailbox);
  - what the letters brought, including one letter that paid for two of your posts at once.
- **How an item's listings stand, not only the cheapest.** For what's in your bags, what you posted in
  the last 30 days and what you watch, each full read of the auction house now keeps how many are listed,
  the cheapest and how many at that price, the prices at 5%, 10%, 25% and half of the units, the average
  and the dearest. Your own listings aren't counted. Each look-up of an item keeps its listings until you
  log out. `/flow book <item>` shows them. This is the data a pricing test will need; nothing about the
  price Flow asks has changed.

## 0.35.920

- **Flow Auctions is one window.** The Summary, Sell and Buy words and the buttons at the top no longer slip
  behind the list under them until you click the top. The Sell and Buy lists were windows of their own,
  docked under the bar, and a click on a list brought it up over the bar. Now they're pages of Flow Auctions
  itself: it comes up, moves and closes all together, above or below another window as a whole. Everything
  on it works as before, and it stays where you put it. `/flow auctions show` and `/flow trader show` open
  Flow Auctions on its Sell or Buy view.

## 0.35.919

- A flight Flow puts on your route always waits a few seconds first, so it doesn't come up while the route is
  still settling. That wait used to be skipped for a step Flow had already flown you toward earlier in the
  session. Each new flight now waits afresh. The diagnostics also no longer show a long-gone flight as
  "waiting to settle".

## 0.35.918

- Two self-tests no longer fail because of how you play. The map pin test now checks both map looks (the
  plain one's faint white ring and the clean trail's ring in the arrow's colour) and puts your choice back. The flight
  test no longer reads your own last flight. It failed on 910 because you'd just flown to Thunder Bluff.
  Nothing you see changes.

## 0.35.917

- **Vendor or auction house: Flow shows its numbers.** Where Flow says an item goes to a vendor instead of the
  auction house, it no longer says only "the auction house wouldn't pay enough more than a vendor". It gives the
  prices it went by: "vendor 25.2s, cheapest listing 28s: Flow auctions it from about 61s". Hold Ctrl over the
  item (or point at its row in the Flow Seller) for how old that price is: "Vendor 25.2s. Cheapest listing 28s
  (any suffix, seen 1 day ago). Flow auctions it from about 61s." An item going to the auction house says
  "cheapest listing 1.2g, vendor 25.2s: worth posting", and one with no price yet says "no auction price seen
  yet: vendor 25.2s". The cheapest listing is for the item whatever its suffix ("of the Wolf", "of
  Intellect"), so a listing for your suffix may ask more. `/flow inventory` and the sell log show the price's
  age too. The rule itself hasn't changed.

## 0.35.916

- **Inside a dungeon, the Flow Tracker shows that dungeon.** It used to show nothing there: every objective
  done inside a dungeon is kept off the route, and the game doesn't say where you stand inside. Now it's one
  group under the dungeon's name: every quest in your log that's done in there, with its objectives' counts
  ("Blueleaf Tubers 3/6 Blueleaf Tuber"; done ones tick off and finished quests go to the bottom), the next
  boss ("Next boss: Agathelos the Raging 4 of 9"), and drops of the bosses still ahead that are better for you
  or that a quest of yours needs. A quest's item sits on its row. Click the dungeon's name or a quest for Flow
  Dungeon Quests; click the boss or a drop (or Shift-click anything) for Flow Dungeon Map.
- **Leaving with a quest not done says so.** Come out of a dungeon with one of its quests unfinished and Flow
  says it once, in chat and in the middle of the screen: "Blueleaf Tubers isn't done: 3/6 Blueleaf Tuber". (Flow
  can't tell when you're heading for the way out, because the game doesn't say where you are inside, so it's
  said as you come out; a release after a death doesn't count.)
- **In a fight, Flow's windows work.** The Flow Tracker's rows, Flow Dungeon Quests and Flow Dungeon Map open,
  scroll and click in a fight. Right-click menus still wait until the fight is over, as before, but no longer
  in silence: the tooltip says so, and a right-click on a window says it once a fight. The new tick "Flow's
  menus open in a fight" (Flow Settings, On your screen) lets the menus of Flow's windows open in a fight; the
  menus of Flow's buttons never do.
- The dungeon group can be turned off: "In a dungeon, the Flow Tracker shows its quests and bosses" (In a group,
  and the Flow Tracker's right-click menu). `/flow dungeontracker` shows what it lists, and so do the diagnostics.
## 0.35.915

- **A crate's missing materials say where they come from.** "Get 10 Stranglekelp for Waylaid Crate" now reads
  "you have 1 of 10 Stranglekelp: gather them, or buy them at the auction house".

## 0.35.914

- **The press audit tells two quick presses of a button apart.** Pressing button 4's key and then Alt + key
  within a third of a second counted as one press, so its "icon Remove Curse, cast Thorns" lines may only mean the
  key's Remove Curse had nothing to cure and the Alt press cast Thorns. Each press of a button is now judged on
  its own, a spell the game refused to cast counts as refused, and each kept line says which press it was
  ("button 4 (Alt):").

## 0.35.913

- **No taint from Flow's tabs on the game's windows.** Measuring how far a window's art stands above it could
  do maths on a value the game hides, which the game blocks and blames on Flow (taint.log, from the self-test).
  A piece with hidden values is now passed over.

## 0.35.912

- **Flow Boss Drops takes no clicks again.** It's meant to be look only, so a click goes through it to the
  game in a boss fight; becoming a Flow window had turned its mouse back on. Any Flow window made look only
  stays that way.

## 0.35.911

- **Your custom route's history is yours again.** A self-test wrote "a line removed: Cure Poison" into it
  (the diagnostics' "what happened to it last") at every test run; it now keeps a history of its own. The
  pull record's self-test also looked for the wrong version number and failed on 0.35.910.

## 0.35.910

- **A spell for each form and situation on any press.** In Flow Buttons' Casts column, a click on a press now
  lists every condition: Always, In a fight, Out of a fight, No form and each form your character has (the
  game's own: Cat Form, Bear Form, Travel Form, a warrior's stances, a rogue's Stealth, Ghost Wolf), and each
  form in a fight or out of one. Each shows the spell you gave it, or "Flow's choice"; click one to pick its
  spell, right-click it to give it back to Flow. The most specific one wins (Cat Form in a fight, then Cat
  Form, then In a fight, then Always), and one that can't be cast where you are gives way to the next. The
  press's icon shows what it casts in the form you're in now, a small "+2" says other conditions have spells
  of yours, and its tooltip lists them all. A spell that takes you out of your form is allowed: your choice.
  Spells you gave a press before are kept, under Always. `/flow buttons pins` lists them by condition.
- **In a fight:** changing form swaps button 1's presses to the spells you chose for that form (an item you
  chose stays as it was at the pull). Buttons 2 to 4 keep what they had at the pull until the fight ends: the
  game doesn't let Flow change them mid-fight, so their form spells apply out of a fight and at the pull.

## 0.35.909

- **The route sticks with a step it held for you after a flight.** At Camp Taurajo the first step went back
  and forth every minute between The Corrupter (held after your flight) and a step a few yards away: The
  Corrupter needed the flight on to Thunder Bluff first, so Flow set it aside, and the flight step went
  with it. Now, when a step Flow keeps first needs another step done first, that one goes first: here the
  flight, then The Corrupter. The same goes for a step you picked or arrived at.
- **A flight somewhere else doesn't hold the route's step.** The route had you fly from the Crossroads to
  Sun Rock Retreat for The Corrupter; you flew to Camp Taurajo instead, and Flow still held The Corrupter
  first as if you'd taken that flight. Now only the flight the route (or the arrow) chose holds its step.

## 0.35.908

- **"You're Hired!" and other quests that want crates filled.** When a quest asks for Waylaid Crates delivered and
  the crates in your bags still need filling, the route now has a step for each crate: take its materials out of
  the bank, or "Get 10 Kingsblood for Waylaid Crate: Journeyman Herbs" (for example; listed with what you have), then "Fill
  Waylaid Crate: Journeyman Herbs: 10 Kingsblood" (your Flow key does it). Delivering the crates and handing the
  quest in stay off the route, marked "first: ...", until they're filled. A crate a quest wants may use
  materials your professions keep. If you hid the delivery step earlier, unhide it in the Flow Router.
- **A crate's list of materials is read from the crate in your bags** (not checked in game yet). When Flow still can't read
  it, the diagnostics now hold the crate's words so it can be fixed.

## 0.35.907

- **A custom route of dungeon runs alone keeps to the dungeon.** After "Clear custom route, add this dungeon"
  on Razorfen Kraul, "Pick Bruiseweed: Herbalism 192 -> 225" and Mangletooth's Blood Shard blessing would
  still have come along, because those kinds were ticked for custom routes. With only dungeon runs on your custom
  route, the errands that get you ready still come along (training, selling, repairs, your bank, flights),
  but profession steps and repeatable hand-ins stay off until you add something else or leave it. `/flow focus`
  marks the kinds kept off.

## 0.35.906

- **Less stutter with your bags open.** Every few seconds Flow repainted the marks on your bag slots and
  rebuilt Flow Banker's whole list with them, the slow part (up to 60 ms, a hitch you can see). Now that
  repaint does your slots only; Flow Banker's list is built again when something in your bags changes.

## 0.35.905

- When Flow holds back an upgrade because it just had you take that item off, its note in the
  diagnostics names both items, your role and your form, rather than pointing at a log line that's long
  gone by the time anyone reads it.

## 0.35.904

- A self-test of the Flow Router's step dots failed when the world map was open at a reload; the dots
  themselves were fine.

## 0.35.903

- **The pull record says the day and Flow's version of each pull** (`/flow buttons pull` and the
  diagnostics), so a pull from before an update can be told from one after it.
- The pull record's "no list" line (a form like Aquatic or Travel Form) comes only from your real pull,
  never from the form you happened to reload in.

## 0.35.902

- **A spell you give a press stays on that press.** When a button had nothing else to do, Flow moved the
  first of its presses up onto the empty key, and that included a spell you'd given it yourself in Flow
  Buttons: Regrowth you put on button 2's Alt ended up on its key. Your presses now stay where you put
  them; only Flow's own picks move up.

## 0.35.901

- **The bars under the Flow Tracker no longer sit on top of each other.** With a custom route on and a
  quicker way offered, the "A quicker way" bar was drawn over the custom route bar, so its first line was
  hidden. Every bar that hangs under the Flow Tracker now goes one under another (the custom route bar
  first), and moves up when one above it goes.
- **"A quicker way" is as tall as its words.** A long step name wraps onto a second line, and the bar
  grows to fit it, so the words never run under the Show, Take it and Keep mine buttons.

## 0.35.900

- **"Clear custom route, add this dungeon" really leaves just that dungeon.** On Razorfen Kraul, whose
  quests are all done inside, your custom route became the dungeon, but Flow didn't count its entrance as
  something you could do, so the custom route sat "waiting" and your whole usual route showed again. The
  entrance now counts: the route is the way to the dungeon, its quests, and the errands you ticked for
  custom routes (training, selling, repairs, your bank, flights). It's the same from every menu that offers
  it (the Flow Tracker's, the Flow Router's, the arrow's, Flow Quest Line's). A step you'd picked to go
  first is cleared with the rest. Your own waypoint stays where you put it.
- `/flow focus` and the diagnostics say whether your custom route is in force or waiting, and why.

## 0.35.899

- **Flow's tabs on the game's windows sit right on the border now.** They stood on the window's frame, a
  few pixels low: the metal border the game draws reaches 3 of the window's units above it. Every Flow tab (Flow
  Talents, Flow Key Bindings, Flow Improvements, Flow Quest Log on the map, Flow Banker, Flow Auctions, your
  gear set icons, the quest window's Accept ticks) moved up by that much, at any UI scale. `/flow buttons`
  measures from the border's top now.

## 0.35.898

Fixes from the review of pull requests 59 to 61:

- **The chat window's Copy button and clickable web addresses start off.** Neither has been tried in the game
  yet (one changes every chat line, the other sits on your chat window), so both are ticks in Flow Settings,
  On your screen, marked "not checked in game yet". `/flow chat copy` works either way.
- **Flow Feedback and Flow Boss Drops look like Flow's other windows**: the same title bar, background and
  stacking. Flow Feedback also takes out a Mac or Linux folder path ("/Users/...") as it does a Windows one.
- **Where to learn a recipe is kept per character**, since which lessons you know is one character's.

## 0.35.897

Fixes from the review of pull requests 56 to 58 (the seven classes Flow had no data for):

- **The new rotations stay off until you turn them on.** Hunter, Mage, Priest, Rogue, Shaman, Warlock and
  Warrior's rotations were written from general knowledge and have never been tried in the game, so your key
  suggests nothing for these classes until you tick "A first rotation for your class (not checked in game
  yet)" in Flow Settings, Easy keys. Once on, every suggestion's description says it isn't checked in game,
  and `/flow rot why` says where to turn it on. The druid and the paladin are not affected.
- **`/flow spec` says when your class's advice isn't checked in game.** The seven classes' levelling spec and
  stat weights are first guesses; the druid's and the paladin's say nothing new.

## 0.35.896

- **Copy chat text and web addresses.** A small Copy button on the main chat window (and `/flow chat copy [n]`)
  puts its last lines in Flow's copy window, as plain text. A web address someone types in chat becomes a link:
  click it and the address is put in the copy window. Nothing is opened or sent. Two switches in Flow Settings,
  On your screen (off at first since 0.35.898). (Modules/ChatCopy.lua)
- **`/flow feedback`.** Pick what it is (a problem, a suggestion, an idea), type a few lines, and get one block
  of text to copy and send. Your character's name, emails and file paths are taken out; nothing is sent from the
  game. (Modules/Feedback.lua)
  (Thanks, YourBIMpossible: pull request 61.)

## 0.35.895

- **Dungeon entry says how your last run went.** Walking into a dungeon Flow knows, under its quest lines it now
  adds "Last run here: 32 minutes, 3 bosses, 2 days ago" (a run is timed from the first time you're inside to the
  last time Flow saw you there; a short step outside is the same run), and, coming back mid-run, which bosses
  this visit has beaten (Nav/DungeonVisit.lua, ported from Z-Flow; not tested in game yet).
- **A boss's drops during its fight (off by default).** Flow Settings, Loot and selling: "Show a boss's drops
  during its fight". Pulling a dungeon boss Flow knows shows a small look-only panel of what it drops,
  upgrades for you first, and it goes away when the fight ends (Nav/BossFight.lua, ported from Z-Flow; it
  reuses Flow Dungeon Map's list, so no new data; not tested in game yet).
  (Thanks, YourBIMpossible: pull request 60.)

## 0.35.894

- **The crafting plan says where to learn a recipe you don't know.** "Learn first: 5 x Smelt Tin (from skill 65)"
  now ends with who teaches it, what it costs and what skill it needs ("Brock teaches it, 1s; your Mining must be
  65"). It comes from the profession trainer's own window, kept the first time you open it; nothing is shipped or
  guessed, and a recipe no trainer you've seen teaches shows no hint. Ported from Z-Flow's recipe sources. Not
  checked in game yet.
  (Thanks, YourBIMpossible: pull request 59.)

## 0.35.893

- **Hunter, Mage, Priest, Rogue, Shaman, Warlock and Warrior get a first rotation.** Flow had none for them, so the key had nothing to suggest. Now each has upkeep buffs out of a fight (armor, shouts, shields, aspects), auto attack, a short single-target attack list, a few group attacks, self-heals for Priest and Shaman, and an interrupt or stun on Alt. Written from the Z-Flow class research, which was general knowledge and not read from the game: expect to adjust it. Damage-over-time spells, pets, stealth, stances and wands are left out for now. A spell you don't know yet is skipped.
  (Thanks, YourBIMpossible: pull request 57.)

## 0.35.892

- **Flow knows your class's levelling spec and what to wear, whatever your class.** Hunter, Mage, Priest,
  Rogue, Shaman, Warlock and Warrior had no class entry, so `/flow spec` said "no spec advice for your
  class yet" and the gear scoring had no stat weights to judge with. Now each has its specs, the spec
  Flow suggests while levelling (and why), per-role stat weights, and the weapon speed melee roles like.
  The data is ported from the Z-Flow class packs and is not read from the game: written from general
  knowledge of each class, so the numbers are first guesses. Paladin and Druid keep their own data.
  (Thanks, YourBIMpossible: pull request 58.)

## 0.35.891

- **Trainer spell lists for Hunter, Mage, Priest, Rogue, Shaman, Warlock and Warrior.** Flow only knew the trainer
  spells for Paladin and Druid, so for the other seven classes the advisor could not say "go train X, it improves
  A, B", and the class trainer was not told apart from other trainers. Classes/ClassSpells.lua now lists each
  class's trainer spells (level, spell, what it improves, and a note where it comes from a class quest or needs a
  stance or reagent), taken from the Z-Flow class packs. These are first guesses, not read from the game: the
  advisor still learns the real list when you open the trainer, and that list wins. Spells with no trainer level
  (talents, Attack, Auto Shot, wand Shoot) are left out. Test in Tests/Class.lua.
  (Thanks, YourBIMpossible: pull request 56.)

## 0.35.890

Fixes from the review of pull request 55:

- **Flow Talents says when a build hasn't been checked in game.** The new builds (every class but the druid)
  show "not checked in game yet" beside their name, and the confirmation before spending points says it too,
  so you can look at each talent first. The druid's build, read from the game, shows nothing new.

## 0.35.889

- **/flow talents has a levelling build for every class.** Flow had one for the druid only. The paladin,
  hunter, mage, priest, rogue, shaman, warlock and warrior now get one too (Classes/TalentBuilds.lua): every
  point in order, the level it comes at and why. These were written from general knowledge of each class, not
  read from the game: a talent the game doesn't have under that name is listed as "left out" and skipped.
  Flow still never spends a point without asking you first.
  (Thanks, YourBIMpossible: pull request 55.)

## 0.35.888

Fixes from the review of pull requests 49 to 54:

- **Paladins in a group: another paladin's blessing on you doesn't stop Flow asking for yours.** Only a
  blessing you cast yourself counts as the one to keep (0.35.886); blessings from different paladins stack.
- **The Dungeons buttons are in Flow Settings too** (Finding your way, beside the map's other ticks), still off
  until you tick them. Dragging the minimap one without the move key no longer saves a wrong place for it, and
  it's put back where you left it when the screen changes size.

## 0.35.887

- **The weightstone (or sharpening stone) is suggested again before a fight.** The game can hide whether your
  weapon already has one on it, and that hidden answer stopped the step from showing at all. Hidden now counts
  as "none on", so the stone comes up.
  (Thanks, YourBIMpossible: pull request 54.)

## 0.35.886

- **Paladins: Flow keeps the blessing already on you.** You can have only one of your own blessings on
  yourself at a time, so in Auto the one you put on (Kings from button 2, say) is the one Flow keeps up,
  instead of asking for your role's and replacing it. A blessing you chose in Flow Settings still wins.
  (Thanks, YourBIMpossible: pull request 53.)

## 0.35.885

- **A Dungeons button on the world map (optional).** Tick "Dungeons button on the map" in the Flow button's
  right-click menu and a round button of its own appears under it: click for Flow Dungeon Map, right-click to
  pick a dungeon. Off until you tick it; the menu entries stay as they were. "Dungeons button on the minimap"
  puts the same button on the minimap's rim (hold the move key and drag to place it).
  (Thanks, YourBIMpossible: pull request 52.)

## 0.35.884

- **The cooldown row can be moved and resized in edit mode while a real cooldown is showing.** Its handle
  (drag, mouse wheel) only came up with the greyed preview; now it comes up with the row whenever you're in
  edit mode.
  (Thanks, YourBIMpossible: pull request 51.)

## 0.35.883

- **The clean trail's discs are smaller, and the step you're heading to has a gold ring, not an X.** The
  numbered discs were 22 pixels across and covered the map; they're 14 now. Pointing at a step on the map no
  longer makes two tooltips flash: only the path is drawn again, never the step under your mouse.
  (Thanks, YourBIMpossible: pull request 50.)

## 0.35.882

- **The clean trail is on by default.** The world map draws the route as still dashes, numbered discs and a gold X
  on the step you're heading to. Untick "Clean trail on the world map" in Flow Settings, Finding your way (or in
  the Flow button's right-click menu on the map) to get the drifting dots and labels back; if you had turned it
  off, it stays off.
  (Thanks, YourBIMpossible: pull request 49.)

## 0.35.881

- **Nothing on your buttons throws you out of Aquatic Form.** In Aquatic Form your keys held Wrath, Starfire,
  Shred and other spells that take you out of the water form or do nothing there: Flow has no spell list
  for it and used the caster's. Now, in any form Flow has no list for (Aquatic Form, Travel Form, a shaman's
  Ghost Wolf, any other), a press only holds what Flow has seen you cast there and stay in the form, the
  form's own abilities, your heal button's heal or cure button's cure, a potion, or a spell you chose for
  that press yourself. Button 1's key stays empty rather than take you out of the form.
- **Flow learns what the game won't cast in a form.** A spell the game answers with "You are in shapeshift
  form" stays off that form's presses from then on, and its tooltip says so.
- The pull record says which form had no list and what was kept off ("no list: Aquatic Form, kept off
  Wrath, ..."), and the diagnostics have a "forms without a list" section.

## 0.35.880

- **A flight you take keeps the step it was for.** Taking a flight at a flight master never held the step
  you flew for (only rides without a flight map did): you flew from Crossroads to Zoram'gar Outpost for
  Blackfathom Deeps, and in the air the route turned to a turn-in back at Crossroads, then sent you to fly
  back. Now the step you flew for stays first until it's done, as after a hearthstone.
- **The flight you're standing at stays the way.** At the Orgrimmar flight master the route swapped the
  flight for "hearth to Freewind Post, then fly" and turned away. Once you're at a flight's flight master,
  that flight stays the way to its step.
- **No Prowl on a button in a fight.** Prowl could land on a press of a Fight button (button 1's Shift,
  button 2's key while prowling), where the game only says "You are in combat". In a fight those presses
  now hold the next spell of their list. Prowl and Stealth are known; any other spell the game refuses with
  "You are in combat" is remembered and kept off a fight's presses too. Out of a fight they're offered as
  before.
- The arrow's way no longer counts as "flipping back and forth" while you're on a flight.

## 0.35.879

- **Choose what any press casts.** Flow Buttons (right-click a button, Edit buttons) has a new Casts column:
  the key and the four presses of every button, each showing what it casts now. Click one to give it the spell
  or item you want, picked from your fight, your heals, your cures and buffs, and your items. Right-click it to
  give it back to Flow. A press you chose has an orange edge, always casts your spell (in a fight and out of
  one), and that spell isn't put on any other press. Button 1's key stays the Flow key's own pick. A spell you
  don't know any more, or an item you've run out of, goes back to Flow's choice until you have it again. Your
  choices are kept for each character. `/flow buttons pins` lists them.

## 0.35.878

- **Your presses stop moving.** Button 1's Shift, Ctrl, Alt and Ctrl + Shift are your class's own for the form
  you're in again, as they were before buttons could be set up. They're the same in every fight and out of one.
  A cat has Claw on the key, Ferocious Bite on Shift (ready the moment you have combo points), Rake on Ctrl,
  Faerie Fire on Alt and Rip on Ctrl + Shift. They are also what the key switches to when you change form
  mid-fight. On the other buttons, each spell keeps the press it first had in your form. Before, a spell on
  cooldown at the pull (War Stomp) or a buff that was already on shifted every press after it along. Now its
  press waits for it, and the rest stay where they were. Flow forgets those places when you change a
  button's jobs. Untick "Button 1's Shift, Ctrl, Alt are your class's own for your form" (right-click a button,
  More for the buttons) to have Flow deal them as the other buttons. The pull record says "class" or "home"
  for each one.

## 0.35.877

- **Your buttons stay up after a fight while you heal.** When a fight ended, a button with nothing to do went
  away at once. Where the game hides your health, Flow couldn't tell you were hurt, so the heal button
  disappeared while you were still healing. Now every Flow button stays up for 7 seconds after a fight (then
  fades as usual), small icons too. Each heal, bandage or healing potion you cast keeps them up while you
  cast it, and the 7 seconds start again when it lands, so you can heal several times in a row. A heal
  cast at any other time doesn't bring them up. Turn it off with "Keep the buttons up after a fight while
  you heal" (right-click a button, More for the buttons). The diagnostics have an "after a fight" line.

## 0.35.876

- **Fixed: a question mark on R and F in Cat Form fights.** At the pull, a button's key was emptied for the
  whole fight if its spell would take you out of your form, even on the button whose job is healing. So the
  heal button showed "?" and couldn't heal. Now a button whose job is healing or curing keeps its heal or cure
  on its key in a form too. Pressing it takes you out of the form, as it would from your bar. A heal still
  never lands on a fight button's key. If you liked the old way, tick "In a form, a heal button's key waits
  until your health is critical" (right-click a button, More for the buttons). A key held like that now
  shows its spell greyed, not a question mark.

## 0.35.875

- **Fixed: a click on a small icon didn't cast.** The small icons beside buttons 3 and 4 were only pictures,
  so clicking button 3's Regrowth did nothing. Each one is now a real button: a click casts what its Shift,
  Ctrl, Alt or Ctrl + Shift press casts. On every button, a heal you click lands on a friendly player you
  target, else on you. Before, the icons beside buttons 1 and 2 gave the game a name it doesn't know, and
  with hover on, the heal went to "whoever the mouse is over", which was the icon itself. Pointing at a
  small icon says a click casts it.

## 0.35.874

- **Flow Dungeon Map's loot as tables, with a note for each boss.** Each boss is a small table now: its name,
  then a short note on how to beat it, then its drops indented under it in columns: the item, its slot or
  type, and how much better it is than what you wear (green and lit when it's an upgrade).
- **Judge the drops for any of your specs.** "For:" above the list picks the spec (a druid's Feral (Cat),
  Feral (Bear) or Restoration, or any of them); it starts at the role Flow plays you as. "Upgrades only" hides
  everything that isn't better.
- **Boss notes.** At most three sentences each: what the boss does and what to watch for, in Flow's own
  words, for every boss from Ragefire Chasm to Maraudon. Click a note to copy it (Ctrl+C), or press Party /
  Raid beside the boss to say it in your group's chat (greyed out when you're alone; Flow never says it by
  itself). Right-click a boss or its note to edit the note: your words are kept for every character on the
  account, and "Flow's words again" brings the original back.
- **Drop chances, learned from what you loot (not tested yet, off by default).** Turn on "Drop chances on Flow
  Dungeon Map" in Flow Settings, Loot and selling: a Drop column says how often each item dropped off the
  corpses of that boss you looted, as a count ("2 of 5") until Flow has seen 10, then a share. Never a made-up
  number: "-" until you've looted the boss.

## 0.35.873

- **The arrow walks you along a giver's path to where it starts.** On the way to a walking giver's start (a
  caravan's), when their path is on your way, the arrow joins it and leads along it, so you may meet them on
  the road. The arrow's panel says so. If the path isn't on your way, the arrow goes straight to the start as
  before. An escort's giver met on the road still gives the quest only once back at the start, but you'll
  see where they are.

## 0.35.872

- **Waiting for a giver where their path starts, then moving on.** When a step sends you to where a walking
  giver's path starts (a caravan's), the step says you're waiting for them and until when. If they don't come
  within 2 minutes, Flow goes on to your other steps and brings this one back in 10 minutes. If you see them
  sooner (point at them, target them, or their nameplate shows), it comes back at once. Its reason in the Flow
  Router says when it's back.

## 0.35.871

- **Later: hide a step for 30 minutes.** Right-click a step (on the map, in the Flow Router or the Flow Tracker,
  or on the arrow) and pick "Later: hide for 30 minutes". The route moves on to other steps, and that step comes
  back by itself when the time is up. Use it for a giver who isn't back yet (a caravan still on the road) or a
  mob that's just been killed. Hidden steps in the Flow Router say when they come back. "Hide this step"
  still hides a step until you show it again.

## 0.35.870

- **The Desolace caravan has two givers, and Flow now tells them apart.** Cork Gizelton gives Bodyguard for
  Hire (level 35) at the north end of the road. Rigger Gizelton walks with him and gives Gizelton Caravan
  (level 38) at the south end. A player sent for the first talked to the caravan and took the second. Any
  step whose giver walks a path now names the others who walk the same path, the quests they give and where,
  and says to check the quest's name before accepting.
- **The quest window warns you about a quest Flow isn't planning.** When it offers one that isn't on the route
  (too high for you, say), Flow says so in chat before you accept, and names the step Flow sent you for.
- **Escorts follow your Quest levels setting again.** 0.35.869 held every escort until you reached its own
  level, after a death that turned out to be on the level 38 quest, not the level 35 one. Now an escort waits
  only once Flow has seen what attacks it: until you're within 2 levels of the strongest.

## 0.35.869

- **An escort waits until you're strong enough for it.** A level 33 took a level 38 escort and was killed a
  short way down the road by level 37 to 40 attackers. An escort can't be paused once it sets off, and its
  ambushes come in packs, so Flow no longer suggests one above your level when you're on your own (in a
  group it's your call). While you're on an escort, Flow notes the level of the strongest enemy that attacks
  it. After that, the escort waits until you're within 2 levels of that enemy. The held step in Flow Router
  says which reason applies and the level it comes back at.
- **The attacker levels are shared too** with `/flow places share`, so the escort waits at the right level
  for every player.

## 0.35.868

- **An escort's giver who walks a path: the step waits where the path starts.** At the Desolace caravan,
  the caravan walked to the end of its road, disappeared and came back, and only then offered its quest.
  An escort's path is the escort itself, so its giver offers the quest where the path starts once they've
  walked back there and reset. Flow now puts that Accept step there from the start, says to wait there,
  and says where the giver was last seen. A giver who wanders and isn't an escort's still has the step
  along their path.

## 0.35.867

- **A quest giver who walks a path: the step goes where they give the quest.** Flow sent you to Cork
  Gizelton out on the caravan road for Bodyguard for Hire, and he had no quests there. The quest asks
  nothing of you (level 30, any race or faction, no quest before it). Now, when a giver who walks a
  path shows no quests out on that path, the step moves to where the path starts and says why. Once
  Flow has seen where a giver offers a quest, the step goes there.
- **No more guessing that someone else is on an escort.** Every escort step said another player might
  be escorting the giver, with nothing to show for it. Now Flow only says so when it has evidence: an
  escort giver who normally stands in one place, found somewhere else. When a giver has nothing for you,
  the step names what you lack (a quest to do first, another faction's quest, a reputation or a skill).
  When nothing explains it, the step says the game didn't say why.
- **Where givers offer their quests is shared.** `/flow places share` now includes where a walking
  giver offered a quest and where they had none. That puts the step in the right place for every
  player. The diagnostics now say where you stood when you talked to a giver, how far that was from
  their spot, and what their greeting said.

## 0.35.866

- **Flow notes what every button held at the pull.** At the start of each fight Flow now writes down
  what each of your easy buttons will cast for that fight: the key and its Shift, Ctrl, Alt and
  Ctrl + Shift presses. Beside each it says why it's there. It might be the class's spell for the fight
  (Claw in Cat Form) or the plan's pick with its score. It might be another job's spell filling an empty
  press, your form's spell, or a key left empty because its spell would take you out of your form. It
  also notes your form, whether you're stealthed, and your target. Nothing about the buttons
  changes: this only reads them. It's for finding out why a button held something odd in a fight (Cower
  locked on E, Prowl on a modifier). Flow keeps the last 20 fights for each character with the
  diagnostics, and a death report now says what was on your keys. `/flow buttons pull` shows the last
  one.

## 0.35.865

- **An item that starts a quest stops being offered once you have the quest.** A Shipping Label showed
  on the Flow buttons to read and accept its quest, and it kept showing after you'd accepted it. The
  label stays in your bags because its quest asks you to carry it. Now any item that starts a quest is
  dropped from your Flow key and buttons as soon as that quest is in your log or done. Flow learns which
  quest an item starts from the game, from reading the item, from the quest data, or from a quest in
  your log that asks for that item.
- **Accept steps name their giver more reliably.** A giver whose name appeared anywhere in the step's
  text (in the quest's title, say) was taken as named already, so the step said nobody.
- **Broken promises say more about why.** When the route turns away from a step you were heading to,
  the record now says whether that step could stay first. It might have been made to wait for another
  step (an escort along its way), or dropped from the steps planned. The record also says how near the
  new step was, and over how many spots. A case like Sceptre of Light giving way to Bodyguard for Hire
  is then sorted rather than "cause not known".
- Self-test: the gap check between list rows allows the game's float noise (a hundredth of a pixel).

## 0.35.864

- **Holding Shift, Ctrl or Alt no longer swaps the big icon.** The big icon of every Flow button stays on
  what its key casts; the small icon you'd cast with the modifiers you hold is ringed green instead. If
  you liked the swap, tick "Show the modifier's spell on the big button" (in Flow Buttons, on any
  button's right-click under More for the buttons, or Flow Settings, Easy keys). It's off by default.
  The swap had been on since 0.35.137 and spread to every button over time; it was never switched off
  before, so this is the first time it's a choice.
- **Every Flow button rings the press you'd cast now.** Only button 1 drew the green ring round the
  small icon for the modifiers you hold. Now buttons 2, 3 and 4 do too: hold Ctrl + Shift and the C+S
  icon is ringed on each of them. It changes the moment you press or let go of a modifier, in a fight
  too (only the pictures change, never what a button casts).
- **A line under the jobs on a button's right-click.** In Its jobs, a line now sits above "Only these
  jobs": the ticks above it add spells to the button, the ones below change how it behaves.

## 0.35.863

- **Flow Seller stands on top of the vendor window.** Since 0.35.759 it stood under the vendor window,
  where its title bar covered the vendor's Merchant and Buyback tabs. Now it sits on top of the window,
  above any Flow tab there, and at the window's own size. Its place has moved before (beside the window,
  then under it), so it's a setting now: **Flow Settings, Loot and selling, "Flow Seller under the vendor
  window"**. Under the window, it now sits below the vendor's tabs instead of on them. When there's no room
  on the screen (open in full above a vendor window near the top of the screen), it stands beside the window.

## 0.35.862

- **A /reload no longer changes where the route sends you.** Once you get near the step you're heading
  to, Flow keeps it first until it's done. That hold was forgotten at a /reload, so the route after the
  reload could pick another step: "Accept: Bodyguard for Hire" became "Befouled by Satyr" right at a
  reload. Now the step you'd arrived at is held again after the reload, as long as it's still on the
  route and you're still near it (within 900 yd, and held in the last 15 minutes).

## 0.35.861

- **A camp's kills are one row.** With Hate the Hatefury and Befouled by Satyr in your log, Flow
  Tracker listed nine steps, one per kind of satyr, though they all meant "kill the satyrs here". Flow
  already knew they were one area and planned them together; it just showed them one by one. Now every
  kill and collect done in the same place, from any of your quests, is one row with every count on it:
  "Kill Hatefury: Rogue 3/7, Felsworn 1/2 + 0/7, Shadowstalker 0/2 (Befouled by Satyr, Hate the
  Hatefury)". The same in Flow Router (with the yards of all of them) and on the map (one number).
- **Its tooltip lists each objective under its quest**; hold Ctrl for each one's mobs, spots and drop
  rates. A finished objective drops off the row; the row stays until the last one is done.
- **The arrow goes to the nearest spot of any kind still to do**, says "Kill Hatefury: 6 kinds
  (2 quests)", and every kind is marked over its head.
- **What isn't the same work keeps its own row**: hand-ins, pick-ups, people to talk to, items to use,
  elites, and a single named mob. Only what's shown changed: the route is planned exactly as before.
  Turning off "Do everything in an area together" (Flow Settings, Finding your way) lists them one by
  one again.

## 0.35.860

- **Every Accept step says who gives it, every hand-in who takes it.** "Accept: Bodyguard for Hire"
  didn't say who to talk to, and "Turn in: Sceptre of Light" looked like going back to where the
  sceptre was found. Now they read "Accept: Bodyguard for Hire from Cork Gizelton" and "Turn in:
  Sceptre of Light to Azore Aldamort", for every quest, whoever (or whatever object) it is.
- **A quest giver who walks a path says so.** When the quest data has the giver walking a road (a
  caravan's master, a patrol), the step is along that road, its area drawn on the map, and it says
  "walks a path": where you last saw them (pointed at or targeted) and how long ago, or "it moves;
  look along the road".
- **A giver who doesn't offer the quest is said, not skipped silently.** Flow keeps each talk with a
  giver of your route's quests: which window the game showed and how many quests were on offer. A giver
  who showed no quests at all says so on the step ("they may be walking another player's escort").
  A quest their list didn't have stays in Flow Router, held, with who and when and when Flow looks
  again, instead of the route quietly moving on. An escort's giver is out for minutes, so their quest
  is looked at again in ten minutes, never a day.
- **Escorts first, the kills along their path on the way.** An escort, or a caravan you travel with,
  now comes before the steps of your quests whose places lie along its path (the NPC's walk in the
  quest data, or the way from the giver to where it ends), so you do them while you walk with it
  instead of killing them first and walking the same road again. A timed escort (the game says so once
  you've had it) is done on its own, with nothing put beside it. Flow Settings, Quests: "Start an escort
  before the steps along its path"; `/flow escorts` lists what it did, and the diagnostics have it.

## 0.35.859

- **Flow no longer trips the game's taint log over tooltips.** The map pin's tooltip lines
  (0.35.856) read every line of the game's tooltip to find "Map Pin"; a line the game hides from
  add-ons (a secret value) is now left alone instead of read.
- Two self-tests that failed in game are put right: the arrow's settings stand under Finding your way and
  under Travel and Questing by subject (both kept since 0.35.850), and the game-window tab test measures
  the art above a window at your UI scale, not only at scale 1.

## 0.35.858

- **Edit your buttons the way the game's Edit Mode works.** Right-click any Flow button and choose
  **Edit buttons**. Every button shows, an empty one too, with its number, key and jobs under it; the
  small Shift, Ctrl and Alt icons and the cooldown row show greyed; drag any of them where you want, and
  the mouse wheel over a button sizes it. Flow Buttons opens beside them with how many buttons, where they
  go, the small icons' tick, each button's keys, Swap, Back to the default (it asks once more) and Done.
  Right-click a button there for its jobs and Only these jobs. Close Flow Buttons (Done, its X or Escape)
  and edit mode ends: the empty buttons go, everything stays where you put it. There's no separate switch
  to remember.
- **One way to move the buttons.** The old "Set them up" on the buttons' menu and Ctrl + drag on a button
  are folded into edit mode; Ctrl, Shift and Alt still show what each press casts. Flow Edit Mode has an
  Edit buttons too, and so do the Flow menu's Buttons and `/flow jobs`.
- **Not in a fight.** The game won't let Flow's buttons move, show or hide in one, so Edit buttons says so
  and waits; a fight starting ends edit mode, finishing any drag where it is.
- **Button 1's small icons stay a moment, like the others'.** Let go of Shift, Ctrl or Alt and the icons
  beside button 1 vanished at once while the other buttons' stayed a little while; now they all go
  together.

## 0.35.857

- **No more flicker when you run the mouse down Flow Router.** The rows stood a pixel or two apart, and
  in that gap nothing was pointed at, so the map jumped back to your current step between every two
  rows: step A, your step, step B, your step, all the way down. Now each row's mouse area reaches down
  to the next, and going back to your step waits a moment (0.15 s) after the mouse leaves a row, so
  moving from one row to the next never flashes. Leave the list and it goes back as before.
- The same for Flow Tracker (its step lit on the minimap and the map), and no gaps between the rows of
  Flow Quest Log and Flow Quest Line either.

## 0.35.856

- **The mark on your minimap says what to do there.** Flow puts the game's own map pin on your next step,
  so the game draws its marker with the little up and down arrows; pointing at it only said "Map Pin".
  Now Flow's lines follow: the step's own words ("Turn in: Gelkis Alliance"), its number on the route and
  how far ("Step 1, 240 yd"), why it's there when Flow knows (you picked it, held because you got there or
  used your hearthstone for it, optional, a profession step on the minimap only), and every other step at
  the same spot ("Also here:", four of them and "and 2 more"). Hold Ctrl for the details, as on any step.
  A pin you set yourself says it's yours.
- **Every mark Flow draws says the same.** Flow's ring and arrow on the minimap, the world map's step
  points and quest areas, the profession pin and your waypoint all use the Flow Tracker's step tooltip
  now, with the step's number, the distance and the other steps at that spot. A herb or vein ring on the
  minimap says what to gather ("Pick Liferoot"), your skill and what it needs, whether it still raises it,
  and that it's marked while you pass, not a step. The flight master Flow rings on the flight map says, in
  the game's own tooltip, which step it's for and how near it lands you.

## 0.35.855

- **Prowl no longer counts down while you prowl.** Some spells start their cooldown only when their
  effect ends (Prowl, Stealth, Shadowmeld and others like them). While you were hidden, the game kept
  reporting a fresh 10 seconds at every look, so Cooldowns in a row kept showing 10 again. Flow now
  notices a cooldown that starts again before the last one ran out. That spell shows **"on"** while
  the effect lasts, then the real countdown from the moment it ends. This goes by what the game
  reports, not a list of spells, so it works for every class. It works even where the game hides your
  auras. Ordinary cooldowns are unchanged.

## 0.35.854

Pull request 48, after the maintainer's look:

- **Flow Look can watch for the mob your step names.** Pull request 48's target button for a named kill
  and Flow Look did the same job, so they're one now: with "Flow Look watches for the mob your step names"
  ticked (Flow Settings, Finding your way, or Flow Look's right-click menu), when the step you're heading to
  is killing one named mob (the quest names one creature and asks for exactly that one), Flow Look looks
  for it by its whole name, and its button and key target it and tag it from range, as for a name you type.
  A name you typed comes first. It's quiet: no sound or chat line for it, the route already takes you
  there. Kill-count steps never count. The separate target button is gone (Flow Look's macro key targets
  where an add-on's button can't); if you had ticked it, this is ticked for you.
- **Search in Flow Settings finds a setting by either grouping's names**: "combat" finds the Combat and
  Class settings on the page filed by when you use them, and "easy keys" the Easy keys ones on the page
  filed by subject.
- **The dungeon quest lines read as pull request 48 wrote them** ("starts from an item dropped inside"),
  for the maintainer to look at.

## 0.35.853

- **A flight goes on the route only once the route has settled.** Your diagnostics showed how the
  Shadowprey Village switch began. Three seconds after you logged in, the route had you flying to
  Thunder Bluff for a bank errand. The quests to pick up nearby (Sceptre of Light) hadn't come in yet;
  when they did, they took the flight's place as you opened the flight map. Now the flight step goes
  up only once the step it's for has led the route for a few seconds, across another plan, with
  nothing waiting to take over. The arrow still points the way meanwhile. Once a flight is shown, it
  stays (0.35.852).

## 0.35.852

- **The route no longer changes its mind at the flight master.** Flow sent you to the flight master
  to fly to Thunder Bluff. Once the flight came first, its destination was worked out again from
  whatever the route put second. "Finish this zone first" and "pick up this hub's quests before you
  leave" put any nearby quest there, so a quest next to the flight master (Sceptre of Light) took
  Thunder Bluff's place and the flight vanished as you stood there. Now:
  - A flight or zeppelin step keeps the step it's for straight after it, whatever else is near.
  - Once you're at the flight master or zeppelin tower, have the flight map open, or are talking to
    the step's NPC, that step stays put. Only your own pick changes it.
  - A flight, a zeppelin, your hearthstone, a dungeon or a long walk out of the zone is only replaced
    when the other way saves a lot (40% and 1000 yards), not 15% and 200.
  - A new first step shows only once it has settled: it has to win three times in a row, or keep
    winning for 20 seconds. A step that wins once and then loses never shows.
  - A quest near you that the flight put off is named on the flight's card ("Also here: Sceptre of
    Light, 120 yd") instead of the route switching to it.
  - A flight or zeppelin that loses its destination after you've walked to it now counts as a broken
    promise in the diagnostics, so any case that still gets through will show up there.

## 0.35.851

Fixes from the review of pull request 48:

- **Flow Dungeon Quests and Flow Dungeon Map open each other.** Flow Dungeon Quests has a Flow Dungeon Map
  button for the dungeon you picked, and Flow Dungeon Map a "Quests..." button for the one it shows. They
  stay two windows: the map is the inside of one dungeon (its picture, bosses and loot), the quests window
  the list of every dungeon's quests, and they share no rows. The arrow's menu names it Flow Dungeon Quests,
  and it stacks and comes forward like every Flow window, in the skin you picked.
- **"Don't leave without it" only for a quest that starts inside.** A quest started by an item somewhere
  else no longer says the item drops inside, and the warning names the item when the game has it read.
- **The target button for a named kill** has no action at all while its mob isn't in sight (it held an
  empty macro), reads hidden values safely, and looks the step up once a second instead of four times.

## 0.35.850

- **A target button for a named kill.** When your step names the one mob to kill, a button targets it for you. Off by default (Flow Settings, Easy keys).
- **Search in Flow Settings.** Type a word and the page jumps to the settings that match, by their names, by other words for them ("junk", "hearth", "taxi") and by their help.
- **Flow Settings can be filed by subject.** A new row at the top of the page, "Settings filed", picks how the page reads: by when you use them (as before, the usual) or by subject, in ten topics (General and Appearance, Travel, Combat and Class, Buffs and Recovery, Gear and Loot, Bags, Professions, Auctions, Party and Dungeons, Advanced), each with its sections. The same settings either way.
- **Dungeon runs say when a quest starts inside.** A quest that starts from an item dropped inside, or from someone inside, says not to leave without it.
- **A Dungeon Quests window.** Every dungeon, every quest for it, and the way through, in one place.
  (Thanks, YourBIMpossible: pull request 48.)

## 0.35.849

- **Flow's tabs sit right on top of the game's windows again.** Since 0.35.834 the Flow tabs on your
  bags and the talent window (and any window drawn the same way) floated about 16 pixels
  above it. Flow stood each tab on the highest piece of the window's art, measured by its rectangle,
  and a piece of that art reaches 16 pixels above the window where nothing is drawn. Now
  every tab's bottom touches the window's own top edge, like a folder tab, at any UI scale; with no
  room above the window on the screen it still drops just inside. `/flow buttons` (and the
  diagnostics) give each tab's bottom and its window's top, so a gap shows up by itself.

## 0.35.848

- **No more hitch after looting with your bags shut.** Flow's bag marks rebuilt Flow Banker's lists
  after every change to your bags, even with every bag closed and nothing to paint. That was a
  60 ms stutter now and then while you played. Now the work waits until a bag or the bank opens, and
  the marks are right the moment you look. The work is timed in `/flow perf` under its own name, so
  the next slow run says which part was slow.
- **The game's own quest levels in the diagnostics.** Each quest in your log now carries the level the
  game gives it, beside the level in Flow's quest data, which Flow holds and orders by.
  `tools\route-check.ps1` lists any quest where the two disagree.

## 0.35.847

- **One cooldown display, not two.** Cooldowns in a row, the row that stands by itself wherever you put
  it, is now the only one. The Spells coming back column beside button 1 is gone. What it had that the
  row lacked comes with it: a spell whose effect is on you shows **"on"** with a green edge, first, for
  every class (Prowl while you're hidden, Evasion while its buff is up). When the effect ends, its
  cooldown shows straight away. Still only real cooldowns: the global cooldown and spells with no
  cooldown of their own get no face.
- **Move it even when nothing is cooling.** Hold Ctrl with the mouse over the row's place or over any
  Flow button and it shows greyed, ready to drag, as the buttons do. Set-up mode shows it the same way.
- It's on unless you turned it, or Spells coming back, off before. Untick Cooldowns in a row (Flow
  Settings, Your easy key) to hide it.

## 0.35.846

- **A third or fourth button with Rest and Buffs offers your food first**, then your buff on Shift
  (it had the buff first).
- The Flow button's menu entry for setting up the buttons now names Flow Buttons.
- Four self-tests that went stale with the new buttons were brought up to date. Two of them now say
  what they saw when they fail.

## 0.35.845

- **Your buttons no longer take you out of Cat Form (or any form) by themselves.** Flow's key had
  Hibernate and Soothe Animal on Alt and Ctrl + Shift, and an empty press could fill with a heal or a
  buff. Pressing any of them dropped your form. Now no press holds a spell that would take you out of the
  form you're in, unless healing or buffing is that button's own job (your heal button still heals). Out
  of the form, Fight's roots and sleeps come back.
- **Button 1's key after a kill stays put.** With Rest on button 1, its key began with what button 2 was
  showing. Flow then moved button 2 on to its next thing, button 1 followed, and the two kept trading.
  Button 1 now goes by its own jobs only, and button 2 never shows what button 1's key already casts.
- **Your set-up from before 0.35.843 comes over whole.** The set-up you kept for each number of
  buttons (two, three, four) comes over too, so going back to two buttons gives you your own two, not
  Flow's.

## 0.35.844

- **New: rival quests.** Some quests can't both be finished, because the work for one undoes your
  standing for the other: Gelkis Alliance and Magram Alliance in Desolace (kill Magram centaur for the
  Gelkis, or Gelkis centaur for the Magram). Flow used to plan both, one side's kills straight after
  the other's turn-in, and never said a word. Now:
  - When the second one is offered, Flow doesn't take it for you and says why: "Magram Alliance:
    you're working for the Gelkis Clan Centaur (Gelkis Alliance); this one undoes it."
  - With both in your log, the route plans one side only: the one you're furthest along (finished,
    then nearer its standing, then more quests after it). Its steps say why, and the other's are held
    with the reason. Flow Quest Log and Flow Improvements say "Drop Magram Alliance: rivals with Gelkis
    Alliance", with the Drop button.
  - Once one side is finished or handed in, the other reads "can't finish" in Flow Quest Log, and Flow
    Improvements says to abandon it (click it: Flow Quest Log opens on it, with its Drop button).
  - Flow works this out from the quest data and from what the game says when you kill (the reputation
    a kill costs), for every such pair, not from a list. The diagnostics' "rival quests" part shows
    what it read.

## 0.35.843

- **Set up your buttons on the buttons themselves.** Right-click any Flow button: its menu ticks the
  jobs it does: Fight (attacks, interrupts, stuns, roots: anything you use in a fight), Heal yourself,
  Heal your group, Cures, Buffs, Rest (eat, drink, bandage) and Out in the world (your route's things
  to use, gathering, fishing). Any job can go on any button, and on more than one: a job on two buttons
  splits its spells, the easiest press first (button 1's key, button 2's key, then each one's Shift,
  Ctrl, Ctrl + Shift and Alt; Rebirth and your potion on the last two). What a button shows is only
  what its jobs say.
- **Only these jobs**, per button: ticked, a press its jobs can't fill stays empty. Not ticked, it takes
  the next most useful spell of another job (never a fight spell on a button that doesn't fight).
- **Swap with button N**: two buttons swap what they do in one click; their keys and places stay. No
  more moving jobs one by one to swap buttons 2 and 3.
- **Set them up** (on the same menu, or `/flow jobs`): every button shows, even one with nothing to do,
  with its number, key and jobs written under it. Right-click any of them to change it.
- **Back to the default set-up**: Flow's own for every class, for how many buttons you have and your
  role (a healer's second button heals the group). Each number of buttons still keeps its own set-up.
- **Button 1 is the Flow key**: it always fights, and its key is always Flow's own pick; its Shift,
  Ctrl, Alt and Ctrl + Shift now come from its jobs like every other button's. Button 1 rests you after
  a kill only while it has the Rest job.
- **Flow Buttons is now just your buttons' keys**; the presets, the job grid, themes and "Best first"
  are gone (the jobs do all of that). Your set-up is brought over: each job stays on the button it was
  on (gathering and fishing are "Out in the world").

## 0.35.842

- The reputation a kill gives (0.35.841) can now be read by other parts of Flow too, such as choosing
  between rival factions' quests. Nothing changes on screen.

## 0.35.841

- **New: how much reputation a kill gives, and what it costs.** Point at a creature that counts for a
  step on your route and its tooltip says "Flow: a kill gives +5 Gelkis Clan Centaur, -25 Magram Clan
  Centaur". Hold Ctrl over a reputation step (Gelkis Alliance's "Slay Magram centaur") and it lists
  every kind with its levels and what a kill gives, says when they all give the same (so the lowest
  level is as good as any), and about how many more kills to your next standing.
- The numbers come from the game's own messages: your first kill of each kind teaches it ("Rep per
  kill: not seen yet. Kill one to learn it." until then). They're game facts, shared with
  `/flow places share` like what trainers teach, so every Flow player gets them before their first
  kill. `/flow rep` shows what Flow has learned and the game's last reputation messages.

## 0.35.840

- **Fixed: a self-test of the early heal failed for players whose fights go badly.** The test now
  stands in for Flow's fight tuning, and checks the tuning on its own: where your fights against one
  enemy often go badly, Flow suggests your HoT sooner. Nothing changes in play.

## 0.35.839

- **Fixed: after a fight, button 1's picture didn't show when its key took a weapon stone or another
  buff item.** The key still used the item, but the icon failed to draw. Flow's own errors like this
  one now go on the problems list (`/flow problems`) too, not only into `/flow rot why`.

## 0.35.838

- **Fixed: a button set to buff your group showed Nature's Grasp, Entangling Roots and War Stomp.**
  Presses a button's own jobs can't fill are filled with your other spells, and only attacks were kept
  off a button that isn't for fighting. Now nothing you use in a fight (attacks, interrupts, stuns,
  roots, defences) fills one, whatever your class: a spell counts as a fight spell by what it does (it
  hurts an enemy) or its role (an interrupt, a defence), so Starfire no longer turns up on a heal button.
  Fight buttons still take them.
- **Fixed: button 2 healed you out of Cat Form in a fight.** At the pull, a button's key no longer holds
  a spell that would drop your form or stealth (a heal or a buff in Cat Form, Bear Form, Ghost Wolf, or
  while you're hidden), unless your health is already critical. Its key does nothing that fight; its
  Shift, Ctrl and the rest stay where they always are, for when you mean it. Flow also stops suggesting
  a heal in a fight while you're in a form, until your health is critical. It goes by what Flow has
  seen each spell do in each form, so it works for every class with forms, stances or stealth.
- **Hiding the press names hides "SHIFT +" too.** With "Show what Shift, Ctrl, Alt do beside each
  button" off, holding a modifier no longer writes its name over a button's key.

## 0.35.837

- **After a kill, button 1 rests you.** With nothing to fight (out of a fight, no enemy targeted, nothing
  from your rotation), button 1's key takes the first thing due about you: your drink when your mana is
  low, food or a bandage when you're hurt, your heal, or a buff that has dropped. Button 2 takes the next
  one, so the drink and the food can both be up for one sit. The top buttons fill first. Target an enemy
  and button 1 is your fight's again. It works the same for every class. Turn it off with "Button 1
  rests you after a fight" (Your easy key).
- **Fixed: the drink stopped being suggested.** In Cat Form (or any time the game hides your mana) Flow
  could only tell you were low when a heal said "not enough mana". A heal never says that in a form,
  because casting it would take you out of the form. Flow now also counts the spells you cast that cost
  mana, and after about eight it suggests your drink. Nothing switched it off: it had simply never
  worked there. `/flow rot why` shows the count.
- **Low on mana, resting comes before a heal spell.** Food and bandages come before your heal, whatever
  order you chose, and food is offered even when you're only a little hurt. With mana to spare, your
  heal comes first as before.
- **Spells coming back: "on" while it's on you.** Prowl, Stealth, a stance or a buff such as Evasion shows
  "on" with a green edge while its effect is up. The countdown only shows once a real cooldown is running,
  such as Prowl's 10 seconds after you come out of it.
- **Spells coming back stand in their own column**, off to the side of all your Flow buttons and what
  stands beside them, instead of on top of button 2. Hold Ctrl and drag the column to put it where you
  like, and it stays there.

## 0.35.836

- **Route planning is quicker, so the arrow should hitch far less when it plans again.** In the last session each plan took 43 ms on average and up to 92 ms, and the arrow's worst moment was 95 ms. Most of that was the planner trying hundreds of orders and adding up the whole trip again for each one. Now it reuses the start of the trip that a try didn't change, and drops a try as soon as it's longer than the best so far. The route it picks is exactly the same as before; a self-test compares the two on made-up trips. Flow also no longer works out the distance from you to each step twice, and checking your learned trips makes far less memory garbage.
- `/flow perf` splits the arrow's "choosing the step" in three: getting ready to plan (zones and flight prices), the plan itself, and noting the new route. If one plan ever asks for more than 4,000 distances, it shows under "--- problems".

## 0.35.835

- **Fixed: one quest objective filled the Flow Tracker with a step for each kind of creature.** Gelkis Alliance has one objective: get Friendly with the Gelkis by killing Magram centaur. The quest data lists the eleven kinds of Magram that count, and Flow made each kind its own step, so steps 1 to 11 all read "Gelkis Alliance: Slay Magram centaur...". Each step also said "talk to them", which was wrong. Magram Alliance had the same problem with the Gelkis centaur. Now it's one step: an area covering every spot where those creatures stand. The arrow takes you to the nearest spot, and the step is done when the objective is. For the two Desolace centaur quests that is 4 steps instead of 24, so the route there should drop from 29 steps to about 9.
- **The step's tooltip lists the kinds that count**, with their levels, lowest first: "- Magram Scout (31-32)". After the first six it says "and 5 more". Hold Ctrl to see the rest.
- **Each of those creatures gets Flow's skull over its head** while the objective is open, so you can see what counts as you walk in.
- **This works for every quest, not just these two.** The quest data says what each spot it marks is for: a creature to kill, something to loot, an object to use, or a person to talk to. Only people still get a step each, as with the elders in Traditions of the Bluff. Everything else that counts for one objective is one step. Kill objectives and drops from several kinds of mob were already one step each, and still are.
- `/flow questdata <number>` shows what each of those spots is for, and which step Flow makes of them.

## 0.35.834

- **Flow's tabs now stand on top of the game's windows, like folder tabs.** Each one used to sit a few pixels into the window's top edge, so it could end up behind the window, as the Flow Quest Log tab did on the map. Now its bottom edge rests on the window's top edge, so the tab and the window no longer overlap. This applies to every Flow tab: Flow Talents, Flow Key Bindings, Flow Professions, Flow Batch, Flow Improvements, Flow Quest Log on the map, Flow Banker on your bags and the bank, Flow Auctions, your gear set icons on your bags, and the Accept ticks on the quest window.
- **Where a window's art sticks out above its frame**, such as a portrait or a title bar, the tab stands on the art.
- **When a window is at the very top of your screen** (the map made full size, say), there's no room above it, so the tab drops just inside the window's top instead of going off the screen.
- `/flow buttons` says where each tab stands: on the window's top edge, or inside it.

## 0.35.833

- **Fixed a self-test that called Flow's logo missing when it was there.** The Flow button on the world map and the minimap button show the logo cut to a circle. Once a picture is cut round, the game reports it by the name of the cut ("mask40") instead of the picture's file, so the test failed. Both buttons now draw their round icon the same way, and Flow keeps which picture each round icon shows, so a test or the diagnostics can tell. Nothing changes on screen.

## 0.35.832

- **Your Flow key uses a quest's item on the creature you target, even a neutral one.** Kodo Roundup's kodos are neutral, so the game lets you attack them. When you targeted one to use the Kodo Kombobulator on it, Flow counted that as an enemy and the key switched to your rotation (a Wrath on the kodo). Now, when your step is to use something on certain creatures and you target one of them, the key uses the item first, wherever you are. You still get your spells when you target any other enemy. The key also uses the item anywhere in the kodos' area now, not only at Smeed's camp (0.35.830 moved the step there). The item's button on the quest's row in Flow Tracker doesn't depend on where you stand.
- **Creatures an objective counts get a mark over their nameplates, neutral ones included.** "Kodos tamed 0/5" doesn't name the kodos, so the Aged, Dying and Ancient Kodos got no Flow mark. Now each one shows the Kodo Kombobulator's icon and your count, or a skull when the quest gives you nothing to use on them. While the kodos are your current step they get Flow's purple dot, whatever their reaction. `/flow quest` and the diagnostics list "use on" creatures, and say why a nameplate has no purple dot.

## 0.35.831

- **No more hitch every half minute.** Every 30 seconds out of a fight, Flow checks your bags again for an upgrade it might have missed. It used to forget every verdict on your bags and decide them all again at once: a hitch of 60 to 78 ms, twice a minute. In the last session it never found a missed upgrade. Now it decides one bag slot per frame, so you shouldn't feel it. It still finds and announces any upgrade it missed.
- **/flow perf now says what makes the route planner slow.** Each plan is timed in parts: the distance to every spot of every step, the visits to groups of spots, putting the steps in order, keeping the first step, this area first, and dropping optional steps. Beside the parts it counts how many distances the last plan worked out, and how many of those went through your flight paths or your learned trips. The planner took 45 ms a plan in the last session, and once 211 ms. The next session will show which part to fix.
- **/flow perf has a new row, "bags: deciding an item".** It times each bag item Flow decides afresh, split by the rule that decided it. Every bag change makes Flow decide your whole bag again. That's behind the 50 ms hitches from the bag icons and the Flow key's upgrade check, and this row will show which rule costs the most.

## 0.35.830

- **An objective that's counted somewhere else now shows where you actually do it.** Kodo Roundup's "Kodos tamed 0/5" showed a small area around Smeed Scrabblescrew at his camp, where there are no kodos. Questie files it as "kill credit": counted for one creature, but done to the creatures it lists. Here that means using the Kodo Kombobulator on the Aged, Dying and Ancient Kodos out in the Kodo Graveyard, and the count goes up when they reach Smeed. Flow had no place for that kind of objective, so it used the quest's other spot, the camp. Now the step covers the spots of the creatures it lists, the arrow looks for each of them, and the step's tooltip says "Use the Kodo Kombobulator on Aged Kodo, Dying Kodo or Ancient Kodo". It's the same for every quest of this kind: using a thing on creatures, taming them, or killing one of several kinds for one count. Flow only falls back to the counting spot when the quest data doesn't say where those creatures are. The same creatures now also count for the quest's map pins, for the zone the quest is done in, and for `/flow questdata`.

## 0.35.829

- **Items from a quest you dropped are no longer kept forever.** A quest you abandoned wasn't "done", so its items said "keep: a quest you haven't done uses it" for good. Flow now knows which quests you dropped, from its quest journal: you took one, and it left your log with no hand-in. An item only that quest used now says so: "Encrusted Tail Fin in your bags: for Encrusted Tail Fins, which you dropped: sell it." With no vendor price, it says to destroy it. Flow never destroys anything itself.
- **The same goes for quests you can't finish any more:** a holiday that's over, a quest the game won't give you again (you're past its top level, another quest closed it), and quests 10 or more levels below you.
- **Still kept:** an item that starts a quest, so you can take it again. Also kept: an item another quest uses that you can still do, an item a profession of yours uses, and a dropped quest's item when your route offers that quest again.
- **An item a quest handed you counts too, whatever its kind**, such as the Crate With Holes for Blueleaf Tubers. Before, only items of the game's Quest kind were checked. An item a quest only asks for, such as a Mark of Honor, has other uses and is left alone.
- **In Flow Improvements, a leftover line with no step to open now opens the item's tooltip**, so you can find it in your bags.
- **New setting under Loot and selling: "Sell a quest item you chose to sell".** It comes ticked, as before: a quest item you chose to sell in the Flow Banker is sold. Untick it to let Flow's quest rules decide instead. A quest item your log uses is then kept, even if you chose to sell it. Two contributors had switched this back and forth, so now you can pick either way.

## 0.35.828

- **A quest Flow leaves to you says why.** When Flow doesn't accept a quest because it isn't on your route, the log and the diagnostics now say the reason when Flow knows it, such as "a level 35 quest, 3 above your level 32; Quest levels takes up to 2 above you". That's what happened at Felgur Twocuts: Khan Dez'hepah is 3 above you at level 32, so it waits until 33 (or pick a higher limit under Quest levels in the Flow menu).
- **The quest journal says who took each quest and its level** ("took Kodo Roundup (a level 33 quest, by Flow)", or "by you"), so a quest you didn't expect in your log can be traced back. `/flow journal` shows it.

## 0.35.827

- **Flow has a logo:** three gold currents that meet in one arrow. It's on Flow's round button on the world map, on Flow's minimap button (where the spyglass was), on the Flow Tracker's and Flow Router's title bars, and beside Flow in the game's add-on list. The other Flow windows keep icons of what they're about.

## 0.35.826

- **The quest offered straight after a turn-in is accepted for you again.** Since 0.35.791, Flow takes a quest when it's on Flow's route (or everything, with Accept everything ticked). But the route only hears of a quest a turn-in unlocks a second or two after the turn-in, and the game shows that quest at once: the NPC's list again (Takata Steelblade's two quests after Alliance Relations), or the next quest's page right after the reward (Warug Bonesplitter's The Burning of Spirits). Flow said "not on Flow's route" and left it to you; talking to the NPC again worked because the route had caught up by then. Now a quest the route refuses just after you turn in or accept one waits up to 6 seconds for the route, then is decided again while the window is still up. Every way a quest is offered goes through the same decision: an NPC's list, a plain list, the next quest after a turn-in, a quest an item starts, and a quest your party shares. Holding Ctrl (or Shift) still leaves it to you, and it now does for a party member's shared quest too. The diagnostics have a new "auto accept" part listing each quest window and what Flow decided, and why.

## 0.35.825

- **Flow's self-tests no longer fill your problems list with route warnings.** Every reload on a developer install added three "the route was asked to start with one step (arrived) and started with another" entries (102 so far). They came from Flow's own tests and were saved as if they were yours. Changes the tests make are no longer recorded, and the ones already saved are dropped at your next reload.

## 0.35.824

- **Flow now learns the game's flight routes.** Each time you open a flight map, Flow reads the stops each flight makes, so the world map and the route can show "Ratchet via Crossroads" and time flights along the real stops. On WoW: Forever it had never learned a single route: it took the place where each leg of a flight starts as the place it lands, so nothing added up. It now reads where each leg lands, and tries the other reading too in case a client answers the other way round. Open a flight map once at each flight master to fill it in.

## 0.35.823

- **A Flow window updated by your click comes to the front.** You clicked Flow Quest Log (it came forward), then clicked another quest in it. Flow Quest Line showed the new quest but stayed behind the log. Now any Flow window that a click in another window opens or updates comes to the front, as if it had just been opened. A moment later it's brought forward again, in case the game raises the window you clicked in after the click.
- **Flow Quest Line closes with Flow Quest Log.** Closing the log left Flow Quest Line on screen. A Flow window opened from another now closes with it. You can still close it on its own, and the other stays open.
- **A Flow window's close X is always on top of its contents.** Flow Quest Line's X could end up under the window's own rows, so it couldn't be clicked. Each time a Flow window comes up, its title bar and the X on it are put above everything else in that window.

## 0.35.822

- **"On the minimap only" now holds on a Custom route.** With profession steps set to show on the minimap only, a Custom route still made them steps of its own: "Pick Liferoot: Herbalism 190 -> 225" was step 1 of "Custom route: Hate the Hatefury", on the arrow, the banner, the Flow Router and the Flow Tracker. Since 0.35.367 a Custom route kept every profession step on the main route. Now the way you choose under Route, Profession steps (on the minimap only, a faint needle, a small arrow of their own) holds in every mode: Shortest, Most XP, a Custom route and a dungeon run.
- **A profession step you picked yourself still leads.** One you made your next step with its ^, or put on your Custom route on its own (from Flow Improvements, or the dot), stays on the main arrow as before.

## 0.35.821

- **New: Pick up quests I'll grow into.** It's in the Flow menu, under Quests, below how far above you a quest may be. It's off as it comes and hasn't been tested much yet. When it's on, Flow can offer a quest one level past your limit, if Flow expects you to reach that limit before you leave the zone. With the limit at +2, a level-35 quest is offered at level 32 if you'll be 33 before you leave. The quest waits in your log, locked, until then. That saves a trip back to its giver.
- **Flow works it out from the quests on your route in this zone.** Quests in your log count in full, and quests you'll pick up here count half. Kills count the share of XP you've earned from kills so far, and a fifth of the steps are taken as skipped, so Flow leans towards waiting. If you'd leave before the quest opens, it isn't offered: carried away, it would open somewhere else and send you back.
- **Only when it's safe to wait for.** Flow never offers elite or dungeon quests this way, or a quest whose giver is more than 200 yards from your way. It needs 10 free quest log slots, and offers 5 at most at once. It's off in a group, at max level, with "Hold hard and elite quests while solo" off, and with "Any level" picked.
- **Flow decides once per level and zone, so the offers don't come and go as you play.** A new zone counts once you've been there 20 seconds. The quest's tooltip says when it opens, and so does its locked step once you have it.

## 0.35.820

- **A quest you haven't picked up shows what it really pays.** Flow guessed a quest's XP from its level, and on Forever that guess was often about twice too high: it said "about 2815" for a level-33 quest, but Magram Alliance pays 660. With Questie installed, Flow now reads each quest's XP from Questie's data, which matched every quest you've handed in exactly. The step's tooltip says "XP: 660". Flow still uses the game's own number for quests in your log, and only guesses ("about") for a quest Questie doesn't know.
- **Most XP orders your route by these numbers.** A quest that pays little now waits behind one that pays well. A dungeon run's worth on the Dungeon key and the zones Flow suggests for your level count each quest's own XP too.
- **A quest far below you still pays half.** On Forever, XP drops to 80% at 6 levels below you, 60% at 7, then stays at half. Flow counted it down to a tenth, as in classic.
- Without Questie, nothing changes.

## 0.35.819

- **Flow Dungeon Map lists a dungeon's bosses and what each one drops.** Since the map started showing the game's own pictures, it showed no bosses at all. Now a list beside the picture shows each boss, with its drops under it. The game gives each item's name, icon and tooltip. Point at a drop to see the game's tooltip, and shift-click it to link it in chat. An item the game hasn't sent yet says "Loading..." and fills in when it arrives.
- **The drops that fit you come first.** Each one has the same spec marks as your bags: an arrow for each spec, up if it's better than what that spec wears, down if worse. Upgrades for the spec you level as come first. Next come things a quest of yours needs, marked Quest, then the rest. A drop also says how many you carry.
- **The bosses are in the order you beat them.** The game doesn't say where a boss stands, so bosses aren't marked on the picture. Until you've beaten them, they're listed in the loot list's order, which isn't the way through: in The Deadmines it puts Cookie after VanCleef. Each run, Flow learns the order from your target dying and the bosses you loot. A boss's name comes from what the game showed when you targeted it or pointed at it. Before that, it comes from the game's Dungeon Journal or Questie.
- When a boss drops something Flow's list doesn't have for it, Flow keeps that and shows it under the boss as "dropped for you".

## 0.35.818

- **Flow learns the paths you walk in Kalimdor again.** Flow keeps up to 6,000 points of walked trail on each continent. Kalimdor had filled up, and joining nearby tracks freed nothing, so since 11:14 this morning nothing new was learned there. When a continent is full now, Flow forgets what it knows least: first the ends of tracks you walked only once, oldest first, then the least-walked points anywhere. That frees a tenth of the room. Roads you use often stay. It happens at the next `/reload`.
- **Flow Dungeon Map shows every floor of a dungeon's picture.** Flow only looked for floors 1 to 6, so Shadowfang Keep, Blackrock Spire, Dire Maul, Naxxramas, Karazhan and others all showed exactly six. Flow now keeps looking until three floors in a row are missing, up to floor 20. A floor counts only if all twelve parts of its picture load, not just the first. With many floors, the buttons get narrower and show only the number; point at one to see its name. A dungeon wing such as Scarlet Monastery Graveyard shows its dungeon's picture. Flow also tries a few more file names, such as CoTStratholme for The Culling of Stratholme and Ahnkahet for Ahn'kahet. Flow looks again once after this update.
- **The diagnostics say what Flow tried for a dungeon with no picture.** For each dungeon on your route or at your level, the diagnostics now list the file names Flow tried.

## 0.35.817

- **Flow windows no longer mix together when they overlap.** With Flow Dungeon Map, Flow Quest Log and Flow Quest Line open at once, their parts were shuffled: Flow Quest Line's title bar sat among Flow Quest Log's rows, and the dungeon's picture showed through Flow Quest Log's table. Every Flow window was drawn at the same depth, so one window's rows could land above another's background. Now a window is always wholly above or wholly under another. Clicking a window anywhere (its rows too), dragging it, or opening it brings the whole window to the front. A window opened from another, like Flow Quest Line from a quest in Flow Quest Log, opens in front of the one you clicked in, even if it was open already.
- The Flow windows you open are drawn on one layer, so any of them can come in front of any other. Flow Seller and Flow Batch moved up to that layer. Flow Tracker stays under the game's own windows, as before.

## 0.35.816

- **The Flow button on the world map is a small round button.** It was a wide block that said "Flow" and its version. Now it's round, in the game's gold ring, like Questie's button beside it, with Flow's spyglass inside until Flow has a logo of its own. Point at it to see Flow's version and what the clicks do. Click it to show or hide everything Flow draws on the map; right-click it to choose what's shown. While Flow's marks are hidden, the icon goes grey.

## 0.35.815

- **Tooltips in Flow menus stay on the screen.** Pointing at a dungeon quest in the Quests pop-out (Blueleaf Tubers) showed one line of text across the whole screen, off both edges. A menu tooltip's lines weren't wrapped, and one of them was the quest's whole description. Every line in a Flow tooltip now wraps at the usual width. If a Flow tooltip still comes out too wide, it's wrapped again as it opens, and it's always kept on the screen. With "Tooltips where WoW shows them" off, a tooltip opens on whichever side of what you pointed at has room.
- **A way back at every level of a Flow menu.** A menu that opens from a row of another menu (a dungeon, Lower level and finished dungeons, Every zone by continent) now starts with "< All dungeons" (or wherever you came from). If you're two levels down, "<< All dungeons" goes straight to the top. The same rows are at the top of each pop-out, so you no longer go down to the end of Quests to get back. Going back opens the menu you came from with its section popped out, as you left it. A dungeon's menu opened from its badge on a quest has "< All dungeons" too.

## 0.35.814

- **Five ticks in Flow Settings can be turned off again.** "Button 2 always shows its key", "Spells coming back beside the buttons", "The Flow key opens clams, crates and boxes", and "Ease off in raids, dungeons and battlegrounds" always came back on when you unticked them. "Hold hard and elite quests while solo" did the opposite: once unticked, it could never be ticked again. A self-test now flips each one off and on, and lint refuses the line of code that caused this.
- **Leaving Thunder Bluff for somewhere far takes the flight.** Flow hadn't learned a way down from the bluff on foot, because you'd only ever flown in and out. So it priced the walk to Desolace as a straight line over the mesa and the mountains (1,840 yd, about 4 minutes), and the flight to Shadowprey Village (about 6 minutes) lost. When Flow doesn't know a way out of a walled city, it now counts the walk the long way round, as the route planner already did. The arrow then leads to the flight master, and the arrow's words and the step's panel agree with it.
- **In Flow Router, steps waiting for a level fold together.** The rest of a quest that waits for one of its own higher-level objectives used to get rows of their own above the fold. For example, two lines of The Swarm Grows waited for Silithid Invader. Rows like that look as if you could do something now. They're now in "steps until you level or group", with the rest.
- A Flow Quest Log self-test was still looking for 0.35.806's words for a quest that starts from a dropped item. It now looks for the current words.

## 0.35.813

- **Flow Banker says why a quest item goes in the bank.** When a quest is handed in on the other continent, Flow Banker keeps its item in the bank until you get there. Its line now says which quest and where: "Stormheart's Still-beating Heart (Thundering Hearts: handed in at Undercity, across the sea)". Point at it for the whole reason, and chat says it too as the item goes in: "Flow will take you to a bank there first". Before, it only said "its quest continues on another continent".
- **The quest says its item is in your bank.** In Flow Router the hand-in reads "Turn in: Thundering Hearts (its item is in your bank)", and its details name the item. Flow Quest Log says "ready to hand in, in Eastern Kingdoms (its item is in your bank)" where it used to say only the continent.
- **When you land on that continent, the item comes out before the hand-in.** This already worked, and a new self-test now walks the whole trip. In Kalimdor nothing asks for the item. In the Eastern Kingdoms a "take Stormheart's Still-beating Heart out of your bank" step comes at the nearest banker Flow knows, and the hand-in waits for it.
- **The diagnostics no longer contradict themselves about a banked quest item.** The line read "in your bank: ... 0/1 (enough with what you carry)". It now says "1 in the bank, 0 in your bags, 1 needed", and that your quest log counts only your bags.
- Putting a quest item away is not a step on your route. A trip to a bank just to store one item costs more time than the bag slot is worth. Flow Banker does it when you're at a bank anyway, and when your bags are nearly full, Flow Improvements suggests a bank. Now it always says why, so it won't surprise you.

## 0.35.812

- **Flight paths is ticked again.** One of Flow's self-tests used Clear all on a custom route, and since 0.35.807 that also unticked "Flight paths" on your usual route, at every /reload. So no flight master steps and no flights showed on your route. Flow turns it back on once. If you had unticked it yourself, untick it again. Clear all on a custom route now leaves that tick alone, and Select all still turns it on.
- **The route no longer counts a step across the sea as "in your zones".** A step in a zone you picked on the other continent (Thundering Hearts in the Undercity, seen from Thunder Bluff) can only be reached by its zeppelin or boat. It no longer holds you to this continent's zones, and the diagnostics stop saying "zones check: WRONG" when the crossing is on your route.
- For Claude: the arrow's back-and-forth flips are kept across reloads, with the version, so the diagnostics can say which step they were on. The export marks steps waiting across the sea, and route-check says "waits in the Eastern Kingdoms" instead of "Flow has no step for it at all".
- Self-tests: three tests that were out of date now pass: the route menu's count with Flight paths as one tick, Route includes on a custom route, and Current zone only, which isn't offered in a city.

## 0.35.811

- **Flow Quest Log's header menus stay open, and so does the window.** Ticking something in a header's menu used to close Flow Quest Log. Now the menu stays open while you tick, and the window stays too.
- **Every header filter works the same way.** "Show all" starts ticked. Tick one value and only that shows (Show all unticks itself). More ticks add to it. Tick Show all to see everything again, or untick it to go back to just your ticks. In the Zones tab, the Zone header works the same way: "The zone you're in" is its Show all.
- **Which quests are you on?** A Log column marks each quest "In log" or "Ready", and in the Zones tab your own quests have a faint green row. The Line column says how far along each quest line you are: done, the part you're on, or the next part.
- **Quests are listed where you'd do them.** A quest now shows under the zone where its objectives are and where you'd take it, not just where the quest data files it (Hypercapacitor Gizmo showed under Thousand Needles). This applies to every quest. If one still looks wrong, point at it: the panel at the bottom says where it's taken, where it's done and where the quest data files it. A quest started from an item says so: "started from an item you carry", or the mob it drops from.
- **"Could drop" says what the quest is part of.** It says whether the quest stands on its own or is part 3 of 5 of a quest line, whether any later quest needs it, and whether your other quests take you to that zone anyway.
- **No more tooltips over the map.** What you point at in Flow Quest Log is described in a panel at the bottom of the window.
- **Show on map.** Each zone line has a "Show on map" link and each quest has a "Map" link, both opening the world map on that zone. With the map open, pointing at a quest marks where you'd take it (gold), do it (red) and hand it in (green).
- Flow Quest Log's tab on the quest log and the map now sits at the right end with the other Flow tabs, with an icon.

## 0.35.810

- **One Flow button on the world map, as Questie has.** The four round buttons in the map's top left corner (route, flight masters, walked paths, dungeons) are now one button: Flow's arrow, "Flow" and its version. Click it to hide everything Flow draws on the map, and click again to bring it all back. Flow remembers your choice. `/flow map off` and `/flow map on` do the same.
- **Right-click the Flow button to choose what Flow shows on the map.** Each thing Flow draws has its own tick: route, steps and quest areas (with "One mark a zone when zoomed out" and "Clean trail" under it), flight masters, paths you've walked (with "Made clean (roads)" under it), and the zone info card. The ticks start as you had the old buttons and settings. Ticking something while everything is hidden shows Flow on the map again.
- The same menu opens Flow Dungeon Map (or lets you pick any dungeon), Flow Quest Log and Flow Router. There is no separate Dungeons tab on top of the map: one Flow button keeps the map uncluttered. The Flow Router button by the quest log button stays where it was.

## 0.35.809

- **Button 2 and "spells coming back" now work the same for every class.** 0.35.808 worked from the druid's spell list, so a warrior, rogue, shaman or priest got almost nothing. Flow now knows what each spell is for, whatever your class: going in hidden (Stealth, Prowl), closing in (Charge, Intercept, Feral Charge), stopping a cast (Kick, Pummel, Shield Bash, Earth Shock, Counterspell), staying alive (Evasion, Shield Wall, Barkskin, Ice Block) and long cooldowns you plan a pull around (Innervate, Recklessness, Sprint). It also knows the form or stance each spell needs.
- With nothing due, button 2 shows your stealth spell, dimmed, when you can cast it where you are: a rogue's Stealth, or a druid's Prowl in Cat Form.
- Spells coming back shows these spells while they cool down, whichever form or stance you're in. Your class's other spells only show when their cooldown is 20 seconds or longer, so a 6-second strike never shows. Forms and stances (Ghost Wolf, Shadowform, Battle Stance) never show.

## 0.35.808

- **Button 2 no longer disappears when nothing is due.** In Cat Form with nothing targeted it showed only its Shift, Ctrl and Ctrl + Shift icons beside an empty spot. It now shows what its key casts, dimmed: Prowl in Cat Form (its cooldown counts down on it), otherwise your heal. Turn off "Button 2 always shows its key" (Your easy key) to hide it again when nothing is due; its key still casts your heal either way.
- **Fixed: holding Ctrl showed an old spell on button 2.** A hidden button 2 kept the last spell it showed (Prowl, from when an enemy was targeted), and holding Ctrl brought it back into view with that spell. It now shows what its key casts right now.
- **Spells coming back.** Small icons beside button 1 show the spells Flow suggests that are on cooldown and not on a Flow button right now. For example, Prowl shows there while you run in Travel Form, so you can tell whether it will be ready before you reach the next group. Each icon is greyed out with the seconds left. When the spell is ready it lights up for a few seconds, then goes away. Spells with long cooldowns, such as Rebirth, only show in their last 30 seconds. Turn it off with "Spells coming back beside the buttons" (Your easy key). `/flow comingback` says what it's watching.
- The diagnostics say why button 2's key shows what it shows and what a held Ctrl, Shift or Alt would show. They also list which spells are coming back.

## 0.35.807

- **A flight the route takes you on is now a step: "Fly from Freewind Post to Thunder Bluff".** It has a dot on the flight master, the arrow and the world map take you there, and the Flow Tracker and Flow Router list it. It comes first, the step it's for comes after it, and it leaves the route once you've taken off. That step then stays first until it's done. Standing at the flight master, the arrow says "Talk to the flight master: fly to Thunder Bluff", and the flight map rings Thunder Bluff.
- **Fixed: the step's line named a flight, but nothing took you there.** In Thousand Needles, the line read "(fly Freewind Post, Thousand Needles to Thunder Bluff, Mulgore)". The quickest way began with your hearthstone to Freewind Post, so the arrow stayed on the far step, and the map showed no way to Freewind Post. Now the flight is a step whether you walk to the flight master or use your hearthstone to get there. The card says which way is quickest.
- **Flight paths is now one tick in the route menu, with two ticks under it.** The same ticks are in Flow Settings (Finding your way, "Flight paths on the route").
  - **Ones to learn**: steps to learn the flight paths you pass and don't have yet. This was the old "Flight paths to learn" tick, and it stays as you had it.
  - **Add flights to the route**: the new flight step.
  Both start on. Untick Flight paths and nothing about flight paths is on the route. With "Add flights to the route" off, Flow works as it did before: the arrow still leads to the flight master when flying is quicker, the step's card says where to fly from, and getting there is up to you.
- Turning toward a flight master on the way to the step you were heading for no longer counts as the route breaking its promise. The same goes for a zeppelin's tower.

## 0.35.806

- **Flow Quest Log has a Zones tab: "am I done here?"** It lists every quest Flow knows of in the zone you're in, not just the ones in your log. Each zone gets one line at the top, like "Thousand Needles: 3 left for you (1 in your log, 2 to pick up), 2 above your level, 14 done", or "done for now" when nothing is left. Each quest gets a word: Pick up (on your route), Can take, Held, Too high, Low level, Needs quest, Run (a dungeon's), or Done. Quests in your log keep their usual word. A short reason sits on the row, and pointing at a quest gives the whole reason: "Desolace isn't one of your zones (tick it in the Flow Router's Zones, or /flow zones on Desolace)", "after The Swarm Grows", "level 36: hard for you yet, Flow plans it from level 34", "your quest log is full", or the reason a step is held. To look at other zones (Ashenvale, Desolace, Stonetalon...), click the Zone header and tick them. Quests for another race or class, or for an event that's over, are hidden unless you tick them in the What header. `/flow questlog zones` opens it.
- **Flow Quest Log has a Zone column**: the zone each quest is in, or the dungeon it's for.
- **Click a column's header to filter it.** What, Quest, Zone, Line and Lv each list their values with a count. Untick some to see only the rest, for example only Thousand Needles and Desolace, or only quests above your level. A header that is filtering shows in orange, and "Show all" clears it.
- **Fixed: the Flow Quest Log tab on the world map was drawn behind the map.** It now sits on top. Only Flow's own tab changed; the map is untouched.

## 0.35.805

- **Less work while you play, measured in your last session.**
  - **The world map opens without a freeze.** Opening it with walked paths on took up to 192 ms: Flow asked the game for the place of each of 6,000 trail points and sorted 7,400 joins again at every redraw. Now it works out each map once, from three of the game's answers, checked against two more. The joins are sorted only when your trails change.
  - **Buttons 3 and 4 do less out of a fight.** They were Flow's biggest cost while you weren't fighting (4.5 ms of every second, and a lot of memory to clean up). The list of your other spells for their presses is now kept until your spells change, not sorted again four times a second.
  - /flow perf now splits buttons 3 and 4, their plan, and the rotation's choice of spell into parts, so the next session shows what's left.

## 0.35.804

- Flow's log now says when a Custom route starts or stops waiting, and why. At 11:34 a Custom route made from Encrusted Tail Fins (an elite quest Flow holds back) gave a route of a single Herbalism step for 9 seconds. The record couldn't tell whether the Custom route was waiting, which would have shown your usual route instead.

## 0.35.803

- **The threat badge has room for "100%" when the game hides the number.** The game measured "100%" at 32 wide in the badge's font, and the badge kept 30 for it.
- **Diagnostics read more clearly**, so problems can be traced:
  - When the route was asked to keep a step first (you'd arrived at it) and started with another, only that session's record said which step. The last eight are now kept across reloads, and each one notes whether Flow's self-tests had just run.
  - The dungeon map section says which dungeons Flow Dungeon Map can show from the game's own picture files. It used to say "no map found" for dungeons that have a picture.
  - The events section says which event each active event quest belongs to, and the start and end dates of each dated event (Winter Veil: 15 December).
- A self-test of the step card's wrapped distance line checked the line's width on one line, which the game gives whether the text wraps or not. It now counts the wrapped lines.

## 0.35.802

- **A quest mob Flow holds off your route now says so in its tooltip.** An elite, or a quest too far above you, still gets its mark on the nameplate, but Flow leaves it off your route until you're stronger or in a group. Point at the mob and its tooltip says: "Flow isn't recommending this yet: level 33 elite, you're 32. Back on your route at level 36 or in a group. Some are fine solo: your call." The step's card says it's your call too.

## 0.35.801

- **Less stutter while you walk.** Your Kalimdor trail network was full, and tidying it made no room (6000 points stayed 6000), yet each tidy said there was room again. So every few seconds of walking Flow joined all 6000 points again, thinned them again, and redrew the world map's walked paths. That was up to 80 ms at a time, plus a lot of memory to clean up. A tidy that makes no room now leaves the network as it is, and it isn't tried again until you change "Walked tracks join within" in Flow Settings (Finding your way) or type `/flow paths tidy`. The problems list says so.
- **The world map's walked paths redraw at most every 10 seconds as you learn new trail points** (it was every half second, 50 to 200 ms each). Another map, zoom or a tidy still redraws at once.
- **A smaller saved file, so reloads and logouts write less.** Each auction house read was kept for Flow Hub's uploader twice and left at every reload for good: 13,600 price lines, 1.5 MB of a 3.4 MB file. Each read is now left three times, then dropped.
- `/flow perf` now times everything Flow runs often: every update loop, timer and game event, each named by the file and line that set it up. It also says how much garbage Flow makes against all add-ons together. This is on for a developer install; anyone can turn it on with `/flow perf deep on`. A run that takes 50 ms or more, or a job that runs three times in a row without changing anything, goes on Flow's problems list by itself.
- The self-tests now record their slowest tests, so the long reload when a new version is first tested can be cut where it costs most.

## 0.35.800

- **The threat badge on nameplates is a framed box now.** The coloured background spread past the badge's thin border line, and when it turned yellow or red it covered the line. The colour now stays inside the line, the line is always drawn on top, and the number sits in the middle. The box is a little larger too.

## 0.35.799

- **The threat badge can show when you're on your own too.** Tick "Show the threat badge on your own too" in Flow Settings (On your screen), or type `/flow threat solo on`. Alone, every mob is on you, so it reads 100% on red. It's handy for seeing the badge without a group. Before, it showed only in a group or with a pet out.

## 0.35.798

- **Fixed: Flow Dungeon Map never looked in the game's files.** The once-a-version check compared against a version number that didn't exist, so it thought it had already looked. It now looks about 20 seconds after your next login or reload, and the diagnostics say what it found.
- **Fixed: the nameplate threat badge could compare a hidden plate text**, which the game blocks and blames on Flow. Hidden text is now skipped.
- Two Flow Meters self-tests were from before you could pick several meters; one of them also left your meters changed after the tests ran. Both now set and restore the meters themselves.

## 0.35.797

- **The threat badge on enemy nameplates is bigger and warns you in colour.** It fits "100%" now, with the percent sign, and is a little larger all round. It turns yellow, then red:
  - **Not tanking:** yellow when you have more threat than the tank or reach 75%, red from 90% when you're about to pull it, and red once it's on you.
  - **Tanking:** yellow when someone in your party is closing on your threat, red when they're about to take it or it's already off you. Dark while it's safely yours.
- **The colour now works in a fight too.** The game hides threat numbers from add-ons in combat, so the badge stayed dark. The colour now comes from bars the game fills itself. Whether your game allows this is checked the first time and shown in the diagnostics. If it doesn't, the badge stays dark as before.

## 0.35.796

- **Flow does much less while you play, and waits out your fights.** The game hitched every few seconds, and Flow was a large part of why: it worked out the whole route ten times a second just to point the arrow, about 26 ms of every second and over 2 MB of memory to clean up. Now:
  - The arrow works the route out twice a second while you move and less often while you stand. Between those looks it only turns with you, and the minimap dot follows you, which costs almost nothing. A new waypoint or a change to the route still shows at once.
  - In a fight, the route waits until the fight is over, or 20 seconds at most. The arrow looks once a second, and background jobs like the game map pin, your Custom route's check and the dungeon-run line pause.
  - Out of a fight, your Flow key picks its spell four times a second instead of ten. A new target, a held Ctrl, Shift or Alt, or the start of a fight still updates it at once. In a fight it's ten times a second, as before.
  - The bank step checks your bags only after they change, and only when you're standing out of a fight. That check took 40 ms in one frame every time the route refreshed.
  - The route refreshes on its own once a minute instead of every 30 seconds. A quest, item or level change still refreshes it at once.
- **Flow's performance report says which part of the arrow costs what**, with the memory each part makes. Its smaller timers now have rows of their own too.

## 0.35.795

- **Fixed: the step card's distance line wrote over the step's name.** A long one, like "10344 yd ~10m 42s by air (fly Sun Rock Retreat, Stonetalon Mountains to Freewind Post, Thousand Needles)", wrapped upward from the bottom of the card's coloured band, over "Turn in: Parts for Kravel". It now has its own line under the step's name, and the band is as tall as both. The arrow's drawer uses the same band, so it's fixed there too.

## 0.35.794

- **Fixed: the Flow Quest Log tab is back on the world map.** It hung off the map's quest list, which is closed whenever the Flow Router sits beside the map, so the tab vanished with it. It now stands on the map window itself, drawn over the map.
- **The arrow's timing is split up, to find the stutter.** Flow's performance report (in the diagnostics, `/flow perf`) now gives the arrow's walk-or-fly plan and its look-up of the ways between zones rows of their own. When the game stuttered every few seconds, the arrow's row had grown to nearly three times its usual cost and couldn't say which part. Nothing it does has changed.

## 0.35.793

- **Holidays end cleanly, without a reload.** Flow now reads each event's dates itself and looks every five minutes. When an event ends while you play (Winter Veil ends on 2 January at 10:00), its quests leave your route at once, ones in your log read **Could drop** in Flow Quest Log ("Winter Veil is over: its people are gone"), and a chat line says so. When one begins, its quests can be on your route straight away. Before, the game's start-up view held until your next reload.
- **Quests Flow's quest data doesn't have become steps.** When an NPC offers you a quest the quest data doesn't know (WoW: Forever's own, its holiday quests too), Flow keeps it: its title, level, the NPC and where they stand. It becomes a step to pick up, like any new quest worth your level. When that NPC later shows their quests without it, it's gone: no step, and Flow Quest Log says you could drop it. One another of your characters was never offered (another class's) isn't counted as gone. `/flow places share` shares them with every Flow player.
- **Flow Dungeon Map looks in the game's own files.** The game's map list has no dungeons on WoW: Forever, so once a version, a little after login, Flow tries each dungeon's picture files by name and shows any it finds, each floor on its button. The diagnostics say what it found, and how this client tells a missing picture, so we can see whether it works.

## 0.35.792

- **A step's card opens its quest in Flow Quest Log.** Click a quest's step in the Flow Tracker or Flow Router and the card's link now reads "Open in Flow Quest Log". It opens Flow Quest Log scrolled to that quest, with its row lit in orange, and the card steps aside so you can read it. It used to select the quest in the game's quest log.
- **Fixed: the card's distance line ran off the side of the card.** A long one, like "1872 yd ~5m 02s by air (fly Sun Rock Retreat, Stonetalon Mountains to Zoram'gar Outpost, Ashenvale)", stuck out past the card's left edge. It now wraps inside the card's coloured band, which grows to fit. The same goes for the arrow's drawer.

## 0.35.791

- **Two ticks on the quest window say which quests Flow accepts for you.** A Flow bar stands on top of every quest giver's window:
  - **Accept Flow's route** (on to start with): only the quests your route has you pick up, and a quest an item of yours starts. Any other quest is yours to take, wherever you are.
  - **Accept everything**: every quest anyone offers, grey ones too. Flow's route greys out under it, since everything includes it.
  - With neither ticked, nothing is accepted for you. Finished quests are still handed in, as before.
  Holding Ctrl (or Shift) as you click the NPC still leaves it all to you, whatever is ticked. Repeatable hand-ins are always yours, since they spend things. The same two choices are in Flow Settings (Quests), and `/flow accept route`, `/flow accept all` or `/flow accept off` set them too.
- Before, Flow accepted any quest in the zones you'd ticked. Now, with Flow's route ticked, a quest that isn't on your route (one too hard for now, or one Flow is holding for later) stays for you to take.

## 0.35.790

- **Flow Quest Log.** Every quest in your log with what to do with it. **Do now**: it's on your route. **Later**: held until a level or a group, on the other continent, or outside your zones (the reason says which). **Run**: a dungeon's or a battleground's quest. **Could drop**: it stands on its own and is held for your level or 4+ levels above you, so nothing on your route needs it; it says who gives it again. Each row has its chain badge (D or 2/10); click a row for Flow Quest Line. A Drop button asks first, then abandons the quest. Nothing is ever dropped by itself. Open it from its tab on the game's quest log, or `/flow questlog`.
- **Changing continent.** When you come out on another continent (zeppelin, boat or hearthstone), a chat line names the quests you left behind that you could drop, and `/flow questlog left` shows just those with their Drop buttons. Turn it off in Flow Settings, Quests.

## 0.35.789

- **Cities aren't picked any more: Flow brings in what you need from them.** A city isn't somewhere you quest, so it's gone from the zone lists. Whatever zones you pick, Flow brings in from every city:
  - your class quests;
  - a quest that sends you into one of your zones, marked "(leads to Hillsbrad Foothills)";
  - the next part of a chain into your zones, and profession quests, while you're there anyway.
  The rest of a city's quests stay off your route. A grey line under your zones says so.
- **In a city Flow accepts only the quests your route has there.** Before, with the Undercity ticked, Flow took every quest from anyone you spoke to there, and your log filled with quests that had nothing to do with your zones. The others are now yours to take, and no "Quest here" bar comes up in a city. Turn-ins still happen everywhere.
- Cities you ticked before are simply no longer read. "Current zone only" isn't offered while you're in a city, since it would leave you with no zones.

## 0.35.788

- **Fixed: at a flight master, Flow still said walk when flying was far quicker.** At Zoram'gar Outpost with The Den next, the walk round by the Barrens is about 17 minutes, and flying to Sun Rock Retreat about 5. But Flow also priced "walk to this flight master, then walk on from it", and that walk went straight over the mountains, about 3 minutes. All walking, it came out quickest, so the flight was never weighed. Now only a way with a flight, a ride or a cast in it is weighed against the walk you'd really make, and the arrow sends you to the flight master.
- `/flow transit` (and the diagnostics) now show the walk as the arrow measures it, and the quickest way that isn't all walking beside it.

## 0.35.787

- **Fixed: the arrow stopped moving (since 0.35.785).** 0.35.785's change, which weighs a flight against the real walk, gave a new function a name Flow already used for the hearthstone's walk. The other one won, so the arrow hit an error ten times a second and stood still. The flight check now works as 0.35.785 meant: at Zoram'gar with The Den next, the arrow leads to the flight master for Sun Rock Retreat.
- An error like that one now shows on Flow's problems list (`/flow problems`), so it's caught the next time it happens.

## 0.35.786

- **Flow Quest Line.** A quest step in the Flow Router now wears a small badge. **D** means it's a dungeon's quest: click it for that dungeon's quests and what each one is for you. **2/10** means it's quest 2 of a 10-quest chain: click it for Flow Quest Line, the whole chain in order, each quest marked done, in your log, ready to hand in or still to take, with who gives it, and a button to add what's left to your custom route. A quest with no badge stands on its own, so you can drop it without losing a chain. Also `/flow questline <quest number>`, and in the Flow Tracker's right-click menu.
- **Only this step.** Click the dot on the Flow Router's top row and your custom route becomes just that step: nothing else on the route or the map, no errands riding along. Click the dot again to go back to your usual route. When the step is done, you're back on your usual route by yourself.
- **Add its quest line.** Right-click a quest step in the Flow Router or the Flow Tracker: "Add its quest line to your custom route (not as next)" adds every quest left in its line, beside what's there, without changing your next step. After "only this step", it turns that step into its whole line.

## 0.35.785

- **Flow offers the flight when the walk goes the long way round.** At Zoram'gar Outpost with The Den next in Stonetalon, Flow had you walk all the way round by the Barrens (about 17 minutes) instead of flying to Sun Rock Retreat. It knew the walk went that way, but weighed the flight against the straight line over the mountains (two minutes), so flying never looked quicker. Now the flight is weighed against the walk you'd really make, and the arrow leads to the flight master.

## 0.35.784

- **Reloads stop re-running Flow's self-tests every time.** Three of Flow's own tests failed at the last reload, so every reload ran all of them again (about 4.6 seconds). One was a slip in the code that turns down quests outside your zones: the note about which quest it turned down went missing when another quest in the list was taken. It's fixed. The other two checked the tooltips of buttons 3 and 4 while the game was closing its windows for the reload. They now check what Flow writes into the tooltip, and note what the game did with it, so the next report shows which side lost it.

## 0.35.783

- **What a quest gave you, left in your bank, comes out before the quest sends you anywhere.** Arikara needs the Incendia Powder you got for it to light the Sacred Fire. With the powder in the bank, Flow sent you to the fire anyway, though Flow Banker knew the powder was for Arikara. Now there's a step at a banker to take it out, and the quest's other steps wait for it. The same goes for anything a quest needs before the rest can be done.

## 0.35.782

- **Clicking a zone's numbered mark on a continent's map opens that zone**, as clicking the zone itself does. The big marks used to swallow the click, so you couldn't click into a zone they covered. Hovering still shows the mark's steps.

## 0.35.781

- **What a held quest needs first waits with it.** Goblin Sponsorship's blueprints are held until level 35, and now so is getting Cozzle's Key for them, instead of the key being a step on its own.

## 0.35.780

- **A quest's objectives are held together.** When one part of a quest is held off the route for your level (a level-36 quest at 32), the rest of it waits too, since you can't hand it in until then. Before, To Steal From Thieves held Kenata's head until level 34 but still sent you across Arathi for Marcel's and Fardel's. The Flow Router says what each one waits for.

## 0.35.779

- **Quests are accepted for you only in your zones.** Flow still turns in finished quests anywhere, but in a zone you haven't ticked (Flow Router, Route, Zones) it leaves new quests to you, and says so once. Take one yourself and the "Quest here" bar comes up straight away; press it and the zone is ticked, and from then on its quests are accepted for you. A quest your route itself sends you to pick up there (a class quest in a city) is still taken.

## 0.35.778

- **A city you tick is a hub, not a place you quest.** Its class quests come onto your route (and may take you there), marked "(class quest)". The next part of a chain, a breadcrumb and a profession's quest from that city join only while another step of yours takes you there anyway (a hand-in, an objective, a trainer, the bank, a flight path), marked "(while you're here)". The rest of a city's quests (deliveries, tours, reputation) stay off the route. So you can keep all the cities ticked without them flooding it.
- In the Flow menu's zones, the cities come after the other zones, under a line saying what ticking one means.

## 0.35.777

- **A city's inn is suggested for your hearthstone only when your route ahead is round it.** At least 5 of your next 10 steps (outside the city) must be within about 3,000 yards of it, more of them nearer it than your home, and none of your ticked zones across the sea may still have quests of yours open (the hearthstone is how you'll get back there). Passing through a capital for a hand-in or a dungeon's quest no longer brings the suggestion.
- **Each inn is suggested once a visit.** Leave its zone without setting your home there and it isn't suggested again until you change your zones.

## 0.35.776

- **No "set your hearthstone here" when you're only passing through.** In the Undercity to hand in a quest and pick up a dungeon's, Flow offered to set your hearthstone there. Now an inn counts as one you're questing from only when a quest you took by it has objectives round it (within about 1,500 yards, on your route): a dungeon's quest, a hand-in or a quest whose next part is elsewhere means you're passing through. Your quest steps count for an inn only round it too, so steps across the Eastern Kingdoms no longer make the Undercity look like home. When there's no step, Flow's hearthstone line says why.
- The Flow menu's self-test for the Profession steps tick follows its new name.

## 0.35.775

- **The route sticks with a step you rode a zeppelin or boat for.** Once you land, that step stays first until it's done, as one you took a flight or used your hearthstone for already did. (Off the Grom'gol zeppelin at the Undercity, the route had turned to the zeppelin to Orgrimmar.)
- **Flow notices when the route doesn't stick with you.** When it sent you toward a step, you went, and before that step was done another went first (not one on the way, not one you picked), Flow keeps a record: how far you'd come, what took over, and which kind of rule did it. The kinds are counted over time and listed in the diagnostics ("broken promises"), so each kind can be fixed for every case at once.

## 0.35.774

- **In a zone you didn't tick, your own quests get done while you're there.** Unticking a zone now means "no new quests from it", not "ignore it". While you stand in it, the steps of quests already in your log (objectives, hand-ins) count as part of your zones and come first, and its errands (vendor, repair, bank, buying a quest item) don't wait. Before, a hand-in in the Undercity waited behind eight zones in Kalimdor while you stood at its zeppelin tower. Quests to pick up there still stay off the route, and one far above you still doesn't hold you.

## 0.35.773

- **The zeppelin to Orgrimmar waits while there's more to do on this side.** Off the Grom'gol zeppelin in Tirisfal, the route put "Zeppelin to Orgrimmar" first, ahead of the Undercity and Silverpine steps, because you stood by its tower with your hearthstone ready. But your hearthstone is set in Kalimdor: it wouldn't have brought you back. Now a zeppelin or boat home comes first only when your hearthstone is ready and set on the continent you're on; otherwise it waits for the steps left here ("Go here next" on it still takes it now).
- A flight you've taken always counts as one you can take again (Moonglade's ride to Thunder Bluff was forgotten by the 0.35.767 change).
- The Flow menu's route tick for profession steps reads **Profession steps**, apart from the Professions window.
- Self-tests brought up to date with this session's changes (six of them failed in the diagnostics).

## 0.35.772

- **Quicker reloads: the auction price history is read only when it's needed.** Flow's saved data was 17.5 MB, 14.6 MB of it auction prices, and the game read and wrote all of it at every reload. Now the history lives in a second add-on, **FlowPrices**, that Flow loads only at the auction house, in Flow Prices, Flow Trader or Flow Banker's prices, or on an item tooltip with Ctrl held. Flow's own data keeps just the latest price of each item, for bag icons and the Flow Seller. The first time, a few seconds after login, the history moves over by itself.
- **The price history is slimmer.** Each item's prices were kept twice (an older list and the history); now once, up to 32 points an item. And the copy kept under your realm's name from before the game stopped giving Flow its name is merged into the one in use.
- The release zip has two folders now, **Flow** and **FlowPrices**: install both (the CurseForge app does). Without FlowPrices, Flow keeps the history in its own data, as before.

## 0.35.771

- **The diagnostics say how long loading took**: Flow's own files, the game reading Flow's saved data, Flow setting up, and the rest of the way into the world, so changes that make reloads quicker can be measured.

## 0.35.770

- **Faster reloads on a developer install: the self-tests run once a version.** They had grown to 7.8 seconds of every reload. Now they run at a reload only when this version of Flow hasn't been tested yet, or the last run had a failure; otherwise the diagnostics repeat the last run's result. `/flow test` still runs them any time, and `/flow test reload` runs them at the next reload. (A release never ran them by itself.)

## 0.35.769

- **The zeppelin's step now comes before the step it's for.** "Zeppelin to Undercity" was on the route 11th, after the Silverpine and Alterac steps it's the way to, while the arrow already led to the tower. Now the step it's for waits for it: the tower is your next step after anything left in Stranglethorn on the way.

## 0.35.768

- **The Grom'gol zeppelin is a step on your route.** When the quickest way to your next step starts with the zeppelin to Undercity, the route gets "Zeppelin to Undercity" at Grom'gol's tower, with its own circle on the map, a line in the Flow Router and the arrow leading there. It leaves the route once you've landed. (Before, only the arrow went to the tower, and the route showed no step there.)

## 0.35.767

- **No flight across the continent that you can't take.** In Booty Bay the map drew a straight line to the Undercity and the arrow said "fly from Booty Bay to The Sepulcher": Flow took any two flight paths you have on one continent to connect, until a flight map said otherwise. The game only flies you through flight paths you have, so now Flow counts a flight only when a chain of yours joins the two ends (none more than 6,000 yards from the next), you've flown it before, or a flight map said you can. From Booty Bay, with nothing of yours nearer than Silverpine, the way north is the Grom'gol zeppelin or on foot.

## 0.35.766

- **Flow Improvements: a Waylaid Crate says what it takes again.** "Journeyman Herbs takes one of: ." listed nothing: the game puts the crate's whole list on one tooltip line, and Flow read only one bundle a line. It now reads "10 Stranglekelp, 10 Bruiseweed, ...", and your Flow key fills the crate when one of them is spare.
- **A spell that's red at the trainer because it's a talent says so.** "Insect Swarm: after something first" now reads "after you take its talent (the trainer shows it red until then)". When Flow can't tell why a spell is red, it says it may be a talent or a quest.

## 0.35.765

- **The Grom'gol zeppelin to Undercity is a way to travel.** From Stranglethorn, Flow now weighs walking to Grom'gol and taking the zeppelin, and when that's quicker the arrow leads to the tower and says so ("400 yd to the zeppelin at Grom'gol: ride to Undercity"). It's kept with the other boats and zeppelins; a zeppelin that stays on one continent is never a step of its own.
- **No more flights the game won't let you take.** In Booty Bay the arrow said "fly from Booty Bay to Undercity", because Flow took any two flight paths you have on one continent to connect. Now each flight map you open tells Flow where you can fly from there, and a flight it says you can't take is never planned. Open Booty Bay's flight map once and Flow knows. The diagnostics list the flights the game said no to.

## 0.35.764

- **No more flight paths to learn across the continent.** Off the boat in Booty Bay, after learning the flight path there, the route sent you to learn Bagruk's in Searing Gorge and then Gorkas' in the Hinterlands. A flight path to learn is now a step only when its flight master is within 2,000 yards of you. The further ones come onto your route as you get near them. The diagnostics list the paths on your route, what a flight there would cost, and the ones left out as too far.

## 0.35.763

- **The arrow no longer swaps your next step for a far one that saves a few yards.** Heading into Ratchet for Wharfmaster Dizzywig, the route jumped to Blackfathom Deeps and then to Brakkar's flight path in Ashenvale, so the arrow left the flight master for somewhere else. A far step at the edge of what Flow plans comes and goes as you move, and each time it came back, an order that was only a little shorter took over. Now the step you're heading to stays first unless another order makes the trip clearly shorter (15% and 200 yards). The log says when it kept one and what the other would have saved.

## 0.35.762

- **The click card shows what a macro casts**, with its icon ("LMB Healing Touch" for the F Healing Touch macro), instead of "a macro" with a question mark. `/flow clicks` names the macro and its spell too.
- **Why no drink was suggested, from what the game says.** With your mana hidden, Flow sees you're low only when the game reports a heal as "not enough mana", and an answer it hides reads as "can cast". The diagnostics' drink line now says what the game said of each heal, and how often this session a heal was out of mana or its answer was hidden. Once that's known, the drink suggestion can be fixed properly.

## 0.35.761

- **Flow Look: one press targets and tags.** Its macro now targets the name and casts your ranged tag spell in the same press, only on a live enemy it found (the game's own checks), and puts your old target back if none was in reach. A macro can't tell whether a mob is someone else's, so Flow checks between presses: while a matching mob in sight is someone else's, the press only targets, and the next tags once Flow sees it's free. The button says which ("Target and tag Saltstone Basilisk (in sight)", "Someone else's in sight: target first, then tag").

## 0.35.760

- **Fewer false alarms in the press audit.** An item that casts its own spell (a Silk Bandage casts "First Aid") counts as what the button showed. A press the game refused ("Not enough mana") no longer takes the blame for the next key's cast, as when Healing Touch on button 2 was refused and your Wrath followed.

## 0.35.759

- **The Flow Seller stands under the vendor window** again, folded to its title bar or open (a click on the title bar; Close folds it). It no longer has a tab on your bags.
- **Your sell and keep choices from anywhere: Windows, Seller overrides** in Flow's menus opens them (Flow Banker's Withdraw, Overrides): click a line to flip it, right-click to let Flow decide again.

## 0.35.758

- **Holding Ctrl over a quest mob lists every mob that drops the item, with its levels and its chance**, the best chance first. The best chance and the lowest level are marked, with your own looting of each: "Scorpid Reaver (31-32): 12%, your 2 of 16 (lowest level)". So you can tell whether the higher-level mob is worth it.

## 0.35.757

- **Flow Look's key runs a macro, so it really targets.** The game refuses an add-on's own button every way of reaching a mob you haven't targeted: by name, by nameplate, and a spell cast at the nameplate (every press recorded, out of a fight: nothing happened, and the game said nothing). A macro of yours is run by the game itself, as yours on your bar is. So Flow keeps one, "Flow Look" (this character's), and your key runs it. While looking, it targets the name, and puts your old target back when there's none in reach. Once your target is it and nobody else's, the next press casts your ranged tag spell on it. Flow keeps the macro's lines up to date between fights; the diagnostics show them. A click on the button itself only checks; use its key.

## 0.35.756

- **`/flow speed`: how fast you kill each mob.** Every fight now keeps the mob's level, and Flow works out your time per kill for each mob near your level ("Sparkleshell Tortoise (30, -1): 14 s a kill, 6 fights") and by how many levels the mob was above you ("+2: 24 s"). Only one-mob fights you won count. Also in the diagnostics. This is the first step towards a route that sends you to the mobs you kill fastest: it only measures for now, and changes nothing.

## 0.35.755

- **Flow Look tags the mob in sight from its nameplate.** The game won't let an add-on's button target a mob, by name or by nameplate (31 presses with a Sparkleshell in sight: nothing happened, and the game said nothing). Now, with one in sight and you out of a fight, the press casts your ranged tag spell (Faerie Fire) straight on it, and the button says "Tagged Sparkleshell Tortoise: Faerie Fire".
- **Flow Look leaves someone else's mob alone**: one tagged by another player, or dead, is never tagged or pulled.
- **Flow Look's count starts again after 5 seconds without a press**, instead of counting up for ever.
- **Windows, in Flow's menus, lists Look**, and each entry says what it is when you point at it. "Profession plans" is now "Professions".
- Fixed the developer check for texture paths with a single backslash (`tools/check-paths.ps1`): its pattern never matched anything.

## 0.35.754

- **A mob's tooltip says what it drops for your quests, and how often.** Point at a Sparkleshell Snapper and it reads "Flow: Hardened Tortoise Shell (Hardened Shells, 0 -> 9): 18% from it", the quest data's chance for that very mob. Hold Ctrl for what your own looting has shown ("5 of them, none dropped it yet") and which other mobs drop it.

## 0.35.753

- **In a fight, buttons 3 and 4 hold your cures.** At the pull they were left out, and the presses held Teleport: Moonglade and Cultivation while you were poisoned. The spells that fill empty presses no longer include travel (teleports, portals), tracking, summoning, Cultivation (the Flow key offers it at a herb) or Feral Charge (Bear Form only).
- **Flow Look tags from range**: its second press casts the first ranged instant spell you can cast in the shape you're in (Faerie Fire (Feral) in a form, else Faerie Fire or Moonfire; other classes' alike), not Claw or Shred.
- **Flow Look sees what's already on screen** when you set a name (it only noticed nameplates that appeared afterwards), and says so when you target one yourself.
- **Flow Look's menu says "Change what to look for (now: Sparkle)..."** instead of "Look for: Sparkle...", which didn't read like something to click.

## 0.35.752

- **Flow never sends crafting materials to the vendor by itself.** With your bags nearly full, the Flow Seller instead offers "Also sell N crafting items to make room". Its tooltip lists each item with what a vendor pays, what the auction house paid when Flow last looked, and what you'd give up; nothing goes unless you click.
- **The Flow Seller's Sell and Buy back buttons keep their small text.** Pointing at one turned it into large yellow text that stayed; now it's small and white, small yellow while you point at it.

## 0.35.751

- **With bags nearly full, crafting materials go to the vendor much less.** A stack the auction house pays 25s or less for used to be vendored; two Kingsblood (about 2.29s each there, 30c at a vendor) went for 60c. Now only what the auction house barely pays more for after its cut, or a stack worth under 2s there, is vendored. The rest waits for the auction house.
- **Each item the vendor takes is in the log with why**, so a sale can be checked afterwards.
- **"Bags nearly full" says why each quest item can wait in the bank**: "Logging Rope, Warsong Oil (Warsong Supplies: its next step is across the sea)", "2 x Sapphire of Aku'Mai (no quest in your log uses it)". It said "nothing to do on this continent" for all of them, though Warsong Supplies is handed in in Ashenvale; what's left of it is in Stranglethorn.

## 0.35.750

- **Holding Shift, Alt or Ctrl + Shift shows every Flow button too**, as Ctrl did, each showing what that press casts, so you see the heal you're about to cast with Shift. Out of a fight, Flow can't show a hidden button during one; it stays up a moment after you let go. Not while you're typing in chat. Moving them stays Ctrl + drag.

## 0.35.749

- **Flow Look counts every press.** 0.35.748 counted only a key's down half, so with the game set to act when you let a key go, its presses went uncounted and unanswered.
- **Flow Look records what each press did.** For the last 8 presses, the diagnostics say what the button was set to (target a nameplate, target by name, cast your pull spell), whether you were in a fight, your target before and after, the cast the game sent, and any error it showed. An error while setting the button is kept too, instead of vanishing. This is to find out why a press "does nothing" from what the game says, not by guessing.

## 0.35.748

- **Click healing casts your best rank: `/flow clicks macros`.** The game's Click Bindings keep the rank they were given, and Flow can't read or change them (the game shows it only Target and Open menu). This makes a macro for each of your heals and cures ("F Healing Touch", "F Rejuvenation"...) that casts by name, so always your best rank, on whoever your mouse is over. Put them in Click Bindings in place of the spells once; they keep up as you learn new ranks.
- **Flow Look targets the mob by its nameplate when it's in sight.** Targeting by the typed name did nothing on Forever. Pressing tells you how it goes: the button says "Looking for Saltstone... (7)", and the middle of the screen says it the first time and every 10th, then "Saltstone Basilisk is your target" once.
- **Flow Look's window**: type the key ("F12") or press it in the key box (Backspace clears it). Up (or Alt + Up) in the name box brings back the names you looked for that hold what you've typed; Down goes the other way.

## 0.35.747

- **The Flow key offers Cultivation at a herb.** With a herb right in front of you, Cultivation ready (every 15 minutes) and you out of a fight, the key casts it: "Cultivation: copy this Briarthorn (then gather both)". The copy can be gathered without Herbalism skill, and the game allows one cultivation per herb, so Flow never offers it twice for the same herb. Like every Flow Action, it waits while your rotation has something to press.

## 0.35.746

- **`/flow look` opens Flow Look.** Right-click its button to type what to look for (a part of a name is enough, or tick "Exact name only"), set its key by pressing it, stop looking, or put it away. `/flow look off` puts it away too.
- **Ctrl + drag moves Flow Look's button**, and Ctrl + mouse wheel resizes it, as with Flow's other buttons. A right-click never targets.
- Spam it: it targets the name (nothing happens while it isn't there), and once it's your target, out of a fight, the next press casts your pull spell on it. The diagnostics now say how many presses came while the name was in view, to tell "the game won't target by name" from "it wasn't there".

## 0.35.745

- **How to ask for a feature or report a problem is now at the top of the README**: a GitHub issue (a short form for each), with `/flow report` in game to copy into it.

## 0.35.744

- **The Flow Router's Zones list shows each zone's own levels, as the map does** (Ashenvale 18-30, not 19-60), and its rows are shorter: "Thousand Needles 25-35: 12 steps, 13 to pick up · here - suggested". A zone on another continent says which at the end of its row.
- **"12 quests, not yet at your level" now reads "12 left, none at your level now".** Those are the quests you haven't done in the zone at any level (too low, too high, or waiting on another quest), not twelve above you; the row's tooltip says so.

## 0.35.743

- **Fixed: the arrow was blocked in fights since Flow Look** ("Flow has been blocked from an action only available to the Blizzard UI"). Flow Look's button was anchored to the arrow, which made the arrow protected too; it's placed under the arrow now, not tied to it.
- **Flow Look puts no skull on anything.** The game keeps raid marks to its own UI on Forever (your own /run macro was blocked the same way); `/tm 8` in a macro of yours marks your target.
- **Flow Look's button shows its key** beside it, as Flow's other buttons do, and its tooltip is short, with more while you hold Ctrl.
- **`/flow clicks` shows a spell's number when the game names no rank**, next to your best rank's, and flags a click binding that may hold a lower rank.

## 0.35.742

- **`/flow clicks` names the rank each click binding casts.** The game's Click Bindings keep a spell by its rank and don't show which. Now each line says it ("Ctrl + Left button: casts Healing Touch (Rank 2: you know Rank 5)"), a lower rank is flagged, and it says how to fix it: drag the top rank from your spellbook onto it, or bind a macro that casts the spell by name (a name always casts your best rank). A lower rank that wasn't a Flow press now says it was probably a click binding.

## 0.35.741

- **Flow Look: watch for a rare, a boss or a quest NPC by name.** Type `/flow look Name` (several names with commas; part of a name is enough). When its nameplate or the game's rare mark on your minimap shows, you hear a raid warning, get a line in chat, and the arrow points at it. A button under the arrow targets it; once it's your target, the same button casts your pull spell on it, and a skull goes on it. `/flow look key <KEY>` gives the button a key, and `/flow look off` stops. The diagnostics say whether the game let the button target by name and Flow set the skull, both still to be seen on Forever.

## 0.35.740

- **Your bags say what a kept thing is for, with a small mark.** Library books (Geomancy: The Stone-Cold Truth, Fury of the Land and the like) say who takes them: WoW: Forever's librarians (Horde: Owen Thadd, Undercity's Magic Quarter; Alliance: Garion Wendell, Stormwind's Wizard's Sanctum) give a reward for every 10, 20 and 25. Your class's reagents show the spell they're for (Maple Seed: Rebirth). Gear that raises a profession you have shows it (Apothecary Gloves: +2 Herbalism). Food, drink, bandages and potions each have a mark, and anything else you use says what it does (Clearcutter Key: melt it at a forge for 3 Bronze Bars).
- **Changing how many Flow buttons you have keeps each setup.** Going from 4 to 2 and back gives you your 4-button jobs and themes as you left them, and the 2-button setup is kept too. It used to move buttons 3 and 4's jobs onto button 1 and deal them out fresh on the way back.
- **Bash is off button 3.** It works only in Bear Form, and nothing takes you into a form, so pressing it as yourself said you were in the wrong form. In Bear Form it's on button 1's presses.

## 0.35.739

- **Flow learns what Cultivation does before it suggests it.** On WoW: Forever the tauren's Cultivation is a spell you cast (in classic it was a passive bonus to Herbalism). Flow now reads its words, cast time and cooldown from the game, and each time you cast it notes what was in front of you, the cooldown it then shows, and how many times you gathered in the minute after. `/flow cultivation` and the diagnostics show it. Once that's known, the Flow key can offer it at a herb when it's ready.

## 0.35.738

- **Holding Shift over buttons 3 and 4 no longer brings up the click-casting card.** The card is for party and player frames; Flow's buttons carry a unit for their heals, so it took them for one.
- **Buttons 3 and 4's filled presses only hold what works as yourself.** Bear Form's own abilities (Challenging Roar on F, Demoralizing Roar on Ctrl + F) did nothing out of Bear Form; button 1 has them, form by form.
- **The hearthstone is weighed against the real walk.** The arrow offers it when it saves 2 minutes, and it measured the walk in a straight line at a run: back to Freewind Post that came to about 1 min 20 s, though the way up winds round the mesa. Now it goes by the paths you've walked, when they join you to the step, and your own speed. The diagnostics say which walk it used.

## 0.35.737

- **Shift + F no longer turns you into a bear.** The spells that fill buttons 3 and 4's empty presses no longer include your forms. A form there changed your shape when you didn't mean to, and the forms moved from press to press as a cure came and went.
- **A cure shows once.** Flow picks one cure for each kind of thing (Abolish Poison for poison, Remove Curse for curses); the filling had added Cure Poison as well.
- **Poisoned or cursed after a fight, the button with the cure shows**, so you can press it. It went away with everything else. The diagnostics now say whether the game lets Flow see a poison or curse on you.

## 0.35.736

- **Holding Shift, Ctrl, Alt or Ctrl + Shift shows that press on every Flow button, and letting go shows the key again.** Button 1 now shows its held press even with nothing targeted (it showed its own spell instead). Button 4's "CTRL +" no longer flashes on a press with nothing on it. Button 2 goes straight back to its own spell when you let go (it could keep showing the press, Rejuvenation for Regrowth), and holding a modifier no longer lights it up or starts its sparks.
- **Every small icon has a tooltip.** Buttons 3 and 4's didn't. And a button's tooltip follows the key you hold: the held press's spell first, then "Let go:" and the key's own.
- **Buttons 3 and 4 fill every press with spells you can cast**, and stop changing with your target. Presses nothing else wants get your other spells (your class's buffs first, then the rest by name), so button 4 is no longer just Revive and Rebirth. Those presses never make a button show by themselves. Buttons 3 and 4 used to leave off buttons 1 and 2's spells only while those showed, so what they held changed as you targeted a friend, an enemy or nothing.

## 0.35.735

- **The red trail in and out of a step on the world map stays red.** It lit for a moment and then went out: half a second after you point at a step the map draws it again on top, and that copy forgot which step it was.
- **Shift-click a step on the world map to share it in chat**, as with the game's own map pin: the spot as a map pin link, with the step's words after it. A plain click still opens it, right-click still gives the menu.
- **Ctrl is Flow's one key for more.** Hold Ctrl over a step (on the map, in the Flow Router, on the tracker) for every mob and its drop rate where the list said "- and 4 more", and the quest's words in full; the tooltip says "Hold Ctrl for details" when there's more. The zone card's fish list on the continent map now opens with Ctrl too (it was Shift).

## 0.35.734

- **A quest that moves you as you take it now gets its step where it put you.** Test of Faith lifts you onto a mountain top in Thousand Needles to leap from the planks, and Flow had no place for the leap, so it sent you on to the next quest while you stood in the middle of this one. Now, when you take a quest and are somewhere else within seconds (not on a flight, not casting a hearthstone), that quest's steps Flow can't place go right where you landed, at the top of your route. And a step whose quest-log line is blank says "do what your quest log says" instead of nothing.

## 0.35.733

- **A step on the world map answers your mouse sooner.** Its point is drawn as small as before, but it turns red and shows its tooltip as soon as your mouse comes near it: from as far away as the game's own map pin answers, when one sits on the step, so you no longer get only the "Map Pin Sharing" tooltip until you're right on top of the dot. The diagnostics say how far it reaches and how big the game's pin is.

## 0.35.732

- **Flow Auctions' buttons name the item, in its colour, with the price in coins.** Post next reads "Post
  [Heavy Leather] x5  12s 50c", with the gold, silver and copper icons; Buy next and Buy for my route the
  same. Shift or Ctrl + click a button to put the item's link in chat; that click never posts or buys.
- The buttons are wider, so "Buy for my route (none)" no longer runs off its edge; long words are cut at
  the edge instead.
- The item lit up in your bags while you point at a button now has a plain yellow border instead of a
  pale glow.

## 0.35.731

- **The route stops swapping its first step as you walk past a flight master.** Optional steps such as
  "Learn the flight path" kept joining and leaving the route every few steps (their detour hovered around
  the limit), and the first step changed with them. Now one on your route keeps its place until it costs
  clearly more, and one off it comes back only when it costs clearly less.
- **The arrow switches between straight and your walked trails less.** Close to a step it goes
  straight under 80 yards and stays straight until 120. A trail you're following keeps a little leeway
  when it's planned again, and a trail turned down for leading off at a wide angle stays down for two
  minutes, not 15 seconds. The route record now says why each flip happened.
- When the route starts with another step than the one it was asked to, the route record now says where
  that step went.

## 0.35.730

- **Flow Auctions' buttons sit on the Summary's rows.** Post next is at the end of the "To sell" row, Buy
  next at the end of "To buy", and Buy for my route at the end of "For your route". On the Sell and Buy
  views, Post next and Buy next are at the right end of the bar. The Summary, Sell and Buy tabs are side
  by side again.
- **Pointing at a button names the next thing it does** ("Next: 5 x Medium Leather at 12s each") and
  lights that item up in your bags.

## 0.35.729

- **Button 2's heals stay put, and Healing Touch never drops off.** In a big pull Flow used to swap
  Rejuvenation onto button 2's key at the pull, and with that Healing Touch lost its press. The key no
  longer swaps, and every heal you know always has a press (a heal left over takes the next empty one).
  Each change of what button 2's presses cast is now in the log, with why.
- **A buff on a friendly player you target goes on them.** With a friendly player targeted (in your
  group or not, in a city too) who lacks one of your buffs, the button that shows your buffs casts it
  on them, not you. Once they have it, it's your own buff, or its refresh, again.
- **Buttons 2, 3 and 4 are in the press audit.** Every press records what its icon showed, what it was
  set to cast and on whom, and what the game cast. A press that showed one thing and cast another is
  kept (`/flow audit`) and noted in Flow's problems list.
- Drops are no longer drawn on the world map: they only steer the route.
- Threat badges no longer cause a blocked "arithmetic on a secret value" error every half second.

## 0.35.728

- **Drops: the arrow won't send you back up a cliff you fell off.** When you fall for a second or more
  (off a cliff or a ledge), Flow remembers it as a drop. The arrow's trail never leads back up it, and
  never down one long enough to hurt (a fall into water doesn't count as hurting). Going down a short
  drop is still allowed: it's often the quick way. With the walked paths shown, the world map marks each
  drop with an orange arrowhead pointing down it. Cliffs you fell off before this aren't known yet: each
  one is learned the next time you walk off it. `/flow drops` lists them.

## 0.35.727

- **Which rank of a spell your Flow buttons cast is now checked.** Flow's buttons and the icons beside
  your key cast spells by name, and the game picks the rank. Flow now notes when a lower rank than the
  best you know goes off (and whether it came from a Flow click), and when a spell's name stands for a
  lower rank than your best. `/flow ranks` shows it; the next diagnostics say which, so the fix can be
  the right one.

## 0.35.726

- **On a flight, the arrow is a flight icon.** While you're on a flight path the arrow's place shows a
  wind rider (a gryphon for the Alliance) and the arrow goes. Nothing offers your hearthstone or a
  teleport until you land: not the arrow, the Flow key, the Flow Tracker or the Flow menu. Landed, the
  arrow is back.
- A self-test of the button tooltips no longer fails when it runs as you log out or reload.

## 0.35.725

- **An experiment's items are held for the plan.** Once an item is in an experiment that's running,
  nothing sells it to a vendor or destroys it, and Flow Auctions doesn't post it at its own price. Give
  it the plan's price (`/flow exp add leatherball test <item> at 49.99s`, or later `/flow exp price
  leatherball 49.99s <item>`) and Post next lists it at exactly that; without one, the posting is yours.
  Ending the experiment lets it go back to the usual rules.

## 0.35.724

- **Flow Auctions keeps its buttons in every view.** Post next was only on the Summary, so on Sell or
  Buy the selling just stopped. Now the bar carries them whatever the view: Summary, Sell and **Post
  next** (with how many are left) on the left; Buy and **Buy next** on the right, a click a step (look
  up, buy, pay) for the best deal. At the bottom of the Summary, **Buy for my route** buys what a step
  of your route needs from the auction house, the same way.

## 0.35.723

- The route's change record (diagnostics) keeps each time the arrow's way flipped for a step, with the
  step and its two ways and how often, so a flip can be read back after the log has moved on.

## 0.35.722

- **The repeatable quest mark.** A repeatable quest's steps in the Flow Router and the Flow Tracker show
  the game's blue repeatable mark (the one with the circling arrows, where this client has it; else the
  quest mark in blue) instead of the yellow one.
- **On your bag items too:** a quest item only a repeatable hand-in still takes shows the blue mark; one a
  quest you have also wants shows the yellow and the blue together, so you know to keep it for the real
  quest; once that's done, only the blue stays. `/flow questicons` says which picture it uses.

## 0.35.721

- **No more swapping two pieces back and forth.** What Flow had you take off for an upgrade it suggested
  isn't suggested back for 10 minutes (the Flow key and Flow Improvements alike). Why the two vests
  kept trading places isn't known yet: when it happens, Flow now logs both items' scores for every role,
  your form and the role it judged by, and notes it in the problems list.
- **Point at a step on the map and its trail turns red**: the way in and the way out, like the step's
  own dot (dots and the clean trail's dashes alike). Pointing at a Flow Router row is as before.

## 0.35.720

- **Past your goal, the profession window says what more gives.** Once a crafting profession was right
  for your level the goal box disappeared, though more crafting isn't wasted: points made now aren't
  needed later. Now it stays: "Cooking 177: 2 ahead of your level (175). Your bags make 6 more
  Curiously Tasty Omelets: about 3 points (yellow)", with a Make button, up to your training cap, what
  the materials cost a point, and which step of your plan also wants them.
- **Pick what Flow aims for**, per profession (the Aim line in that box): keep pace with your level
  (stop at your level's skill, as before), use what you carry (the default: keep making from your bags
  while it gives points, never buying for it), or push to the cap (your training cap, with the route
  planning the materials).

## 0.35.719

- **No more random first steps.** When the step Flow keeps first (you'd arrived at it, a trip, full
  bags) still waited for another step on the route, the planner could find no step ready and took
  whichever was listed first. Now it plans as it would without the ask, and the route's record says
  it set the ask aside.
- **The mailbox's errors are only the mailbox's.** After the mail window shut without the game saying
  so, every error after it, the fights' "Not enough rage" and "Ability is not ready yet" included, was
  noted as the mailbox's (hundreds of times). Now only while its window is on screen, out of a fight.
- Two self-tests fixed: one held a flight from a flight master it had just forgotten (a held flight now
  needs its flight master), the other checked the Dungeons button's click only after the right-click.

## 0.35.718

- **A Dungeons button on the world map.** Flow Dungeon Map opened only with `/flow dungeonmap`. Now a
  round button in the map's top left corner, under Flow's other map buttons and made the same way,
  opens it: the dungeon you're in, or your next dungeon run, else the list. Right-click it for every
  dungeon.

## 0.35.717

- **Your threat on nameplates sits on a badge**, like the level number beside it, and the badge's
  colour is the warning (the number stays white). Tanking: plain while it's on you, orange when you're
  losing it, yellow when it's nearly yours, red when it's on someone else. Anyone else: yellow from
  50%, orange from 90% (you're about to pull it), red and flashing when it's on you. Flow copies the
  nameplate's own level picture when it finds one; `/flow threat` says which it used.

## 0.35.716

Fixes from the review of pull requests 42 to 47:

- **Edit mode remembers per character.** What it puts back after a logout in the middle was kept for
  the whole account, so logging into another character put the first one's settings back on it.
  Opening edit mode right after logging in no longer writes over a put-back still waiting.
- **Flow Edit Mode** has Flow's own title bar and colours, and the Flow Tracker's "Nearby herbs and
  ore above your top step" is no longer in it (turning it off moves that line, it doesn't hide it).
- **Dropping button 2 on button 1** no longer turns it off while you have buttons 3 and 4: that took
  them away too. A fight starting in the middle of a drag no longer counts as a drop, and a Ctrl +
  right-click on the self button leaves the game no copy of its place (which then overruled Flow's).
- A test of the world map's clean-trail tick stood in for the map frame's own function, which can
  taint the map for the session; it stands in for Flow's own now, and lint refuses the other kind.

## 0.35.715

- **One way to move things: Ctrl + drag moves the whole group.** Docked, the small profession arrow
  and the main arrow move as one, whichever you take hold of; the self button and the Flow button
  already did. **Ctrl + right-drag pulls the second piece away** on its own (the small arrow, or the
  self button), and **Ctrl + right-click docks it back**. Once apart, Ctrl + drag moves it by itself.
  Their tooltips say so.
- **The self button comes out of the Flow button and goes back into it.** With the self button off,
  Ctrl + right-drag on the Flow button turns it on and pulls it out under the mouse: your buffs (and,
  with a key of its own, your heals and cures out of a fight) move onto it. Drop it back on the Flow button and it's off
  again: all of that goes back to the Flow button. The switch in the settings still works the same.
  (Thanks, BIMpossible: pull request 47.)

## 0.35.714

- **Edit mode: everything Flow can show, on at once, and you pick what stays.** `/flow edit`, or the
  arrow's right-click menu, What Flow shows, Edit mode. Out of a fight, every Flow window and on-screen
  feature turns on, with a box over each one on screen (blue: it stays, grey: it goes) and a Show / Hide
  button on it; a panel lists them all, the ones not on screen right now too, marked "(was off)" where
  they were. Done keeps what you picked; Put back returns everything to how it was. A fight starting, a
  /reload or a logout before Done also puts things back (after the fight: Flow's buttons can't change in
  one). The same features are ticks under What Flow shows in the arrow's menu. Nothing new is saved per
  feature: they are the ticks Flow Settings already has.
  (Thanks, BIMpossible: pull request 46.)

## 0.35.713

- **An item goal keeps its items when Flow can't count your bags.** Before, a stack in your bags
  that a goal wanted could be offered for sale if Flow couldn't read your bags at that moment. It's
  now kept, the same as a goal's copies in the bank already were.
  (Thanks, BIMpossible: pull request 45.)

## 0.35.712

- **`/flow help` lists Cooldowns in a row.** It names `/flow cooldowns` and where the tick is: Flow
  Settings (Easy keys), or a Flow button's right-click menu.
  (Thanks, BIMpossible: pull request 44.)

## 0.35.711

- **The Clean trail tick switches the whole map look.** Turning "Clean trail on the world map" on
  with the map open now removes the drifting dots; before, they stayed up, frozen, beside the dashes.
  Turning it off removes the dashes and discs. Before, they stayed until the map was closed.
  The tick showed twice in Flow Settings; it now shows once.
  (Thanks, BIMpossible: pull request 43.)

## 0.35.710

- **The profession arrow ticks in Flow Settings work.** `Faint profession arrow` and `Profession arrow
  beside the main one` (Finding your way) drew nothing for anyone on the default way ("On the minimap
  only"), and the first showed as ticked anyway. They now make the same choice as the Flow menu's
  Route includes > Professions rows: ticking one puts Professions on the route and draws the arrow,
  unticking goes back to the minimap only. `/flow nav profarrow on|off` does the same.
  (Thanks, BIMpossible: pull request 42.)

## 0.35.709

- **The arrow says where to fly.** Standing at a flight master, a step quicker by air read only
  "2188 yd ~3m 29s by air". Now it says "by air: talk to the flight master, fly to Crossroads, The
  Barrens", and elsewhere "(fly Thunder Bluff to Crossroads)". (The flight map still rings the flight
  master to pick.)
- The arrows at the minimap's edge smaller again: your next step's 30 across, the profession arrow 20.

## 0.35.708

- **Held steps fold away in the Flow Router.** The grey steps at the bottom fold into one line per kind:
  "8 steps in 7 dungeons" (Flow menu, Dungeons), "5 steps until you level or group" (with the level
  they come back at) and "4 turn-ins waiting for their quest". Click a line to list its steps; hover
  it for them all. A step you can do something about now (an item to get) keeps its own row, first.
- **The arrow's second line no longer flips.** It went "(it's inside: entrance first)", "(to the
  flight master: fly ...)", back and forth, for the same step: whether the flight saved enough was
  weighed with your last speed, which changes as you step about. A flight it chose is now kept for
  10 seconds before it's weighed again, and a way that still flips is noted in the diagnostics.

## 0.35.707

- **What the route has you take out of the bank stays out.** Flow told you to take the Logging Rope
  and Warsong Oil out for Warsong Supplies, then the Flow Banker said to put them back: once they were
  in your bags the "take them out" step was gone, and as trade goods they counted as kept for later.
  Now Flow remembers what a quest's step had you take out, and the Banker leaves it with you until
  that quest is handed in or dropped.

## 0.35.706

- **The route's change record says more.** Each change of first step now also says which steps came
  in or went out since the plan before, and which step Flow asked to put first and why (you picked it,
  a trip, full bags, arrived, settling). A plan that didn't start with the step asked for is noted as
  a problem by itself. (In Thunder Bluff the route went 18 steps, 17, 18, 17 every 30 seconds, with
  the first step flipping each time; the next record names the step that came and went.)
- The route check (`tools\route-check.ps1`) counts elites, quests above your level and their
  turn-ins as held back on purpose, instead of asking for them to be checked.

## 0.35.705

- **The arrow stops flipping between two steps.** When two next steps cost about the same, the route
  swapped them at each replan and the arrow's words went short, long, short, long. A step that's just
  become first now stays first for a minute, unless it's done (a step you pick still wins at once).
- Three self-tests read your own Custom route's ticks and failed while you had one on; they read the
  usual ticks now. The route check (`tools\route-check.ps1`) says when the export was taken on a
  Custom route, instead of listing every quest as having no step.

## 0.35.704

- **Arrived means staying put.** Once you're within 450 yards of the step the route sent you to, it
  stays your first step until it's done, as long as you stay within 900 yards. Dinging (and the new
  quests that come with it) no longer sends you off mid-errand, such as from Thunder Bluff's trainer
  to Desolace and back. A step you pick yourself, a hearthstone or flight trip, and full bags still
  come first.
- **Every change of the route's first step is kept** for the diagnostics, with the time, your level,
  the route's length and what held it, and going back and forth between two steps is noted by itself.
- **The herb and ore rings on the minimap keep up with you.** They're moved every frame now, as the
  game's yellow dots are (they were moved five times a second), and they're hidden on a flight path.

## 0.35.703

- **The zone card off the map too.** The card with the zone's name, level range and fishing skill sat
  in the world map's top left corner, over the map. With the map a window it now sits just under it
  (or over it, where there's more room), like Flow's tooltips since 0.35.696. On a full-screen map it
  keeps the corner.

## 0.35.702

- The arrows at the minimap's edge a little smaller than in 0.35.701: your next step's 48 across, the
  violet profession arrow 36.

## 0.35.701

- **Bigger arrows at the minimap's edge.** The arrow for your next step is three times its old size
  and the violet profession arrow twice, nearer the size of the game's own. Each sits a little further
  in from the rim so its tip stays inside.

## 0.35.700

- **At the minimap's edge, always an arrow.** Flow drew its ring of dots at the rim where the game's
  own waypoint arrow should be, because the game said its pin was set and tracked. Sometimes the game
  draws no arrow there anyway, and an add-on can't see whether it did, so the dots stood round
  nothing. At the rim it's now always Flow's own arrow, in the same spot (over the game's when that
  shows too). With the step in view, the dots still ring the game's marker.

## 0.35.699

- **Buttons 3 and 4 get the glint round their edge**, as buttons 1 and 2 have it, each at its own
  pace so no two run in step. (It's only for looks, and Flow Settings, On your screen turns it off
  for all four.)
- **"SHIFT +" over buttons 3 and 4 lines up with the key.** On the right of the screen it ran from
  the key's left edge over the button; it now ends where the key ends, next to the button.

## 0.35.698

- **No violet dots without a profession arrow.** With professions "On the minimap only" (no arrow of
  their own), the nearest herb or vein no longer gets the violet ring of dots: nothing pointed at it,
  and every spot near you already has its own thin ring. A profession step past the minimap's edge
  still gets the violet arrow on the rim. With a profession arrow on, the spot it points at is ringed
  as before.
- **The grey "too far to tell" circle is see-through.** The game draws its yellow herb and ore dots
  under every add-on's marks, so Flow can't lift them on top; the grey middle is now faint enough
  that a yellow dot shows through it, even where Flow guessed you were too far to tell.

## 0.35.697

- **The world map turning by itself, noted.** It opens on your own zone (both times you tried), but
  was found on Mulgore a few seconds later. Each time the map changes while it's open, Flow now
  notes from which map to which and what your mouse was over at that moment, so the next time
  says whether it was a click on the map, another add-on or the game.

## 0.35.696

- **Tooltips no longer cover the world map.** When the map is a window, Flow's tooltips for things
  on it (its step pins, the Flow Router's rows) and the step card you open from them sit just under
  the map, or just over it when there's more room above. On a full-screen map they open where they
  did. A step card you dragged somewhere stays there.

## 0.35.695

- **Why the map opens on the continent, noted.** Flow never picks which map the world map shows (the
  game does: the map you're on, or the continent when it doesn't know). Each time you open it, Flow
  now notes which map it opened on, the one the game says you're on, and where its pin is, so the
  next "it opened the continent again" says why.
- A self-test hovered buttons 3 and 4 even while they were hidden (nothing due), where no tooltip
  shows; it now hovers only the buttons that are up.

## 0.35.694

- **The button with your buffs buffs your group too.** Its key and presses take your own buffs and
  your party's (Mark of the Wild, Thorns on whoever lacks them), one button for all of it. Flow had
  been holding your group's buffs whenever an enemy was targeted, which in a dungeon is always (the
  next pull); that hold is for Flow's own key, which keeps itself for the fight. A buff button casts
  on the person whatever you target.
- **Its tooltip says who has what** (hold Ctrl): "Kenpapi: Mark of the Wild missing, Thorns missing",
  "Kra: Mark of the Wild has a stronger one" (the game refused yours: a more powerful one is on them),
  "out of reach" for someone too far or out of sight.

## 0.35.693

- **The dungeon guide says what each boss does, in the game's words.** Under the bosses in Flow Dungeon
  Map's plan, each boss the game's own Dungeon Journal describes gets its first sentence. Whether WoW:
  Forever fills the journal for these dungeons isn't known yet: the diagnostics now say how many
  bosses it gave and how many with words. Flow writes no fight tips from memory.

## 0.35.692

- **Flow Dungeon Map draws a plan of the dungeon** where the game has none (WoW: Forever gives add-ons
  no dungeon maps, and doesn't say where you are inside). From where things stand inside (Questie's
  data, read in the game): the bosses as numbered skulls in the order you meet them, gold marks for
  what your quests need in there (Blackfathom's sapphires, the Fathom Core...), and ! for who gives a
  quest inside. Under it, the guide: the bosses in order, and your quests here with what each needs.
  Point at any mark for what it is. `/flow dungeonmap` (inside a dungeon: that one). Tips for each
  fight come next, starting with Blackfathom Deeps.

## 0.35.691

- **Why Flow isn't buffing your group, in its log.** Your buffs for others (Mark of the Wild on each
  party member missing it) are on Flow's key, out of a fight, when nothing else is to press; in a
  city or inn, or in a form that can't cast them, Flow holds them. It said nothing when it did; now
  each reason is noted once ("group buffs held: you're in a form that can't cast them") so a report
  like "it's not showing me the team's buffs" can be answered from the diagnostics.

## 0.35.690

- **What your clicks cast, by the cursor.** Holding Shift, Ctrl or Alt over a party, player or target
  frame, a small card beside the cursor says what each mouse button casts with those keys, from the
  game's Click Bindings: "LMB Regrowth", "RMB Rejuvenation". It goes when you let go or move off the
  frame. Flow Settings, In a group, turns it off.

## 0.35.689

- **A dungeon step says which dungeon, and whether you have its quests.** Click (or point at) any step
  marked (D) and its card names the dungeon ("Dungeon: Blackfathom Deeps"), then its quests: in your
  log, not picked up yet, lead-ins to do first, given inside, for a later level, done. When nothing's
  missing it says "You have every quest for it you can take now", so you can go in.

## 0.35.688

- **Buttons 3 and 4 look and answer like button 2.** After a cast, the game's cooldown sweep runs round
  them (the bright edge that travels the border), in a fight too; and holding Shift, Ctrl, Alt or
  Ctrl + Shift puts "SHIFT +" (and so on) above their key while their picture shows what that press
  casts.

## 0.35.687

- The walk-or-fly note in Flow's log said "on foot ; no other way known" when walking was simply
  quickest; it now says how long the walk is, and it's noted once a place instead of every few
  seconds while a step's nearest spot shifts.

## 0.35.686

- **Button 2's key works while the button is hidden.** With nothing due and no enemy targeted (your
  target just died), the button went away and so did what its key cast: pressing it did nothing. Now
  only the picture goes away; the key still casts your heal.

## 0.35.685

- **Walk or fly is judged by how your walks really go.** From Sun Rock Retreat to Troll Charm in
  Ashenvale, Flow priced the walk as the straight line over the mountains (about 5 min) against
  flying to Zoram'gar and walking on (about 5 min), so flying didn't save enough to be offered. The
  arrow's choice now uses what your own trips between those places took, as the route's order
  already did, and each choice is noted ("walk or fly: on foot ...; quickest other way: fly Sun Rock
  Retreat to Zoram'gar Outpost ... (93% of the walk; Flow takes it under 80%)") so a wrong one can be
  found.
- **A flight time that isn't a flight is ignored.** Ratchet to the Crossroads had been kept as 52
  minutes (a logout on the way, or a landing missed), which made any way through it look hopeless.
  Flow no longer keeps such a time, and passes over one it kept before.
- **Flow reads the routes on the flight map again.** Every flight map read so far "didn't add up":
  the game numbers its places in another order than Flow assumed. Flow now tries each numbering the
  game offers and keeps the one under which the routes add up, so it learns which flights stop on
  the way. Open a flight master's map once to teach it.

## 0.35.684

- **"On the minimap only" means the minimap only.** With profession steps set that way, the world map
  still drew their dotted path and a mark on the next one. Now it shows nothing of them: they're on
  your minimap and named in the Flow Tracker. (A small arrow of their own, or the faint needle, still
  draws their path on the world map.)

## 0.35.683

- **"Walk to this step (no teleport or hearthstone)" is a tick.** In the Flow menu's Arrow section and in
  Flow Settings it was a button whose words ran off its edge, and in Flow Settings it didn't flip
  back after a click. Now it's a tick with the same short words either way: ticked, the arrow points
  the way on foot for that step; untick it for the teleport or hearthstone again. Its tooltip says
  which one ("Use your hearthstone (Sun Rock Retreat)").
- A self-test of the mailbox's wait was off by a rounding hair; fixed.

## 0.35.682

- **Clean map** (Flow Setup, and Flow Settings, Finding your way): Questie's townsfolk icons (trainers,
  bankers, flight masters, your professions' trainers...) go off, and Flow shows the kind your next
  step needs on the minimap, as it already does. Flow keeps a copy of your Questie choices first:
  turn Clean map off and they come back exactly as they were. Questie's quest marks aren't touched,
  and a kind you tick in Questie's menu afterwards stays on. `/flow cleanmap defaults` gives you
  Questie's icons as Questie ships them.

## 0.35.681

- **Flow's arrow on the minimap's rim when the game draws none.** With your step outside the zone
  you're in, the game puts no blue arrow on the minimap for it, and Flow's ring of dots stood round
  nothing at the rim. Flow now draws its own arrow there, in the arrow's colour, as the profession
  arrow does. The ring still goes round the game's arrow when it's there (a step in your zone).
  If you ever see two arrows at the rim, say so: the game drew one after all.

## 0.35.680

- **Flow reads your mailbox less while you empty it.** It read every letter again each time you took
  something out; now it reads when the mailbox opens and once more when you've stopped taking things.
  A "mail database error" turned up while emptying the mailbox; whether Flow had a part in it isn't
  known yet, so any error the game shows at the mailbox is now noted with what Flow did just before.
- Two self-tests that came with the merged branches expected the wrong thing (the clean trail's
  waypoint colour, and the modern skin's texture, which the game names by number); they check the
  right thing now.

## 0.35.679

- **The clean trail keeps up without slowing the map.** While you walk with the world map open, it
  is drawn again at most once a second instead of at every step. Its X takes Flow's accent colour
  from the theme.

## 0.35.678

- **A cleaner route on the world map**, if you want it (Flow Settings, Finding your way, "Clean trail on
  the world map"): still dashes for the path instead of drifting dots, each step a numbered disc, and an
  X on the step you're heading to. Point at a disc for everything its label said. The route itself is
  the same.
  (Thanks, YourBIMpossible: branch muse-pr-map-trail.)

## 0.35.677

Fixes from the review of YourBIMpossible's six branches (0.35.671 to 0.35.676):
- **A quest item you chose to sell is sold.** The goals branch stopped every sell choice on a quest
  item, which would have kept leftover writs in your bags for good.
- **A goal keeps only its own count, and in the bank first**, as every kept amount in Flow does.
  Copies over a goal follow your choice and Flow's rules, and Flow Banker takes out only those. A
  goal also holds a quest's leftovers, and a profession's amount is kept on top of a goal, not out of it.
- **Flow's minimap frame is off until you turn it on** (Flow Settings, Finding your way). It no
  longer hides the frame that holds the minimap's buttons, and its compass letters move only
  when you turn, not on every frame.
- **Cooldowns in a row:** a spell with no cooldown of its own (Holy Light, a seal) no longer leaves
  a blank face after you cast it in a fight. The row doesn't read your spellbook during fights or
  while it's off, and it goes back in place when the screen or UI scale changes.
- **Modern skin:** switching back to the classic look no longer leaves panels a little see-through.

## 0.35.676

- **Flow knows what each dungeon and raid boss can drop** (item numbers for 32 instances, made from
  AllTheThings' MIT-licensed lists; the notice is in THIRD_PARTY.md). Nothing shows it yet: it's the
  ground for dungeon loot help to come.
  (Thanks, YourBIMpossible: branch muse-pr-bosslootdata.)

## 0.35.675

- **Keep a number of something for later:** `/flow goal add <item> <count>`. Flow holds that many
  back from selling and from Flow Banker's sell rows, from your bags first and then the bank; the
  rest is judged as usual. `/flow goal list` shows them, `/flow goal remove <item>` stops one.
  Each character has its own list.
  (Thanks, YourBIMpossible: branch muse-pr-sell-ticks.)

## 0.35.674

- **Flow's own minimap frame:** a two-grey ring with a gold pinstripe and the compass letters, in
  place of the game's gold border (Flow Settings, Finding your way, "Minimap frame"). The letters
  turn with a rotating minimap. Off brings the game's frame back exactly as it was.
  (Thanks, YourBIMpossible: branch muse-pr-minimap-frame.)

## 0.35.673

- **A modern look for Flow's panels**, if you want it: dark charcoal with lighter grey cards and a
  gold title line. Turn it on in Flow Setup ("Modern panel skin"). Off, Flow looks as it always has.
  (Thanks, YourBIMpossible: branch muse-pr-modern-skin.)

## 0.35.672

- **Cooldowns in a row** (off until you turn it on: Flow Settings, Your easy key). A small face for
  each of your spells on a long cooldown (Lay on Hands, your bubble, your interrupt), soonest ready
  first, with the seconds left in the middle. Flow finds them from the spells you know; nothing to
  set up. They stay up in a fight, counted down by the game. Hold Ctrl and drag the row to move it.
  (Thanks, YourBIMpossible: branch muse-pr-cooldowns.)

## 0.35.671

- **The profession arrow is pointing the right way the moment it shows.** While it was hidden (at
  its own step, or under the main arrow) it kept its old heading, so it showed up pointing
  somewhere stale for a moment. It now follows its own step all the time.
  (Thanks, YourBIMpossible: branch muse-pr-prof-arrow-rule.)

## 0.35.670

- **A quest you can't finish yet doesn't send you shopping for its other parts.** Craftsman's Writ:
  Tranquil Mechanical Yeti wants a Yeti (about 29.5g, at the auction house) and the writ in your bags.
  While the Yeti waited for gold, Flow still had you take a writ out of the bank and buy one back for
  1c after you'd sold them. A quest whose only way to finish waits for money now holds all its steps,
  and each says why.
- **Your walked paths are drawn under the world map's icons.** They were over everything: town icons,
  Questie's marks, flight masters. Flow's route still draws on top.

## 0.35.669

- **Your trades of an item count the fees.** Under Ctrl and at the bottom of Flow Prices:
  - the deposits lost on auctions that came back unsold, and the house's cut on what sold;
  - "All in": what you bought it for plus the deposits lost, against what the sales brought,
    and how far ahead or behind that leaves you.
  - Something you didn't buy at the auction house (looted, made, from a crate) says so, with
    what it has brought after fees. There's no purchase to show for it.
- **A step that takes 1 out of the bank takes 1.** A quest's "take 1 Craftsman's Writ out of your
  bank" brought out all five: Flow Banker dropped the step's count. Now it takes what the step
  says.

## 0.35.668

- **The posting fee is in the Post buttons' tooltips.** Point at Post or Post 1 in Flow Auctions' Sell
  list: "Fee (deposit): 12c for 48 h. You get it back if it sells; it's lost if it comes back unsold."
- A self-test of the arrow's text failed when there was no room above the arrow, where Flow puts the
  step's name nearest on purpose. The test now expects that.

## 0.35.667

- **How many are listed, in Flow Prices and under Ctrl.** Each whole read of the auction house now
  notes how many of each item were listed and in how many auctions, with the read before
  ("41 listed in 12 auctions, 5 min ago; 35 at the read before"). It's the first step to telling
  what actually sells.

## 0.35.666

- **The price-reading bar is in Flow's style and fades away.** It has the dark bar with the orange edge
  on the left, like Flow's title bars. When the whole auction house is read it says so, then fades out.
- **"+23s vs vendor sale".** Three words in Flow Auctions' Sell list, so the line fits. The note above
  the list says what it means.
- **Your own trades of an item, under Ctrl and in Flow Prices.** What you bought (how many, each), what
  sold (how many, each after the cut), how often you posted it and at what, what came back unsold, and
  how far ahead or behind you are on what you bought. Flow Prices has them in a section at the bottom.
- **Your marks on the Flow Prices chart are on top.** The bought, posted and sold marks are round and
  drawn over the price dots. They were squares, and a price dot could hide one.
- **What's waiting in your mailbox.** Each time you open a mailbox Flow notes every letter's things (what,
  how many, from whom, days left). It only reads them and never takes anything. `/flow mail` lists
  them, and the diagnostics have them.

## 0.35.665

- **The vendor-price cap is only for plain vendor armour and weapons.** 0.35.663 held every vendor
  good to half again its vendor price. Thunder Bluff's vendors against 13 days of auction prices
  say otherwise: recipes, patterns and limited stock go for 2 to 5 times their vendor price (a
  Strong Fishing Pole, 9s at the fishing supplier, about 44s at auction). Only white and grey
  armour and weapons, which a buyer walks to any vendor for, are still capped, in Flow Auctions and
  Flow Trader. Fishing poles aren't.

## 0.35.664

- The red X on what's marked to destroy sits out over the item's corner, like the coin and the
  auctioneer marks, instead of inside the picture.

## 0.35.663

- **Marked to destroy shows at once:** a small red X in the corner, whatever room you have. The yellow
  and red borders still come as your bags fill. Clicking one of your own marks in Flow Banker now
  takes it off (it said "keep").
- **The price-reading bar is only for the whole auction house.** After that, Flow looks up the things
  in your bags for a few seconds, and the bar said "your bags' items 0 of 14". It now goes away when
  the whole house has been read, and chat says when the lookups are done.
- **Whispers go back into chat once.** After a reload or a login, Flow puts back only the whispers it
  hasn't put back before, so the same ones don't come back at every login. `/flow whispers` still
  has all of them.
- **What a vendor sells it for, under Ctrl.** An item's tooltip says "To buy from a vendor: 44c each"
  when Flow has seen the price at a vendor (noted at every vendor you open). It says the price isn't
  known yet when a vendor sells it but you haven't opened that vendor.
- **Vendor goods aren't priced or bought far over a vendor's price.**
  - Flow Auctions asks no more than half again what a vendor sells a thing for. Rusted Chain Boots at
    25s never sold.
  - Flow Trader no longer buys to resell anything a vendor sells for much less, nor a vendor's thing
    whose price it hasn't seen. Those listings walking down from 94s to 7s were a trap.
- **"Over a vendor" now says what it means:** "+23s more than selling to a vendor".

## 0.35.662

- **The route takes you to learn a recipe your plan needs.** "Make 26 x Silk Bandage: learn Silk
  Bandage first", and the step to learn it was among the profession steps, which are off the route
  unless you tick Professions. Learning a recipe at a trainer now goes with the other trainers
  (class, weapon skills, riding: on by default). The tick is now named "Trainers: class, weapon
  skills, riding, recipes".
- **Marked to destroy: a flag, never an action.** Flow marks a leftover quest item nothing uses and
  no vendor buys, and you can mark anything with Shift-click in Flow Banker's Withdraw list.
  - A marked thing stays in your bags, never banked, with its usual border while you have room.
  - With 4 free slots or fewer its border turns **yellow**; with none, **red**: that's what to let go.
  - Flow Banker lists what's marked. Click one to keep it after all, or to take your own mark off.
  - Flow never destroys anything itself.

## 0.35.661

- **The plan's materials wait in the bank until you can craft with them.** Flow Banker took out 26
  Silk Cloth for Silk Bandages you hadn't learned. Now only what a craft you can make now takes comes
  out. Materials for a blocked craft (a recipe still to learn, no known forge) stay in the bank, and
  Move items puts them back if they're already in your bags.
- **Leftover quest items come out of the bank.** Quest items stayed in the bank whatever Flow thought
  of them, so a Nugget Slug Flow said to destroy, or a leftover a vendor buys, sat there. Now Flow
  Banker takes out a leftover from a quest you've done ("to destroy", or to sell), and doesn't put
  it back. Quest items a quest still uses stay in the bank as before.

## 0.35.660

- **Flow Banker takes out what your profession plan needs.** Flow Professions said "Get from your
  bank: 26 Silk Cloth", but Flow Banker took out only what a step on your route asked for, and the
  plan's step isn't there with Professions unticked under Route. Now the plan's needs show in Flow
  Banker's Withdraw list ("26 x Silk Cloth: your professions, for your First Aid plan"). They come
  out first with Move items (or your Flow key, when selling with it is on), as many as the plan says,
  and aren't put back.

## 0.35.659

- **"Sell with my Flow key" now takes the key.** Your Flow key showed a selling step only when your
  rotation had nothing to suggest, so at the auction house it kept to a buff or a form and nothing
  seemed to happen. With the switch on, at the bank or the auction house, the key moves items or posts
  the next thing first. On arrival Flow says in chat which key to press and how many presses are
  waiting.
- The selling step is worked out once a second rather than ten times, so standing at the auction
  house no longer costs frames.

## 0.35.658

- **The price-reading bar no longer covers the auction house's corners.** It starts past the
  portrait, is only as wide as its words, and wraps onto two lines rather than run over the Flow
  Auctions tab.
- **Both auction switches are ticks in Flow Auctions.** The Summary view now has "Sell with my Flow
  key (experimental)" (`/flow money`) and "Find deals to buy" (`/flow trader`), each with a tooltip
  saying what it does. Selling and buying are separate switches, and neither one buys anything for
  you.

## 0.35.657

- **Make money at the auction house (experimental, off until you turn it on).** One switch, under
  Loot and selling in Flow Settings or `/flow money on`. With it on, your Flow key does the
  selling errands:
  - at the bank it takes out what's for the auction house (and puts away what's kept);
  - at the auction house it posts the next thing at the price Flow would ask, one press an auction.

  The game takes a posting only from a press of yours, so each press is one auction. Off, Flow
  Banker and Flow Auctions wait for your clicks as before.

## 0.35.656

- **The trade ledger counts what you really bought.** Flow Trader wrote down six Craftsman's Writs
  as 209, so `/flow trades` said 200 were still to sell. Flow now counts a purchase by the "you
  won" letters that add up to what it cost. The six writs show as bought and sold. Flow Trader also
  no longer takes one listing for more than the item stacks to.
- **Cloth and herbs are kept only for recipes that use them.** Spider's Silk and Bolts of Linen sat
  in the bank "for First Aid: cloth", though no bandage takes them. A profession Flow has a
  levelling guide for (First Aid, Cooking, Alchemy, Tailoring...) now keeps only what its recipes
  take. Keeping by kind of material is left for professions without a guide.
- **An amount, not "keep all", for a recipe that still levels you.** 127 Peacebloom were kept whole
  for a yellow Cooking recipe. Flow now keeps about as many crafts as the recipe's colour has left
  (orange 20, yellow 15, green 8), and the rest is spare. The game shows the colour, not where the
  recipe goes grey, so this is an estimate.
- **Something bought to resell comes out of the bank.** An Eggscilloscope Prototype stayed there
  because quest items do. Flow Banker now offers to take it out to sell.

## 0.35.655

- **Dear things go up a few at a time.** Flow Auctions posts things worth 5 silver or more each
  5 at a time, and the rest as those sell. A pile of 200 writs into a market of about 17 sales a
  day only showed everyone your floor. Something that sold within minutes goes up 10 at a time.
  Cheap cloth, leather and herbs still go up all at once, and the count box still wins.
- **A Flow Trader buy that came back unsold goes at today's price.** Flow kept asking the price
  the deal counted on, so two Eggscilloscope Prototypes came back unsold five times while their
  price fell from about 11g to 2g. After one comes back unsold, Flow asks just under the
  cheapest, as for anything else, but never less than what it cost you after the house's cut.
- **No more leather kept for a Camp Chair.** You level Skinning and Herbalism by gathering, so
  Flow no longer keeps materials for their extras (Camp Chair, Field Guide, Trapper's Workbench,
  Incense Candle). They go to the auction house like any spare. To keep them, tick "Keep
  materials for Skinning and Herbalism extras" under Loot and selling in Flow Settings.

## 0.35.654

- **A profession you haven't learned no longer hoards your herbs.** With Alchemy ticked "Keep
  for" in Flow Professions, Flow kept every herb its whole levelling would take, skill 1 to the
  top and a quarter over, so 127 Peacebloom and 50 Briarthorn stayed "needed". Now a profession
  you only keep materials for keeps enough to reach skill 75. The rest is spare, for the auction
  house or a vendor, and Flow Banker takes spare out of a full bank to sell.
- **Your materials in one plan: `/flow materials`.** Every material in your bags and bank: how
  many you have, how many Flow keeps and for what, and the spare with where it goes and what it
  fetches. Flow Improvements points to it when 40 or more are spare.
- **Waylaid Crates turn spare materials into Merchant's Favor.** Read a crate's label and it
  says what fills it ("20 Peacebloom, 20 Silverleaf, 10 Briarthorn..."). Fill it and it
  becomes a sealed crate with a Shipping Label, whose quest hands it in. Your Flow key now reads
  the label, fills the crate with a bundle you have spare (more than your professions keep),
  and reads the Shipping Label. Flow Improvements says what each crate takes.

## 0.35.653

- **Flow Auctions stops underpricing.** It asked a silver under the cheapest listing and then
  rounded down to whole silver, so Wool Cloth seen at 1s 99c went up at 1s and sold the minute
  it was posted, to someone reselling it. This auction house takes copper prices, so Flow now
  asks 1% under the cheapest (at least 1c), in copper.
- **What sells at once is asked more next time.** Flow notes when each thing was posted and
  when it sold. Sold within 15 minutes means it was too cheap: Flow says so in chat and asks
  5% more for it next time, up to 25%. A slow sale brings it back down. The log has how many
  minutes each sale took.
- **A bar above the auction house shows how far Flow's price reading is**: every listing, then
  your bags' items. It says it's safe to walk away. If you leave in the middle, the prices read
  so far are kept and the rest are read next time.

## 0.35.652

- **Leftover quest items the auction house pays well for go there, not to a vendor.** When you
  handed in The Lost Pages, the spare pages became leftovers and Flow sold them to the vendor
  at 62c each, though Page 3 had been seen at about 1g at the auction house. A leftover now goes
  to the auction house when it pays at least twice what a vendor does.
- **What you typed in chat is kept over a reload.** Alt + Up in a chat box brings back your last
  lines even after a `/reload` or a new login: the last 60, for this character. Flow Settings,
  On your screen: "Keep what you typed in chat over a reload".
- **The auction line reads "Auction:", with bigger coins.** It shows the stack and each one's
  price. What all you have fetches (in your bags, in your bank, together) is under Ctrl, on a
  line of its own.

## 0.35.651

- **Full bags no longer send you across the map (and to your hearthstone) to free one slot.**
  With your bags nearly full, a hand-in that frees bag slots was pulled forward wherever it
  was. So "Turn in: The Sacred Flame (frees 1 bag slot)" in Thunder Bluff, 4,700 yards away,
  came first, with the Thunder Bluff bank and auction house after it and the hearthstone to
  get there. Now that pull only works within 800 yards. The auction house trip of full bags
  works the same way, within 1,600 yards; the vendor near you takes the cheap things now
  (0.35.650). Further off, they're planned where they fit.

## 0.35.650

- **With nearly full bags, Flow Seller sells the cheap auction house things too.** It only
  offered what Flow meant for a vendor, so with your bags full of things meant for the auction
  house, it could sell one item. Now, with 4 slots free or fewer, anything a vendor buys that
  fetches under 25 silver a stack at the auction house (or less than twice what the vendor
  pays) goes on the sell list too: leather, herbs, pearls, clam meat. Each row says why, with
  both prices. Things worth more at the auction house (a blue dagger worth 1.75g) stay for it.
  The route's merchant step counts them too.

## 0.35.649

- **The route's dotted line goes from you to your next step again.** It follows the trail the
  arrow is on. When that trail didn't end at your step, or ran thousands of yards round, the
  dots wandered all over the zone. A dotted way that doesn't end near the step, or is much
  longer than the straight line, is now drawn straight, and Flow's log notes it.
- **Walked paths are drawn as they were before 0.35.634.** Each join is a line, bold where you
  walk often. The smoothed runs of 0.35.644 are gone. The new switch icon stays, and the
  made-clean roads stay off unless you turn them on in Flow Settings.
- **Room above the professions' line** in the Flow Router and the Flow Tracker. It touched the
  route's title above it.

## 0.35.648

- **Prowling, Ctrl + Shift + your key is Prowl, to step out of stealth.** Once you prowled,
  only Prowl on your own action bar got you out of it. Rip sat on that press, and it needs
  combo points you never have in stealth.
- **The Lost Pages: no more farming one spot for a page that drops all over.** Flow sent you
  to the Saltspittle Warriors for Page 6, from Questie's data. Wowhead (Classic and Forever)
  lists 70 Ashenvale mobs that drop it, about 1 in 100 from most of them (Thistlefur
  furbolgs, satyrs, the Cenarion Protectors). The Saltspittle Warriors aren't among them, and
  the other Saltspittle murlocs drop it about once in a few thousand. Questie itself marks the
  manual's pages as having too many sources to show. Now, for anything Questie marks that
  way, the step says it drops rarely from many mobs nearby and comes while you do your other
  quests there, or offers buying it at the auction house, with no farming spot.

## 0.35.647

- **"Auction Price" sits right under the game's own "Sell Price", in the same coins.** It's the
  first of Flow's lines on an item's tooltip, above Flow's rule, so the two compare at a
  glance: what the stack you're pointing at fetches at the auction house, in gold, silver and
  copper, then in brackets each one's price and, with more than that stack in your bags, what
  all of them fetch ("Auction Price: 4s 95c (33c each, 5s 94c for all 18 in your bags)"). Your
  bank's are added while it's open. What Flow will do with the item comes right below. When
  the price was seen is under Ctrl.

## 0.35.646

- **Flow counts what drops for you.** Every corpse you loot is counted by its name, with the
  quest items that came off it. A step to get something now says what your own looting found
  ("Your looting: 46 Saltspittle Warriors, none dropped Page 6 (they dropped 1 other quest
  item)"). After 40 with none, it says Questie may have the source wrong. The diagnostics
  list the mobs and their drops.
- **What a quest needs first can be bought too.** Steps to buy a quest's things at the
  auction house only covered its objectives. Now they also cover what the quest needs you
  to carry first, like The Lost Pages' pages, when the auction house has had it (Page 6 was
  about 1s 20c). The step to get it says the price.
- **The Flow key no longer offers a quest item the game won't use.** It offered "Use Shredder
  Operating Manual - Page 3" after Chapter 1 was bound, and the game said "Missing reagent".
  A page for a chapter that's done isn't offered, and anything the game refused isn't
  offered again until you loot something.

## 0.35.645

- **An item's auction house line says what your stack fetches.** "Auction house: 33c each, 1
  day ago; this stack of 15: 4.95s; all 18 in your bags: 5.94s". The bags' total only shows
  when you carry more than the stack you're pointing at, and the bank's only while your bank
  is open.
- **The short item tooltip (without Ctrl) has less in it.** What Flow does with an item says
  what and why ("Auction house: more than your professions need"); which recipe keeps how
  many, and the price again, are under Ctrl. So is the line that only says how it stacks
  ("Stacks of 20").
- **"1 day ago", not "1 days ago".**
- **Reading a flight map's routes: the game's answer is kept in detail.** The two flight maps
  read so far gave Flow no routes at all. Next time, the diagnostics say how many places the
  map had, how many routes the game gave, and an example of one that didn't add up.

## 0.35.644

- **Walked paths look as they did before the roads, only tidier.** The world map draws your
  trails as walked again. Each run between two forks is one smooth line now, not a chain of
  short straight pieces, and the tiniest dead ends you walked once (a step aside to loot)
  are left out. Nothing else is dropped.
- **The made-clean roads (0.35.634 to 0.35.641) are off unless you turn them on**, in Flow
  Settings: "Draw the walked paths made clean (roads)". While they're off, Flow doesn't work
  them out in the background either.

## 0.35.643

- **The Flow menu's "Quest levels" is now "Quests".** A grey line inside it says what its
  choices are: how far above you a quest may be.
- **Herbs and ore near you that raise your skill: one you can't gather yet never counts.** It
  couldn't reach your minimap (Flow only lists what you can gather), but the rule now says so
  itself.

## 0.35.642

- **A ring or trinket upgrade goes into the slot it beats.** Flow compares a new ring with
  your weaker ring, but your Flow key equipped it by using it, and the game puts a used ring
  in the first ring slot. When that slot held your better ring, the better ring went to your
  bags, became "the upgrade" next, and the two kept swapping. Now the key puts a ring or
  trinket straight into the slot Flow compared it with (an empty one first).

## 0.35.641

- **Clean paths are smooth, and less is pruned.** Each path is now drawn as a smooth curve, its
  ends still meeting at the forks; the grid it's worked out on is finer (4 yards, was 5).
  Tracks join into one road only within 16 yards of each other (was 20), and only dead ends
  under 20 yards go (was 30), so real side paths stay. Paths no trip between two places
  takes are easier to see (still fainter than the bright ones). `tools\path-lab.ps1` does the
  same.
- **Clean paths are no longer made again at every reload.** Flow tidies your trails after
  each login, and that alone counted as "the trails changed": 11 seconds of work each time.
  Now they're made again when your trails really grow (150 points) or you've walked 300 new
  points.
- **A new icon for the walked paths switch** on the world map: a trail winding across in
  footsteps, from a small dot to a bigger one. It was three tracks running into one line.
- **The diagnostics keep the last flight map reading.** Whether Flow could read a flight
  map's routes was only in the log, which had moved on before anyone looked.

## 0.35.640

- **"On the minimap only" stays chosen after a reload.** One of Flow's self-tests, which run at
  every `/reload`, tried the profession arrow's ways and put back everything but "On the
  minimap only". So each reload brought the faint arrow back behind the main one.
- **Herbs and ore on the minimap: a thin ring on each spot, nothing more.** The clouds around
  them are gone. Each spot near you that you can gather (raising your skill or not) is a thin
  white ring with an open middle, so the game's own yellow tracking dot shows inside it when
  one is up; an empty ring means it's gone. A spot too far for the minimap to show its dot is
  a grey disc until you're near enough. Flow guesses 100 yards; `/flow nodes seen <yards>`
  changes it.
- **The one the profession pointer aims at gets the ring of eight dots,** like your route's
  target. It's smaller and in the profession arrows' colour, with the middle left open. On
  the minimap only, it aims at the nearest herb or vein that still raises your skill. It was
  a black disc with white dots that hid the herb under it.
- **Both profession arrows are the same violet:** the faint needle under the main arrow
  (dark grey before), the small arrow beside it, their lines on the world map and their
  minimap target.

## 0.35.639

- **Clams, crates and boxes get opened early.** A dozen clams take a dozen slots; their meat
  is one stack. Opened once your bags are full, there's no room for the meat. Now your Flow
  key opens anything in your bags that holds loot (the game says so, or its words say "Right
  Click to Open") when it has nothing else to press. That's one a press, while a slot is free
  for what comes out. Flow Improvements lists them, higher up once your bags are tight.
  Locked boxes are left alone. Flow Settings (Loot and selling) turns it off.
- **What to drop when your bags are nearly full.** With 4 slots free or fewer, Flow
  Improvements names the 3 stacks worth least, cheapest first, among the things Flow would
  part with anyway: outgrown food and drink, other classes' reagents, junk. Never a quest
  item, something you told Flow to keep, or a stack worth more than a gold. Flow never
  destroys anything here by itself. `/flow bagroom` shows what it sees.

## 0.35.638

- **Clean paths: open ground is no longer filled in as if it were a gap in a road.** Each look
  for holes stopped at a size limit, and the next one, started beside it, mistook open ground
  for a hole. On Kalimdor that filled in 23,642 cells and made thick roads with loops. The
  paths are made again with the fix.
- **Flow Dungeon Map says plainly that this game has no dungeon maps.** Flow asked every one
  of the game's maps: WoW: Forever has none for dungeons, and doesn't say where you are inside
  one. The window no longer tells you to walk in once to learn the map.

## 0.35.637

- **The Lost Pages: no more steps for pages you don't need.** The quest data lists all twelve
  pages, and Flow made a step for every page you didn't carry, even when its chapter was
  already bound. Each page's use names its chapter ("Bind Chapter 3"), so a page whose chapter
  is done is no longer a step. With Chapter 3 bound and pages 2, 3, 4, 5, 7, 8 and 12 in your
  bags, the steps left are Page 1 (Chapter 1) and Page 6 (Chapter 2). Questie places both at
  Lake Falathim, so that's where Flow sends you.
- **Herbs and ore on the minimap no longer bury it.** Only the nearest gets its profession's
  icon; the rest are small dots in its colour, and spots right next to each other are one dot.
  Point at one to see how many more are by it.

## 0.35.636

- **"A quicker way" instead of a blind hold.** Since 0.35.631 the step you spent your
  hearthstone (or a flight) on stays first. If that stops being the best order, you could
  be kept on the slower one for half an hour without knowing. Now Flow keeps checking the
  order it would choose without the hold. When that order starts somewhere else and is at
  least 300 yards shorter, a bar under the Flow Tracker says so, and Flow says it once in chat:
  - **Show** draws the quicker order on the world map beside yours. Point at the bar to see
    its first five steps.
  - **Take it** switches to the quicker order.
  - **Keep mine** stays on your route, and that offer isn't made again.

  Your route doesn't change until you choose. The hold itself now lasts up to two hours.
- **`tools\path-lab.ps1` uses the same recipe and numbers as the game,** on the same trails
  and walks (outdoors only). A fourth panel draws what the game made, so the two can be
  compared.

## 0.35.635

- **Professions can be turned off again.** Under Route, Professions is a tick once more. Any of
  its four ways turns it on; untick it and profession steps are off entirely: not on the route,
  the minimap or the map, with no herbs or ore marked. The profession arrow's own menu has
  "Off" too.
- **Those trainer, cook and fishing icons on the map are Questie's.** Questie marks the
  townsfolk ticked in its own menu (the Questie minimap button), not in the game's tracking
  menu. With its "Known Professions" option on, it also marks the trainers of every
  profession you know. The diagnostics now list what Questie shows.

## 0.35.634

- **The world map draws your walked paths as clean roads.** Mulgore's tangle of tracks
  becomes a few clear paths:
  - tracks walked side by side become one road, down its middle;
  - short wanders off it (to a mob, a herb) go;
  - the ways between places you go (your steps, the NPCs Flow knows, flight masters) are
    bright, and paths no trip between two places would take are faint.

  Flow works this out in the background, a little each frame, and again when your trails
  change. Your trails themselves are kept as they are, so a better recipe can be tried later.
  Turn it off in Flow Settings ("Draw the walked paths made clean") to see every track as
  walked; `/flow paths clean` makes them again now. The arrow still follows your trails as
  before.

## 0.35.633

- **Flow Dungeon Map: why it's empty, found out.** Its maps are meant to be the game's own,
  found by the dungeon's name, not drawn as you go. Inside Wailing Caverns the game put you on
  no map at all. The diagnostics now list every dungeon map this client has (and which have a
  picture), and which dungeons in the picker have none. Looking a dungeon up also takes one
  pass over the game's maps instead of one per dungeon.
- **Richer zone maps: Flow asks the game first.** The minimap is drawn from square pictures
  of the land in the game's files. Flow now asks for the one under you and says in the
  diagnostics whether an add-on gets it. If it does, those pictures can go under Flow's
  maps.
- **For the curious: `tools\path-lab.ps1`** tries turning your walked trails into clean paths,
  offline, and draws the result next to what Flow keeps now. Tracks walked side by side become
  one road, short wanders off it go, and it keeps the shortest ways between places Flow knows.

## 0.35.632

- **"On the minimap only" no longer makes your profession steps vanish.** It used to take
  Professions off the route entirely, so the step left the Flow Tracker and the Professions
  tick went off. Now the steps stay Flow's steps, off the main route and with no arrow. The
  minimap points to the next one, and the Flow Tracker names it (violet, with its distance)
  above your top step. If you had "On the minimap only", you get the new one.
- **The Flow menu's "Route includes" is now "Route".** Professions is a heading there, with the
  same four ways as the profession arrow's menu right under it: On the minimap only, On the
  route, A faint needle under the main arrow, A small arrow of their own. Their radio buttons
  are indented, beside their words.
- **The arrow's right-click menu has no "Profession steps" part any more.** The four ways are
  under Route in the same menu. The small arrow's own options stay in its own right-click
  menu.

## 0.35.631

- **A hearthstone spent on a step isn't wasted by a reroute.** The arrow said "Quicker:
  hearthstone to Sun Rock Retreat, then fly to Thunder Bluff" for The Sacred Flame. Once you
  landed, Flow planned again from Sun Rock, where Zoram'gar was 40 yards nearer in a straight
  line, and sent you back to Ashenvale. Now, when you use your hearthstone (or take a flight)
  that the arrow suggested for a step, that step stays first until it's done, for up to half
  an hour, even over a reload. Picking another step yourself still wins.
- **Reroutes can be read back.** Flow's log now notes each change of first step with how far
  each step was from you, when your hearthstone was cast and what for, and when a held trip
  ends.

## 0.35.630

- **Why the Barrens and Stonetalon have so few paths: Flow had stopped learning.** Until
  0.35.550 a continent's trail network held 6,000 points and then learned nothing more, with
  no word about it. Kalimdor filled up in Mulgore (walked over and over) and part of the
  Barrens. Most of your Barrens walking and all of Stonetalon were never kept, so they can't
  be drawn now. Since 0.35.550 the tracks are joined and there's room again, which is why
  Ashenvale is clean and full. A full network is now said (in the log and Flow's problems
  list) and tidied at once.
- **Flow keeps every walk as you walked it.** The trail network is tidied where it lies, so
  what you walked was lost after each tidy. Your walks are now kept apart from it and never
  tidied: a point every 6 yards, about two characters each. Any better way of turning walks
  into paths can be run on them again later. The diagnostics count both per zone, so a thin
  zone shows at once.

## 0.35.629

- **An upgrade in your bags is said while you play, not only after a reload.** Flow's only
  words about upgrades came at login, so after a `/reload` an upgrade seemed to appear from
  nowhere. In play it only joined Flow Improvements (the "!" button pulsed only when it
  outranked everything there), and your Flow key offered "Equip X" only with nothing else to
  press. Now a new upgrade is said once in chat and the "!" button pulses.
- **A kept verdict can't hide an upgrade any more.** Flow keeps what it decided about each bag
  item until your bags change. Every half minute out of a fight it now decides everything
  again and compares. Item details the game sends late, and your role changing (talents read
  after login), make it decide again too. Anything that was hidden is said, and written to
  the diagnostics. `/flow upgrades` lists what Flow finds now and what it has said.

## 0.35.628

- **The world map now says how to get a flight's real route.** Flow learns the stops from the game's flight
  map, so a flight master's routes only show (A > B > C) after you've opened a flight map once.
  - **Until then,** pointing at a flight shows the straight line as before, with a line saying where to open a
    flight map.
  - **The map's flight button** says how many flight maps Flow has read routes from.

## 0.35.627

- **Combo points on a nameplate no longer cover the name of the spell being cast.** While your target casts, the
  combo point bar now moves below the cast bar and below the spell's name too, so you can see what it's casting
  and decide whether to interrupt. When the cast ends, the bar goes back up.
- `/flow combo` and the diagnostics now say how far the bar moved down and whether the spell's name was found.

## 0.35.626

- **The arrow's right-click menu is in groups.**
  - **The arrow itself:** its look (Modern, 3D, Flat lines), Colour by distance, and the text's side
    ("always above", "always below") come together at the top.
  - **Profession steps:** a line, then the four choices (on the minimap only, on the route, a faint needle,
    a small arrow of their own).
  - **The small profession arrow:** another line, then its own options. These are greyed out until you pick
    the small arrow.
  - The faint arrow's text isn't listed twice any more: "Show its step's name" covers the needle too.
- **Either-or choices in Flow's menus show round radio buttons.** The one you picked is filled and the others
  show an empty ring, so a group reads as one choice. Ticks are still ticks.
- **The arrow stops at the screen's top and bottom edges while you Ctrl + drag it.** First its text sits on the
  edge. Push a little further and the text turns to the other side, then the arrow itself stops on the edge.
  A line on the edge shows while it's held there. This needs the alignment lines on (they are by default).
- **At the bottom of the screen, the arrow's text goes above the arrow when it would run off the bottom.** It
  already went below at the top.

## 0.35.625

- **The flight lines on the world map follow the game's own routes.** Before, the map drew a straight line
  between any two flight paths you have, such as Zoram'gar to Sun Rock. The game flies that one through the
  Crossroads.
  - **How Flow learns the routes:** each time you open a flight map, Flow reads the stops the game will make on
    the way to every place it lists.
  - **Click a flight master:** the map shows its flights, the way the game's flight map does.
  - **Point at another flight master:** its whole route lights up in the route's colour, every stop included,
    with the stops and the time above it ("Zoram'gar Outpost > Crossroads > Sun Rock Retreat: about 3 min").
  - **A flight master whose flight map you haven't opened yet:** Flow works out its route from the flights it
    has seen and says "Likely".
  - **Flights with no route known yet** keep their straight line.
- **Your next step's flight on the map follows its stops as well.** Flight times Flow hasn't timed yet are now
  estimated along the stops, so the route judges a flight with a detour better.

## 0.35.624

- **Urgent steps come first only once you're near them.** Three steps work this way, the nearest first. Further
  off, each is planned where it fits, so none of them drags you across the map. Before, full bags made a
  merchant 2,400 yards away the first step, by hearthstone, to sell one item.
  - **Broken gear:** the Repair step comes first within 900 yards, nearly broken within 500, and it weighs
    more on the route.
  - **Full bags:** the merchant comes first within 500 yards.
  - **A flight master you don't have:** within 300 yards, learning its flight path is your next step.
- **The repair vendor is the nearest by the paths you've walked**, as Nearest... is, not one across a mountain.
- A self-test respects your own hover choice for button 3.

## 0.35.623

- **The Flow Router has a standing line for your professions**, right under your waypoint's line (when you
  have one) and above the route. It shows "Looking for: Kingsblood, Liferoot (Herbalism 174)" in the
  profession's colour, with its icon and how far the nearest one is. It's there while profession steps are
  on the minimap, the needle or the small arrow, since they aren't part of the route then. With profession
  steps on the route it goes away: they're steps in the list. A click opens the small arrow's step;
  right-click chooses how profession steps show.

## 0.35.622

- **Bags full: emptying them is the route's first step.** "Bags full: Sell at a merchant" was there, but 22nd,
  behind steps that loot more you couldn't carry. Now it comes first while your bags are full, unless you
  picked a step yourself.
- **The hearthstone step knows every innkeeper you've talked to.** Splintertree Post's innkeeper wasn't on
  Flow's list, so Ashenvale never offered "Set hearthstone". Every innkeeper Flow has learned from you, or
  that Flow players shared, now counts. It's offered when more of your route is near that inn than near
  your home.
- **The herbs on the minimap move smoothly with it.** Each spot is its own small soft disc that moves with
  the map, with an icon on every one in view. Before, one outline was wrapped round each group of spots,
  and it changed shape, jumping about, as spots came over the minimap's edge.
- **Heals and the escort NPC: the diagnostics will say.** They now record who each button's heals go on,
  and whether the game's auto self cast is on (with it on, a Flow heal goes on your friendly target, else
  you). A heal press logs who it went on and whether your target was one you can help.
- A self-test follows the buttons' new "Button 1 casts" choices.

## 0.35.621

- **The move cursor no longer gets stuck.** With Ctrl over a Flow button, its move handle shows the
  four-arrow cursor. Letting go of Ctrl hid the handle under the mouse, and the game never told it the mouse
  had left, so the four-arrow cursor stayed, through right-click turning too. Now the cursor Flow sets is put
  back the moment the mouse isn't over the frame that set it, or that frame is hidden. The route rows' hand
  cursor is put back the same way.
- If a cursor is ever left behind like that again, Flow puts it back and notes it in the problems list
  (the diagnostics).

## 0.35.620

- **An item vendors won't buy says what to do with it.** Flow kept such items saying only "vendors won't
  buy it" (the Waylaid Crates). Now its bag line and tooltip go by the item's own words:
  - "open it: right-click it in your bags" for one to open;
  - "it begins a quest" for one that starts one;
  - "use it (right-click): ..." with its Use line;
  - else what it fetches at the auction house.

## 0.35.619

- **Profession steps: "On the minimap only" is the first of four choices**, and it's the default:
  - **On the minimap only**: the herbs and ore near you are marked on the minimap.
  - **On the route**.
  - **A faint needle under the main arrow**.
  - **A small arrow of their own**.

  The choice is in the small arrow's right-click and the main arrow's Arrow section.
- **On the minimap, the herbs and ore that still raise your skill are clear:**
  - the profession's icon sits on each of the nearest eight, ringed in its colour, over its soft cloud;
  - hovering one says what it is, its skill, how far, and whether you've gathered one there;
  - a pointer in the profession's colour points to the nearest one.

  Spots Flow learned from your gathering count too, from the moment you pick there.
- The Flow menu's Route includes says "on a small arrow of their own", with nothing in brackets.

## 0.35.618

- **Every Flow button has the same settings.** Right-click any one: each button, 1 to 4, has its own
  "Button N casts" section:
  - **As it is**, by its jobs (which it names), or a theme: Attack, Heal, Self, Others, Buffs and food,
    Utility, Everything.
  - **Heals on whoever your mouse is over**, a tick.

  Button 1 had neither, and buttons 3 and 4 had no "As it is".
- **Button 1 can take a theme too.** Its key stays your rotation's pick, so the pull, your forms and the
  fight lock are as they were. The theme fills its Shift, Ctrl, Alt and Ctrl + Shift from the same plan as
  the other buttons, nothing twice. As it is, it chooses the way it always has.
- The diagnostics' button plan lists every button that takes its presses from it.

## 0.35.617

- **Every Flow button has the same tooltip.** First the spell it casts (the game's own tooltip for it), then
  "Button 1 · Q" and why Flow chose it. There's no "self button" or "target button" any more. In a fight it
  also says which spell the key holds.
- **Hold Ctrl over a button for everything**:
  - what Shift, Ctrl, Alt and Ctrl + Shift cast and why;
  - what's coming up;
  - its jobs;
  - how the presses work.

  Pressing or letting go of Ctrl redraws it. With Ctrl held you're over its move handle, which shows the
  same full tooltip with one line for moving it, so you can learn what each button does while you arrange
  them. It works in a fight too.
- Buttons 3 and 4, which only said "Button 3" and its jobs, now say the same as buttons 1 and 2.

## 0.35.616

- **Flow learns herb and ore spots from what you pick.** Where a herb or vein grows comes from Questie's
  data, and where that has no spot, Flow sent you far off, past the Kingsblood beside you. Now every node you
  gather (the herb you loot says which) is kept as a spot for every character on the account. It's on the
  herb step and the arrow from then on.
- **The small profession arrow passes over spots you've picked or found empty.** It used to keep sending you
  back to the same spot. Now it points at the nearest one that isn't resting, as the main arrow does:
  - a spot you picked rests for 4 minutes;
  - a spot you stood at for a few seconds with nothing there rests for 15 minutes.

  This works whether the herb step is on the main arrow or the small one.
- The diagnostics say how many spots Flow has learned, by herb.

## 0.35.615

- **Best first never leaves a gap.** The buttons fill in one order: every button's key (biggest button
  first), then every Shift, then Ctrl, then Alt, then Ctrl + Shift. A press is filled only once the one
  before it is.
- **Rare spells come last instead of jumping to the bottom.** Rebirth, a resurrection and your potion take
  the next empty press after everything else. Before, they went straight to Ctrl + Shift and Alt, leaving
  Shift and Ctrl empty. A rare one that's due (Rebirth with a dead friend targeted) goes with what's due.
- Best first stays off unless you tick it: right-click any Flow button, or Flow Settings, Your easy key.

## 0.35.614

- The small profession arrow's drag says in the diagnostics how it moved: held by the alignment lines,
  or moved by Flow and why the lines didn't take it. It also says which line it settled on, if any. It
  didn't snap for you, and nothing saved says why yet: this tells the next save.
- The self-tests' pretend drags of the small arrow no longer write "the small profession arrow is Free" into
  your log.

## 0.35.613

- **Best first is off unless you turn it on, for everyone.** With it on, a button's presses could change
  between fights (Prowl on button 1's Shift, where Ferocious Bite belongs). Your buttons lay out the way
  they did before it.

## 0.35.612

- **The small profession arrow snaps to the alignment lines**, as the main arrow does. While you Ctrl + drag
  it, it jumps onto the screen's middle, its thirds and quarters, and the main arrow's middle, and the line
  shows.
- Its menu has a line above Docked and below Free.
- **Best first: what's due takes the keys first.** Each button's key goes to what you need now, nearest
  button first. A button's theme picks among what's due, then among the rest. Before, button 2's key held a
  heal nobody needed while due attacks sat on presses.
- Four self-tests now set what they check (Best first off, the arrow Docked with its name under it), and the
  Arrow section's new name, so your own choices don't fail them.

## 0.35.611

- **Item tooltips don't say "Flow" any more.** The lines under the thin rule are Flow's anyway, so "Flow: for
  your quest...", "Flow: your class can't use this" and "Flow score" now read "for your quest...", "your
  class can't use this" and "Score".
- **Best first deals from the biggest button out.** Buttons are filled biggest to smallest, so
  everything gravitates to the button you made largest. Buttons the same size go by number.
- **Rare spells stay close.** Rebirth, a resurrection and your potion go on the first button's Ctrl + Shift and
  Alt, then the next button's, not one to each button down the line.
- Best first is on unless you've chosen, on a developer's own copy of Flow; for everyone else it stays off
  until they turn it on.

## 0.35.610

- **Nearest... goes by the paths you've walked.** "Nearest... Repair" used to pick the closest in a straight
  line, which could be over mountains with no way through. Now the closest few are measured along the
  paths you've walked: going back to Splintertree Post wins over a vendor your paths don't reach. One
  your paths don't reach still counts, at three times its straight-line distance, so one just over
  there isn't passed over. The chat line says which: "812 yd along the paths you've walked", or "no path
  of yours goes there yet".
- **The small profession arrow is Docked or Free**, as the buttons are:
  - **Docked**: beside the main arrow, moving with it.
  - **Free**: anywhere on the screen, on its own. A Ctrl + drag frees it; Ctrl + right-click docks it again.
- **Its right-click shows its options, flat:** what the steps are on, Docked or Free, its step's name
  shown or not, and above or under it. There are no sections in a menu that small.
- **The main arrow's right-click section is "Arrow"**, and the profession arrow's options are in it too. Flow
  Settings calls it "Arrow" as well.

## 0.35.609

- **Each window's right-click has a section of its own settings**, above the Flow menu:
  - **The arrow**: its look (style, colours, what it shows) and every setting about it (its text above or
    below it, the dark band behind its step name, the game's own marker on your step, the alignment
    lines).
  - **The Flow Tracker**: its own switches, now with the Nearby line too.
  - **Flow's buttons**: "More for the buttons": the Ctrl preview, Best first, the glint and sparks, the
    out-of-range flash, clicking the icons beside it, what a spell waits for, the health fade, the self
    button's next buff, and fight tuning.
  - **Flow Improvements**: right-click the ! button: open it, say them in chat, how many are hidden. The
    Flow menu follows.

  The small profession arrow and Flow Meters have had theirs already. Flow Settings still has everything,
  in its groups.

## 0.35.608

- **Holding Ctrl shows your spells, not move boxes.** The move box, size and "drag to move" note on each
  button are drawn only once the mouse is over one of Flow's buttons, or while you drag one. Ctrl alone
  shows what each press casts, as a casting modifier should.
- **Nothing moves, and no Flow menu opens, in a fight.** This covers the arrow, the buttons, the Flow
  Tracker, the advice button, Flow's windows, and every right-click menu (the arrow, the buttons, the
  meters, the tracker). After the fight they work again.
- **The suggestion icon on button 1 is clear of the Ctrl word.** "Press this instead" (the heal or spell Flow
  advises when the key holds another) now sits at the top of the column beside the icon. From the top:
  the suggestion, the held modifier's word, the key's name.

## 0.35.607

- **The small profession arrow no longer sticks to your mouse.** Letting go of Ctrl before the mouse button
  left it following the mouse. Flow now moves it itself, and the move ends whenever the mouse button is
  up, whatever the keys, and at the start of a fight.
- **Right-click the small arrow** for its own menu:
  - what profession steps are on: the route, the needle under the main arrow, or the small arrow;
  - its words, shown or not, above or under it;
  - "Put it back beside the main arrow".

  A click opens its step. It takes the mouse only out of a fight.
- The Flow menu calls it "a small arrow of their own (starts beside the main arrow; Ctrl + drag it
  anywhere)", since it can be anywhere now.

## 0.35.606

- **Gather shows on your key only with a herb or vein in front of you**, where the game says so. The game's
  soft target is what your Interact key would reach, and Flow reads it. The first time you gather, Flow
  looks whether the game named the node. Once it has, Gather shows only while one is in front of you, not
  all over a herb step's area. Until then (or on a game that doesn't say), it shows at the step as
  before. The diagnostics say which it is.

## 0.35.605

- **Flow Meters: pick any meters, from one up.** Right-click the meters:
  - **Meters**: tick the ones you want: threat, damage per second, total damage, healing per second,
    total healing, damage taken, interrupts, deaths. One alone is fine; four at once too.
  - **Rows of meters**: from 1 (all side by side) to one above the other. Four meters in 2 rows are a small
    square. The menu says the shape ("2 rows, 2 across").
  - **People in each meter**: 2, 5 or 10. This is what the menu called "Rows" before.

  Your meters stay as they were (threat and the one you counted), side by side or one above the other as
  you had them.

## 0.35.604

- The small profession arrow beside the main one keeps pointing while you stand at your main step. Only
  the long needle under the main arrow goes away there, where it would run across the main arrow's ring.
- A self-test follows the professions' arrow choice in the Flow menu (it isn't one of Route includes'
  ticks).

## 0.35.603

- **Best first**, a new way for Flow's buttons to choose. Turn it on from any Flow button's right-click menu,
  or in Flow Settings, Your easy key. It's off unless you turn it on.
  - Every button draws from one pool: attacks, heals, cures, food, your buffs, your group's buffs, utility,
    Rebirth.
  - What's due now goes on button 1's key first, whatever kind it is. Walking along with a buff run out,
    the buff is on your easiest key, not on the self button. In a fight, or with your rotation's next spell,
    button 1's key is that spell, as always.
  - Then come buttons 2, 3 and 4's keys, then each one's Shift, Ctrl, Alt and Ctrl + Shift.
  - Buttons after the first take what fits their theme where something does, so a situation lays out the
    same way each time. A press nothing fits still gets the best left, so no key sits empty.
  - Rebirth and your potion stay on the low presses. Nothing goes on two buttons.
  - A button with nothing due goes away out of a fight, and comes back for it.
- **One cure for each kind.** Abolish Poison and Cure Poison were both on button 3, a press wasted. Now it's
  the best one you know of each kind (Abolish Poison), and the one for what's on you comes first.

## 0.35.602

- **Every button shows its own size while you hold Ctrl**, on the button itself. Turn the mouse wheel over
  one and its size changes there. Before, a pair showed one size, of the button its note hung from.
- **In Two pairs, button 4 has a size of its own.** Make the top one smaller than the bottom one, or the
  other way round. A button in a column or beside the target button keeps a size of its own too, sized
  where it sits (the wheel used to pull it off its dock). A row keeps one size for the row.
- In Two pairs, the "drag to move · wheel over a button to resize it" note goes under the bottom button of
  the right-hand pair, not over it.

## 0.35.601

- **A group of buttons lines up by its middle.** Dragging the target button lines up the box round
  everything that moves with it: the docked self button, and buttons 3 and 4 in a row, column or beside.
  So the whole pair or group centres on the screen's middle, not just the top button. Button 3 in Two
  pairs lines up with button 4.
- **Alignment lines at thirds and quarters**: upright lines at 1/4, 1/3, the middle, 2/3 and 3/4 of the
  screen's width, each named beside it while it shows.
- Flow Settings, Easy keys: "Add one" and "Remove" sit in the Set key and Clear columns ("Remove the last
  button" ran off the page); their tooltips say the rest. The heading says "your buttons' keys", not "two".

## 0.35.600

- **Flow Professions is laid out again, nothing running into anything.** The suggestion at the top wraps and
  the window grows to hold it. Below it come three parts:
  - **Gathering**, a table: each gathering profession, then **sell all**, then **keep for**, the crafts that
    use it (Mining for Blacksmithing and Engineering, Herbalism for Alchemy, Skinning for Leatherworking).
    Tick as many as you like. Sell all unticks and greys its row's keeps.
  - **Crafting**.
  - **Secondary**.

  The "Later" button that went round a list is gone; your Later profession is now ticked under keep for.
  `/flow gather for alchemy` does the same from chat.
- **The small profession arrow moves**: Ctrl + drag it anywhere, and it keeps that place next to the main
  arrow. Ctrl + right-click puts it back down and to the right.
- The Flow menu's Windows has no "Setup": it opened Flow Settings too, at Suggested WoW settings.

## 0.35.599

- **The profession arrow beside the main one is the main arrow, smaller and violet.** It's the same art in
  the arrow style you picked, at 60% of the size, down and to the right, with its words under it at their
  usual size. Under the main arrow it's still the long faint needle.

## 0.35.598

- **Item tooltips are short, and Ctrl shows everything.** Under an item's own lines Flow draws a thin rule,
  then one line of each thing it knows:
  - its score and what to do with it;
  - what Flow does with it in your bags;
  - the quest it's for;
  - how many you have;
  - where it comes from;
  - the auction house price.

  Then "Hold Ctrl for details". Hold Ctrl and the tooltip changes at once to all of it, with a thin rule
  between each part.
- **More from the auction house with Ctrl:** the lowest, highest and average of every price Flow has seen,
  how it moved since the first, the 7 and 30 day averages, what a vendor pays against it, and Alt + click
  for the Flow Prices chart.
- Flow Settings, Loot and selling: "Short item tooltips (hold Ctrl for everything)". Off: always all of it.

## 0.35.597

- **Professions' arrow is one choice of three** under Professions in the Flow menu's Route includes:
  - on the route;
  - on their own faint arrow, under the main one;
  - on their own faint arrow, beside the main arrow.

  It was two ticks you could have on together, though "beside" is only where the faint arrow goes.
  Flow Settings' "Profession arrow beside the main one" now turns the faint arrow on with it. The
  diagnostics now say what the faint arrow is doing, to find out why it didn't show with both ticked.
- **The arrow stays on the screen when the window gets smaller.** Dragged without the alignment lines, its
  place was kept as a distance from the screen's bottom-left corner, so a smaller window (Remote Desktop)
  left it off the top. It's now kept from the nearest edge, like Flow's other frames, and a place saved the
  old way is changed over the first time the arrow is on the screen.
- Repeatable hand-ins' tip says what the tick does and doesn't: one step while you carry what they take
  (skip or hide it to keep the items), and never a repeatable quest to accept.

## 0.35.596

- **Pixel's Warsong Saw Blades is "Bring Deadly Blunderbuss to Pixel", not "Accept".** You take that quest
  and hand it in on the spot, for a Deadly Blunderbuss: without one, its Continue button stays grey. Flow
  now holds the step back until you carry what the quest asks for, says why, and gives its auction house
  price when it has seen one for sale. Any quest that asks for something this way works the same.

## 0.35.595

- **The Lost Pages is on your route.** Its three chapters are made from pages, and Questie places only two
  of the pages still to get, so the chapters said "Flow doesn't know where".
  - The other pages now get steps where the quest's placed pages are found (Windshear Crag). Their details
    say why.
  - The chapters come after the pages, in the same place.
  - When you find a page somewhere else, Flow learns that spot.
- **A quest item you can buy says so.** An objective Questie can't place, with the item seen at the auction
  house, now reads "Buy it at the auction house" with the price, instead of "doesn't know where". Its buy
  step does it once you have the gold. (The Craftsman's Writ's Tranquil Mechanical Yeti: about 47g.)

## 0.35.594

- **The improvements aren't listed twice at login.** The "Still to do before you leave" list and the "ways
  to improve" list printed the same lines a second apart. Now neither list repeats in chat what the other
  said in the last two minutes, and one with nothing left to say stays quiet. `/flow advice` always lists
  everything.
- The Flow menu's Nearest... has "Bank" (it was "Banker", the same name as the Flow Banker window under
  Windows).

## 0.35.593

- **Fight tuning reads how often a fight got close, not only deaths.** Flow Hub's shared fights now say how
  many fell below 35% health:
  - 26 of 74 against two enemies;
  - 8 of 14 against three or more;
  - 18 of 339 against one.

  So a druid at level 10 to 19 with no fights of their own at a size starts with heals about a third sooner
  against two enemies, and as early as Flow allows (half the usual hits) against three or more. Against one
  enemy, almost as usual. Your own fights move it from there.
- **Heal sizes are known by rank.** Flow Hub's sizes are kept per rank (Healing Touch: 112 for one rank,
  581 for another). Flow now uses the size for the rank you have before the tooltip's number, which has no
  spell power in it. Your own heals still come first once Flow has seen one land.

## 0.35.592

- **Buttons 3 and 4 go away when there's nothing to do**, like the target and self buttons. Out of a fight
  each shows only when one of its presses is due:
  - a buff, food or bandage you need, or a group buff someone lacks;
  - a dead friend you target;
  - an enemy you target (a fight is near: its attacks and heals).

  At the pull it comes back with its fight presses. It stays up while Flow's buttons are unlocked to move,
  or while Ctrl shows them.
- **Feral Charge no longer pops up three times in Flow Spells.** Your spellbook shows a spell's form
  version under its own name while you're in the form ("Feral Charge - Bear" in Bear Form, "Feral
  Charge - Cat" in Cat Form). Flow took each for a newly learned spell, and switching forms brought the
  cards back. Now:
  - Flow remembers every spell your character's spellbook has shown;
  - a form's version of a spell you have gets no card;
  - a spell learned while in a form gets its card under the spell's own name.
- **Place puts a form's spell on that form's bar.** Before, it always went on Action Bar 1, which in a
  form shows that form's own buttons, so the spell seemed to vanish. A spell that needs Cat Form now goes
  on your Cat Form bar, and a spell for Bear or Cat Form on the bar of the form you're in. A spell that
  needs no form still goes on Action Bar 1; if you're in a form, Flow says it's your bar out of that form.

## 0.35.591

- **Fight tuning starts from Flow players' shared fights.** Flow now ships what Flow Hub learned from 463
  shared druid fights at levels 10 to 19 (no names in it). A character with no fights of its own at a size
  starts from those numbers instead of from nothing. For example, 3 deaths in 14 fights against 3 or more
  enemies means it asks for heals a little sooner against big pulls from the first fight. Your own fights
  move it from there, as before. `/flow adapt` says where a number started from the shared fights.
- A heal's expected size comes from its tooltip (the rank you have) before the shared number, which has no
  rank. Before this, a low-level druid would have read Healing Touch as 532.
- The shared spell order (which spells go with your best fights) is worked out within each class.

## 0.35.590

- **Fight choices tune themselves from your own fights.** Flow keeps slow averages, per character, of your
  fights against 1, 2 and 3 or more enemies: how often they got dangerous (the low-health warning, a death),
  how often a heal with a cast time got cut off, and how a heal after War Stomp went. Each fight moves them a
  little. Where fights go badly Flow asks for a heal sooner (never sooner than half the usual hits); where your
  Regrowth or Healing Touch gets cut off against two or more, it suggests Rejuvenation first, and War Stomp
  first to stun them for the cast while heals after it land. When big pulls cut your heals off, the self
  button's quick heal in a fight is the instant one. Nothing changes until 5 fights or casts say so.
  `/flow adapt` shows the numbers and what they chose; `/flow adapt reset` starts again. Flow Settings, Your
  easy key: "Tune heals from your own fights" turns it off.

## 0.35.589

- The Flow menu's Windows lists the Flow Professions window as "Profession plans", so it isn't a second
  "Professions" beside the Route includes tick.
- Four self-tests follow the recent changes: Professions off the route by default, Buttons under Windows,
  spell names running away from the middle of the screen, buttons named by number.

## 0.35.588

- **Well Fed comes back before it runs out**: with under a minute left and Well Fed food in your bags,
  that food is suggested again (on the self button, or button 3 or 4 with a Self or Buffs theme), as it
  is when you aren't Well Fed at all.

## 0.35.587

- **Button 2 can take a theme too.** Right-click any Flow button: "Button 2 casts" is "As it is" (its
  heals, cures, food and buffs, chosen the way it always has: nothing changes unless you pick) or a theme.
  With a theme its key and its Shift, Ctrl, Alt and Ctrl + Shift come from the same plan as buttons 3 and 4,
  nothing any other button casts. So button 2 can be another Attack button and button 3 (your R) the Heal
  one: the heals and your potion then go on the planned buttons, not the target button's Shift and Alt.
  (Button 1 keeps its own way of choosing.)

## 0.35.586

- **Professions are "nodes only" by default, for everyone.** Herbs, ore and quest drops near you show on
  the minimap and on a "Nearby" line in the Flow Tracker, now above your top step: things to pick up when
  it's handy, not steps, and the route's order doesn't change for them. Tick Professions under Route
  includes (Flow menu) to have its steps on the route again. Flow Settings, Finding your way: "Nearby herbs
  and ore above your top step" (off: under the steps).
- **The faint profession arrow can sit beside the main one**: down and to its right, smaller, with its
  words under it, and the main arrow keeps its size ("beside the main arrow" under Professions in the Flow
  menu, or Flow Settings).

## 0.35.585

- **The Flow Talents and Flow Key Bindings tabs sit on top of their windows** again, like Flow's other
  tabs: they were drawn behind the talent window and the spellbook, whose borders sit higher than the
  window itself. A tab now goes over every piece of its window, in the window's own layer, each time it
  shows.

## 0.35.584

- **Holding Ctrl shows your real buttons, all of them.** No more ghost pictures with sample spells over
  them (Ctrl is a press you cast with): out of a fight, while you hold Ctrl every Flow button shows as it
  is, with the spells it casts now, even one hidden because it has nothing to do. Button 1, which hides
  with nothing to press, shows what its key casts at the pull (it was missing before). Let go and the idle
  ones go again after about 2.5 seconds; your key still casts what it did.
- **Every button's key is beside it**, toward the middle of the screen (on the right of the screen: at its
  left), not above it; the other side from its small icons.
- **Holding a modifier shows that press on buttons 3 and 4** too: the big icon becomes what Shift, Ctrl,
  Alt or Ctrl + Shift would cast, in a fight as well.
- **In a pair (Two pairs, Column) the press names are centred in the gap** between buttons 3 and 4.

## 0.35.583

- **Buttons 3 and 4 have the small icons the target button has**: what Shift, Ctrl, Alt and Ctrl + Shift with
  the key cast, getting smaller away from the button (36, 30, 25, 22), each with its press above it, on the
  side away from the middle of the screen.
- **Two pairs**: a new layout (right-click any Flow button, Where they go). Buttons 1 and 2 one over the
  other as before, and 3 and 4 the same: Ctrl-drag button 3 and its pair goes with it, to the other side
  of the screen, say. In a pair the top button's icons sit on its bottom edge with the press names under
  them, the bottom one's on its top edge. Column stacks the two pairs.
- **The icons flip side as you drag across the middle**, but not right at it: a button keeps its side
  until it's clearly past the middle, so they don't flicker.
- **Spell names run away from the middle**: on the right of the screen a button's name starts at its left
  edge, on the left it ends at its right edge, keeping the middle clear.
- **"Show what Shift, Ctrl, Alt do beside each button"** (right-click any Flow button): off hides every
  button's small icons; pointing at a button still says each.

## 0.35.582

- **A Utility theme for buttons 3 and 4**: for when a fight goes wrong. Its key and presses get what you
  know of: interrupts and stuns (Bash, War Stomp, Hammer of Justice), getting away (Entangling Roots,
  Nature's Grasp), putting one to sleep (Hibernate, Soothe Animal), your potion and Rebirth on the lowest
  presses. They stay on the button through the fight. Right-click any Flow button: Button 3 casts, Utility.

## 0.35.581

- **Flow Meters side by side.** Right-click the meters: Columns (meters side by side) puts threat and DPS
  next to each other (the new default) or one over the other; Rows now says it's the people in each
  meter.

## 0.35.580

- **Buttons are named by number everywhere**: Flow Buttons no longer says target button and self button
  (button 1, button 2, ...); its presets are named by what they do (Fight, Look after you, Buffs, Heals).
- **The Flow menu's Windows**: the Buttons section is gone; "Flow windows" is just Windows, and its
  entries drop "Flow": Settings, Improvements, Professions, Setup, Banker, Meters, Buttons.
- **Hold Ctrl shows button 1 too**: its picture was left out of the preview.

## 0.35.579

- **Buttons 3 and 4: no attacks to fill a heal or buff button, and never an empty key.** In game a heal
  button whose heals were all on the self button had no key and Prowl, Dash and Cower on its presses.
  A button that isn't for attacking now fills its spare presses with other kinds only (cures, food,
  your buffs); rare ones (Rebirth) still from the bottom; and when its theme leaves the key empty, its
  first press moves up to the key.
- Two self-tests follow the new menus: the layouts are counted by name (button themes are choices too).

## 0.35.578

- A self-test of the target button's presses allows a heal with no unit set (since 0.35.565 the game puts
  it on a friendly target, else you).

## 0.35.577

- **Hold Ctrl to see every Flow button, fully lit, and move it.** Out of a fight, a quick press of Ctrl
  flashes a faint picture of each of your Flow buttons; hold it and they stay, each with its key and
  Shift, Ctrl, Alt and Ctrl + Shift lit with the spells Flow would put there now, so you can see how they
  look with everything showing. A button hidden with nothing to do (the self button) shows too, so
  Ctrl + drag moves it and Ctrl + wheel sizes it. Let go and they fade. Only pictures: nothing is cast.
  Flow Settings, Easy keys: "Hold Ctrl: see all your Flow buttons to move them".

## 0.35.576

- **Buttons 3 and 4 have a theme, and never cast what another button does.** Right-click any Flow
  button: "Button 3 casts" Attack, Heal, Self, Others, Buffs and food, or Everything. Flow gathers
  every spell worth a key now (your attacks and interrupt, your heals, your potion, cures, food,
  your buffs and your group's, a dead friend: Rebirth, your resurrection) and deals them out: each
  button's key the best of its theme, Shift, Ctrl, Alt and Ctrl + Shift the next; rare ones (Rebirth,
  your potion) on the lowest presses; a press its theme can't fill gets the best left of any kind.
  Nothing twice, and nothing the target and self buttons already cast. The plan is in the
  diagnostics. (The target and self buttons join the same plan next.)

## 0.35.575

- **The self button's picture no longer vanishes.** Its heal was drawn only at 90% health or less (so a
  heal isn't suggested when you're full), and that also hid it while you held Shift or Ctrl (the button
  shows that press's heal) and while its edge pulsed orange for a heal Flow wants, leaving a bare
  coloured square. Neither fades now; and if the game ever refuses the fade, every part is shown again
  instead of staying see-through. The log notes each time the fade turns on or off, with why.

## 0.35.574

- Two self-tests follow the button changes: a heal with nobody named goes on a friendly target, else
  you (0.35.565), and docking the self button is the layout in the buttons' right-click menu (0.35.564).

## 0.35.573

- **"Keep set for" shows each spec's set**: white with a set, grey with none, orange when its set was
  deleted (point at it for what to do). Ticking a spec that has no set says it's building one, so the
  set appearing isn't a surprise.
- **A kept spec's deleted set comes back as it was.** Build sets (and ticking it) bring back the deleted
  set from Flow's copy, the pieces you chose, instead of building a new one; with no copy it's built
  from your bags as before. The message when a set is deleted says how it comes back.

## 0.35.572

- **The Fishing set holds only your fishing pole.** Every slot but your hands is "ignore this slot", so
  putting it on swaps your weapon for the pole and leaves the rest of your gear alone (it used to list
  everything you happened to wear). A Fishing set made before this is built again that way once, out
  of a fight, a little after login.
- **A deleted Fishing set comes back the same way**: "Restore Fishing" (right-click a set icon on your
  bags, or `/flow sets restore Fishing`) builds it again from your pole, not from the old copy.

## 0.35.571

- **The route follows the paths you've walked.** On the world map the dotted path of every leg (not just
  the one from you to your next step) now goes along your walked paths when one leads there, at most
  half again the straight line; no extra steps, just the way. A path you walk again and again (most of it
  walked 3 times or more) counts as one you know: the arrow and the dots follow it even when it sets off
  away from the step at first or runs up to two and a half times the straight line, as into Splintertree
  Post, where you walk round to the gate.

## 0.35.570

- **Walked paths on the world map: yellow, and stronger the surer they are.** A path walked once is
  faint and thin; walked ten times or more it's bold and solid. Paths walked only once or twice (the
  Barrens, Ashenvale) no longer drop off a whole continent's map: it draws up to 6000 lines, not 2500.
- **Another map, and the old paths go at once**: the new map's are drawn a moment later, never the old
  ones over it.

## 0.35.569

- A self-test of the dungeon route's line under the arrow checks the rule from 0.35.546 (the line
  only on the dungeon route itself).

## 0.35.568

- A self-test no longer writes "let the deleted set 'Restoration' go" in the log at every reload (it
  was the test's own pretend set; your real set copies were never touched).

## 0.35.567

- **Buttons 3 and 4 take any job and have presses.** Every job but the target button's own (the fight,
  gathering, fishing) can go on button 3 or 4 in Flow Buttons: your heal, cures on you, eating and
  drinking, your buffs, buffing and healing your group. The key casts the first of its jobs' steps
  (in Flow's usual order); Shift, Ctrl, Alt and Ctrl + Shift with the key cast the next ones, shown as
  small icons under the button (point at it for what each does). In a fight its heals stay; buffs,
  food and cures wait for the end of it. A job moved off the self button no longer shows there, and
  one moved off the target button isn't cast by it.

## 0.35.566

- **Pixel's Warsong Saw Blades quest is a step wherever you are.** 0.35.561 made the Warsong Supplies
  hand-in wait for it, but quests to pick up are only the ones near you, so from Dustwallow Marsh
  nothing told you to go and take it. A quest that one of yours needs first now gets its "Accept:"
  step at its giver whatever zone you're in.

## 0.35.565

- **Heals go on your friendly target, else on you**, on every button: the self button and its Shift,
  Ctrl and Alt presses, the target button's Shift heal, button 3's heal. Flow leaves the unit open and
  the game decides when you press (with "Heals land on you with no target", which Flow's setup
  suggests; with that off, heals stay on you as before). An emergency item and your own buffs stay on you.
- **Hover on any button**: Flow Buttons has a Hover tick for every button now. Ticked, that button's
  heals go on whoever your mouse is over (a party frame or the person), in a fight too. It starts off
  on the first two buttons and on for buttons 3 and 4.

## 0.35.564

- **Right-click any of Flow's buttons** (out of a fight): how many buttons, where they go, and Flow
  Buttons. The target button keeps its after-a-fight options above them. Right-clicking the self
  button or button 3 or 4 never casts.
- **Free frees every button**: picking Free undocks the self button too (each moves on its own with
  Ctrl-drag); Row, Column and Beside dock it under the target button again.
- The Flow menu's Buttons section is one line now, opening Flow Buttons; the self button's tick and
  "Dock it under Flow's icon" moved to the buttons' right-click.
- Fixed: with three buttons, a reload could take the third away (a self-test switched the self button
  off and on, and on came back as two buttons). Turning the self button on never lowers how many now.

## 0.35.563

- **Flow Settings, Easy keys: Button 1, 2, 3, 4.** Each button has its key and second key there now,
  named by number, with "Add a button" and "Remove the last button" (up to four). A button you haven't
  added shows its rows greyed.
- **Flow Buttons proposes a key before saving it**: press a key and it says what would happen ("Mouse
  Button 5 for button 3? It's the self button's now: it moves."), with Save and Cancel. The first-time
  guide still saves a key nothing else uses at once.
- Flow Buttons' key boxes are wide enough, and show keys short ("MB5"); point at one for its full name.

## 0.35.562

- A self-test of buffing your group no longer fails when you have a third button (then buffing your
  group is that button's job, and the test asked the target button).

## 0.35.561

- **An item a friendly NPC gives for a quest you haven't taken: that quest comes first.** Flow sent you
  to Pixel for the Warsong Saw Blades, but he gives them for a quest of his that asks for a Deadly
  Blunderbuss. When an NPC that the quest data says "drops" an item is a friendly one, takes in none of
  your quests, and offers one you haven't done, the route now has you pick that up first; then its
  own steps (the Blunderbuss) come, and the hand-in after them.

## 0.35.560

- The diagnostics say what each Flow button hangs from (the target button, or the screen) and whether
  it's hidden, and which layout placed buttons 3 and 4 (also in `/flow jobs`), to find out why a third
  button sat on its own instead of under the target button.

## 0.35.559

- The diagnostics (and `/flow questdata`) list each item a friendly NPC hands over for your quests
  (Pixel and the Warsong Saw Blades), with every quest of his: taken or not, done or not, and what
  each asks for. Flow sent you to Pixel for the blades, but he wants a Deadly Blunderbuss first; this
  shows how the quest data links them, so the route can put that first.

## 0.35.558

- A self-test of the self button's presses no longer fails when you reload while hurt (it read what
  the button showed at that moment).

## 0.35.557

- **New to Flow: pick your buttons and keys.** A new player starts with one button. When it first
  appears (your first enemy targeted, or your first fight), Flow Buttons opens on a short guide: how
  many buttons you'd like (one does everything; two adds a self button for heals, food and buffs;
  three adds one that buffs and heals your group), then "press the key for the target button", then
  the next (Escape skips one). "Not now" closes it; `/flow jobs` opens Flow Buttons any time.
- The old first-run "pick a key" page never opened (it was marked as asked on every install); it's
  gone, replaced by the guide.

## 0.35.556

- Two self-tests no longer leave their made-up entries where they read as real: a blocked action in
  `/flow problems` (the one already kept there is taken out) and a screen change in the log.

## 0.35.555

- **A third and fourth button.** In Flow Buttons pick 3 (or 4): buffing your group (a friend you
  target first, then whoever in your party lacks one) and healing your group move to it. Its heal goes
  on **whoever your mouse is over**, in a fight too (untick "Hover" in Flow Buttons to heal a friend
  you target instead). Like the other two, it can't change what it casts in a fight: buffs wait for
  the end of it, the heal stays. **Where they sit** is a choice in Flow Buttons: a row under the target
  button (the self button moves aside, keeping to its icons' side), a column, beside the target button
  (away from its small icons), or free (Ctrl-drag each). Give each a key in Flow Buttons. Buttons 3
  and 4 only take those two jobs for now: the others stay on the target and self buttons.

## 0.35.554

- **Flow Buttons**: one window for your buttons. How many (one does every job), the same on every
  character or not, then for each button a preset (Target button, Self button, Buff button, Heal
  button, Everything) and its two keys (click one and press a key; right-click clears it), and for
  each job (fight, heal yourself, cures, eat and drink, your buffs, fishing, gathering, buffing your
  group) which button does it, or nobody. Open it with `/flow jobs`, "Flow Buttons..." in Flow
  Settings (Easy keys), or the Flow menu's Buttons section. Nothing in it changes during a fight.

## 0.35.553

- **The paths you've walked, on the world map.** A third switch in the map's top left corner (under
  the route's and the flight masters') shows every path Flow learned from your walking: bold where
  you walk often, faint where you went once, joined into one path where your tracks ran close
  together (0.35.550). Also in Flow Settings, Finding your way: "Show the paths you've walked on the
  world map". `/flow paths` says how many points and joins each continent has and when they were
  last tidied; `/flow paths on | off | tidy`.

## 0.35.552

- **Your buttons have jobs.** Flow's jobs are: fight your target, heal yourself, cures on you, eat
  and drink, your buffs, fishing, gathering and route steps, buff your group. With one button it does
  every job; with the self button on, each job is on one of the two, as before (nothing changes on
  your screen). `/flow jobs` says which button does what, `/flow jobs buffs 1` moves a job (0: nobody),
  `/flow jobs 1` or `2` sets how many buttons. It's kept per character; `/flow jobs shared on` makes it
  the same on every character. The settings you had (heals on the self key, fishing on the self
  button, the target button buffing your group) are now these jobs and still work as they did.
  The start of more buttons: a Flow Buttons window, and a third and fourth button, come next.

## 0.35.551

- **Flow's buttons in the world map's corner look like Questie's and the others there**: the game's
  own round minimap-button pieces (a dark round ground, the gold ring, the round highlight) instead
  of a flat disc with a coloured ring. Off still greys the picture.

## 0.35.550

- **Your walked tracks join into paths.** Flow already learns where you walk (the arrow follows it).
  Now each point remembers how often you passed it, and tracks you walked close together become
  one path in their middle (the busier one pulls harder), so many walks shrink to a few clean
  paths. Indoors and outdoors never join. It tidies after login and after every 300 new points;
  `/flow paths tidy` does it now. How close is a slider in Flow Settings, Finding your way:
  "Walked tracks join within" (8 to 40 yd, 16 by default).

## 0.35.549

- **Flow notices problems by itself.** `/flow problems` (and the diagnostics) list each Lua error in
  Flow (its file and line), each blocked action, a Flow frame mostly off the screen or kept by the
  game's own position copy, and the screen changing size since last time, each once with how many
  times it happened.
- **With sharing on, problems go too, scrubbed**: a Lua error's file and line and the game's own words
  for it ("attempt to index a nil value"); any other words are left out, since they might quote a
  value. No names (yours, your realm's, your group's), no player links, unit IDs or folders on your PC.
- **Shared records leave out more**: a party route's steps (what another player typed) and a party
  member's quest steps (they start with their name), and your group's names are taken out of
  everything else.

## 0.35.548

- A self-test of the custom route's line under the arrow uses a step of its own instead of a made-up
  quest (whose name came from the quest data), and says what the line read.

## 0.35.547

- **Flow's buttons, arrow and panels stay where you put them when the screen changes** (Remote
  Desktop, another monitor, a new UI scale). What went wrong after a Remote Desktop session:
  - The game kept its own copy of where the easy button, the buff button, the arrow and the advice
    button were, wrote it while the screen was still in its Remote Desktop state (8% off), and put
    them back there at every login, over Flow's own saved places. Flow now tells the game not to
    keep a copy, and puts its frames back itself after login.
  - Places were kept from the screen's bottom-left corner, so on a smaller screen everything slid
    up and across: the easy button crossed the middle and its small icons flipped sides, and the
    Flow Tracker was pushed into the corner. Each place is now kept from the nearest edge or the
    middle, as the game does. (A place you set before this is kept as it was until you move it.)
  - Nothing was laid out again when the window or the UI scale changed while playing. Now Flow puts
    everything back half a second later (after a fight, if you're in one).
- `/flow screen` lists Flow's frames and where they are; `/flow screen fix` puts them back now. The
  diagnostics carry the same list.
- The self-tests' practice drags no longer write "settled by" lines in the log.

## 0.35.546

- **The dungeon run's line under the arrow shows only while you're on its dungeon route** (its steps
  alone). A run that's just part of your usual route no longer says "prepared (your usual route)"
  there; the Flow menu's "Only the dungeon run" still puts you on it.
- **A custom route has a line under the arrow too**: "Custom route: Cure Poison + Blackfathom Deeps
  (click: change)". A click lists its lines to take out one at a time, the dungeon route for a run
  among them, and "Clear your custom route".

## 0.35.545

- A self-test of Flow Auctions' box widths allows the game's rounding to whole screen pixels (and
  says the widths it read).

## 0.35.544

- The diagnostics note your screen: the game window's size, the UI scale setting, and how big a frame
  reads back. (Six of Flow's self-tests read every frame about 8% bigger than Flow made it; this says
  whether the game's scale or window changed.)

## 0.35.543

- **Flow Auctions: room in and around the boxes.** The numbers sit a little in from the edges of the
  gold, silver, copper and count boxes, the boxes are a bit wider with more space between each coin and
  the next box, and rows are a little further apart.

## 0.35.542

- **`/flow questshare on | off`** turns party quest sharing on and off. It was `/flow share`, which
  since 0.35.534 is the "share what Flow learns" answer and had quietly taken the command over.
- **`/flow chat stamps [short|off]`** (chat timestamps) works again; Flow Chat's `/flow chat live`
  had taken the whole command.
- Your answers to "share what Flow learns" and "share combat logs", and what's left for the
  uploader at each reload, are noted in the diagnostics.
- A self-test no longer prints "Flow let your deleted Restoration set go" in chat (it was about the
  test's own pretend set; your real one was never touched).
- Lint refuses a `/flow` command set in two files.

## 0.35.541

- **Flow Auctions: the price in gold, silver and copper boxes.** Each row's price is three number
  boxes now, no letters to type: change any of them and Tab to the next (gold, silver, copper, then
  how many; Shift-Tab goes back). Empty all three for Flow's price again. With only one of an item
  to post, the row shows just "Post 1".

## 0.35.540

- **Item tooltips say where an item comes from, and how many stack.** One line: who sells it and
  for how much ("Sold by Kaga Mistrunner (Thunder Bluff) for 10c, and 3 more vendors; stacks of
  20"), or what it drops from, what it's found in or what it comes out of. Vendors are the ones who
  sell to your faction, from Questie's data; the price is what Flow saw at the vendor (noted since
  0.35.535 at every vendor you open). Flow Settings, Loot and selling, turns it off.

## 0.35.539

- **Flow Auctions keeps what you type.** A changed count or price used to stick only when you
  pressed Enter; clicking a Post button or away threw it away, and a row could jump to another
  line once it did stick, so it all looked reset. Now it's kept on Enter, on a click away and on a
  Post button (Escape puts back what was there), it stays until you change it or empty the box,
  and the rows keep their order.
- **Post N and Post 1.** Each row has its price, then how many, then two buttons: "Post 3" posts the
  number in the box, "Post 1" posts one. Both at the price in the box.

## 0.35.538

- **Sharing your combat logs is asked on its own.** A combat log names everyone around you, so
  it's a separate answer: a box in the share question ("Also share your combat logs", unticked
  unless you tick it), or `/flow share logs on` / `off`. Only while you share the rest too. Flow
  Hub's uploader takes every player's and pet's name out of each line before anything leaves your
  PC. While it's on, Flow keeps the game's combat log file on at every login. Advanced combat
  logging (health, power and positions, for the healing and positioning reports) is suggested,
  not switched on for you: `/flow share logs advanced` turns it on.

## 0.35.537

- **Flow Auctions: your own count and price.** Each row has a box for how many and one for the
  price each (35s, 1g20s, 50c; a plain number is silver). Press Enter and that item's next post goes
  as you said: 1 of your 3 Rusted Chain Boots at 35s, the other two left in your bags. After it,
  Flow's price again. It's posted even where Flow wouldn't list it (under a vendor's price, under a
  resale's floor): your call. The row says what it gains or loses against a vendor.
- **Ctrl + drag on a list docked under Flow Auctions moves the whole window**, title and menu bar
  with it; it used to pull the list away from the bar.

## 0.35.536

- **What you share names the region in lower case** ("us", not the game's "US"), as
  TradeSkillMaster's public data does, so the two can be matched.

## 0.35.535

- **Flow records what vendors charge.** On this game a vendor's items are read with a newer call;
  the one Flow used isn't there, so no vendor price was ever recorded (buy steps for professions
  went by Flow's own estimates). Vendor prices are now noted at every vendor you open, and shared
  with the rest when you share.
- **`/flow exp vendor`: experiment candidates at an open vendor.** It lists what the vendor sells
  for a silver or less each where the auction house is either empty (nobody lists it: a market to
  set) or held far above its cost (a wall someone keeps, the Bent Spoon kind), the walls first.

## 0.35.534

- **What you share is now everything Flow Hub's design asks for**, in its standard shapes (the
  game's own IDs; a place as the map's number with x and y in percent; auction data as Blizzard's
  API and TradeSkillMaster name it): the NPCs and mailboxes Flow learned, what class trainers teach,
  where objectives with no known place were done, the auction house's prices at your last two whole
  reads (per item: the cheapest buyout, how many, in how many auctions), what each vendor sells and
  for how much, and your trades. Still no player names and no chat. Only while you've said yes.
- **`/flow places share` no longer wipes your answer to "share what Flow learns?"** Both live in
  the same saved block; each now sets and clears only its own part.

## 0.35.533

- **Share what Flow learns, if you want to.** Flow asks once (a small Flow Setup window, half a
  minute after login): share what it learns to make it better for every player? Say yes and each
  session's records (your quests and where they're done, trainers, flight paths, the route) are
  left in Flow's saved data at each reload or logout, with your character's name taken out and no
  chat, for the uploader on your PC (Flow Hub's `flowup`) to send. A WoW add-on can't send anything
  by itself. Say no and nothing is left. `/flow share on`, `/flow share off`, `/flow share reset` (a
  new random install ID), `/flow share` (where it stands).

## 0.35.532

- **Auction experiments.** `/flow exp start anchor | an anchor price makes a cheap offer sell`,
  then `/flow exp add anchor test <item>` and `/flow exp add anchor control <item>`. Every post of
  those items is kept with the experiment (from Flow Auctions or the game's own window), as an
  anchor (three times the item's cheapest post or more) or an offer, and Flow says what came of
  each: sold, and how many hours it took (from the game's "A buyer has been found"), back unsold,
  or still up, with what the sales brought after the cut. `/flow exp` shows the results.
- **Watching an item's listings.** An experiment's items, and any item you `/flow exp watch`, are
  read at each visit to the auction house: how many are listed at each price, in how many
  auctions, from how many sellers (a count, never a name), and what went between two reads ("1
  of 3 gone at 50s between 10:12 and 10:40").
- **Posts made in the game's own auction window are kept in the trade ledger too**, with the
  deposit estimated from your own posts.

## 0.35.531

- **Hide before eating, when it can work.** With an enemy in sight, out of a fight and not hidden
  yet, the self button suggests your hiding spell before the food or drink: Shadowmeld or Stealth.
  A druid's Prowl isn't suggested: it needs Cat Form, and Flow has seen eating take you out of Cat
  Form (Strider Stew), so you'd be visible as soon as you took a bite. Flow also checks the game:
  the first time you eat soon after hiding, whether you stayed hidden is kept, and a hide that
  broke isn't offered again. Flow Settings, Easy keys, turns it off; `/flow hideeat` says what's
  known.
- **The auto attack self-test no longer fails when you reload while prowling.** It read whether
  you were stealthed, where holding auto attack back is right.

## 0.35.530

- **Flow Trader only offers good bets.** It suggested a Bent Spoon (37c from a vendor) for 50s
  because someone had kept one listed at 2g for a week, so its "usual price" was 2g. Now a resale:
  - is never a grey thing, nor a plain one (other than trade goods and recipes) whose usual price
    is over 20 times what a vendor pays: that's an asking price nobody pays;
  - needs a price that held still over Flow's earlier reads (at most 4 times between the highest
    and lowest), so a market someone is playing (Rusted Chain Boots: 5g, 19s, 5g, 20s, 3g) is left
    alone;
  - gains at least 50s even when the first post comes back unsold (the house's cut and the deposit
    counted; the deposit is what your own posts cost, about a fifth of the vendor's price);
  - loses at most half that gain if it never sells and goes to a vendor after two lost deposits.
    A Deadly Throwing Axe bought at 20s that a vendor pays 15s for is a small risk; a spoon a
    vendor pays 37c for is all risk.

  A vendor flip needs at least 20s. `/flow trader min vendor <silver>` and `/flow trader min resale
  <silver>` change the two minimums. A resale's tooltip says what it gains if it sells on the
  second post and what it loses if it never sells.
- **Flow Prices shows your own trades.** Your buys (green), posts (grey) and sales (blue) of the
  item are marks on its chart (point at one for how many, the price each and when), and the stats
  give the average of the last 7 and 30 days beside the last price seen.
- **Alt + click in the auction house's own lists opens Flow Prices**, the Auctions tab included.
- **Tiger's Fury: no more level 1 and 2 class quests.** For a spell your trainer doesn't have, Flow
  now asks the game: if it's in your talent trees it's a talent (Flow Talents); if a class quest of
  yours is near the spell's level, that's named; otherwise Flow doesn't advise it at all. The
  guides for this game don't list Tiger's Fury anywhere, so it isn't advised now.

## 0.35.529

- **Flow Auctions never posts a Flow Trader buy under what it was bought to fetch.** Rusted Chain
  Boots bought at 11s 11c each went up at 10s, Round Bucklers at about 8s went up at 6s, a Bent
  Spoon bought at 50s went up at 49s: Flow Auctions asked a silver under the cheapest it had seen,
  and the cheapest it had seen were the very ones you'd just bought. Each Flow Trader buy now
  keeps the price it was bought to resell at, and Flow Auctions asks at least that, and never
  less than what it cost you once the house has its cut (whole silver). Its row says so.
- **Flow Trader's log says how many each auction it bought held**, to tell whether a buy of
  several auctions was counted right (6 Craftsman's Writs were kept as 209 bought).

## 0.35.528

- **A deleted gear set can come back, and its gear isn't sold meanwhile.** Flow now keeps a copy
  of each of your gear sets. When one is deleted, its pieces are kept (not sold, auctioned or
  banked away) and the bag tooltip says why; right-click a gear set icon, Deleted sets: Restore
  puts it back in the game under its old name and picture (Flow puts its pieces on, saves the
  set, and puts your own gear back on), Let it go forgets it. `/flow sets` lists the copies.
  A set deleted before this version can't be restored: Flow had no copy of it.
- **Flow Trader no longer opens a second window beside Flow Auctions.** Its deals are Flow
  Auctions' Buy view; the Summary now follows a read that finds deals (it said "no listing worth
  buying" while the other window showed 43).
- **Flow Trader's list is a table.** Each item is its link (point at it for the game's tooltip,
  then why Flow suggests it and what happens after you buy; Shift-click puts it in chat), with
  what you pay, what then happens (sell to a vendor, or the price Flow Auctions will post it at)
  and the gain, so nothing runs off the edge. A name the game hadn't loaded ("item 12286") is
  filled in as soon as it has. Filters: All, Vendor flips (a certain gain), Resale (a bet on the
  market), For your route.

## 0.35.527

- **`/flow trades` knows what a vendor pays for more of what you sold.** The game answers by name
  only for things it has seen lately, so 9 of 11 things sold showed "a vendor: not known" and were
  left out of the sum. Flow now asks by the item's number from Flow Auctions' record, which the
  game always answers.

## 0.35.526

- **The Warsong Saw Blades step is really gone now.** 0.35.525 asked the quest data which quests
  reward an item, but this game's Questie keeps no such list, so the arrow still stood on Pixel.
  Now, when everyone the data says "drops" a thing is the one who takes in another quest in your
  log (Pixel takes Satyr Horns), it's that quest's reward: the hand-in waits for it, and there's
  no step of its own. A mob never takes a quest in, so a real drop is never mistaken for one.

## 0.35.525

- **A quest item another quest hands over waits for that quest.** Warsong Supplies' Warsong Saw
  Blades come from Pixel for his own quest, Satyr Horns, but Questie files Pixel as the one who
  "drops" them, so the arrow stood on Pixel, who had nothing to give yet. When the quest data
  says another quest in your log rewards the item, there's no step at its giver: the hand-in
  waits for that quest, whose own steps are on your route.
- **What Flow Trader bought to resell goes back on the auction house.** Nothing told the bag
  marks a thing was bought to resell, so it was judged like loot, and the stricter rule for
  loot sent some of it to a vendor for a few copper. While you still hold some of a resale buy,
  it's marked for the auction house, saying what you paid (unless Flow Auctions gave up on it
  after it kept coming back unsold).
- **Flow Trader counts on the price Flow Auctions will really ask.** It reckoned a resale at the
  next seller's price; Flow Auctions asks a silver under, in whole silver, which for a thing
  worth a silver or two was most of the gain. Deals are now worked out at that price, with the
  house's cut your letters show.

## 0.35.524

- **`/flow trades` says whether the auction house beats a vendor.** It starts with what your
  sales paid after the house's cut, what a vendor would have paid for the same things, the
  deposits lost on auctions that came back unsold, and so what the auction house earned you
  over vendoring, item by item. Until now Flow didn't keep what a vendor pays, and an item's
  lost deposits were wiped at its next sale. Now every post Flow Auctions makes is kept with
  its deposit and the vendor's price, and every "Auction expired" or "Auction cancelled" letter
  with the deposit it lost. Sales before this version count with the game's vendor price.
- **The auction house's cut is read from your sale letters.** Flow reckoned with 5%; your
  letters show the house kept 15% of 13 sales of 14. Flow Auctions, the bag marks and Flow
  Trader now plan with the cut your letters show.
- **Flow Auctions only lists what beats a vendor.** Six things had been posted at a loss (Long
  Tail Feather, Medium Hide, Small Lustrous Pearl, Flask of Oil, Sharp Claw, Flint and Tinder):
  the price Flow saw beat the vendor, but not the silver under it Flow asked, after the real cut.
  Such things are now left for a vendor, and each row shows what it earns over one.

## 0.35.523

- **A flight path you're next to comes first.** At Shadowprey Village, Thalon's flight path was
  21st of 22 steps: Desolace wasn't one of your zones, and with "Finish the selected zones
  first" every step outside them waited behind seven zones of quests. A flight path never waits
  now: it's planned by distance with the rest. The same rule had cut Vhulgra at Splintertree
  Post, 35 yards from a turn-in on your route, as too far a detour from the end of it.
- **Zones: every zone, by continent.** The Flow Router's Zones list only had zones with quests
  within a few levels of you, so Desolace couldn't be picked at 27. "Every zone, by continent"
  lists every zone with quests you haven't done, whatever their levels, under Kalimdor and the
  Eastern Kingdoms. A zone you pick stays in the Zones list with its levels, and its quests come
  onto your route as you reach them (Flow menu, Quest levels). `/flow zones on desolace` works
  for any zone too.
- **The route check reads learned flight paths right.** Its export compared the flight master's
  name with the flight point's, so it listed Thunder Bluff and Sun Rock as paths still to learn.

## 0.35.522

- **Flow Whispers shows "Ann", not "Ann-".** The game gave no realm name on this client, so a
  name sent with an empty realm kept its dash. Nothing after the dash now means no realm.

## 0.35.521

- **With your fishing pole on, the self button fishes and the target button puts your weapon
  back.** The target button used to follow your target: weapon back with something targeted,
  fishing without. Now it's your weapon whatever you target, and the self button casts and reels
  in wherever your pole is on and you face the water (it equips the pole and the lure at a
  fishing step too). A fight that starts with the pole on still makes the self button your
  weapon back. Flow Settings, Easy keys, turns it the other way round.
- **Dungeon steps end in "(D)"**: a dungeon run's pickups and its entrance, and any step for a
  quest done inside a dungeon, in the Flow Tracker, the Flow Router and on the map.
- **The two buttons' sparks go round at different speeds**, so they drift apart instead of
  keeping step. The glint round their edges too.
- **Flow Whispers: your whispers survive a reload.** Every whisper you get or send (Battle.net
  ones too) is kept for that character, the newest 300. After a reload or a login the last few
  from the past day go back into the chat window that shows whispers, under a grey line, so you
  can see where a conversation left off or read the one that flashed as you reloaded.
  `/flow whispers` lists them all; Flow Settings, On your screen, turns the lines in chat off.

## 0.35.520

- **Threat on nameplates tops out at 100%.** Flow Meters were fixed in 0.35.486; the nameplates
  still showed the game's other figure, which reads 255% for whoever a mob is attacking. They
  now show the same scaled share as the meter: 100% when it's on you, never more.
- **No "Set hearthstone" in a city across the sea from your quests.** In Undercity with your
  home at Sun Rock Retreat and your quests in Stonetalon, Flow offered Undercity's inn: none
  of your steps could be measured from Undercity, so none counted for either inn, and "a city
  beats a village" won. A step on another continent from one inn now counts for the other.

## 0.35.519

- **The self button never shows the same thing twice.** When it suggested a bandage, the
  bandage was also still on Ctrl + Shift at the end of its row. Out of a fight, whatever the
  button itself shows now leaves its press, and the rest close up from the front: with a
  bandage on the button, Shift, Ctrl and Alt are Regrowth, Healing Touch and Rejuvenation,
  and Ctrl + Shift your potion. In a fight the presses are as they always are.

## 0.35.518

- **No more solid blue easy button.** The 90% health rule from 0.35.517 worked, but hid only
  the suggestion's picture: above 90% health the self button was left as a blue square with
  "Heavy Wool Bandage" under it and sparks round it. The whole suggestion now goes together:
  its picture, its coloured ground or edge, its name, its key, its sparks and its glint.

## 0.35.517

- **No healing suggestion above 90% health.** A bandage, food or heal Flow suggests is now
  only shown while you're at 90% health or less. Flow can't read your health on this game
  (it only guesses from how long you were hit), so it hands the game the rule and the game
  fades the picture itself. `/flow healthfade` says whether this game went along with it.
  Flow Settings, Your easy key.
- **The sparks and the glint on the two easy buttons run mirrored when docked.** The target
  button's go counterclockwise and the self button's clockwise, so they run side by side
  along the edge the buttons share and then part, one up and one down. Not docked, the self
  button's run half a lap behind, so the two never line up.

## 0.35.516

- **With your pole on, the target button fishes and only the self button says weapon back.**
  Both showed "weapon back" when the pole had gone on by hand at a spot you hadn't fished
  before: Flow only counted you as fishing at a fishing step or where you last cast. With
  fishing on the target button, a pole on now is fishing wherever you put it on, so the target
  button casts and reels in, and weapon back is the self button's alone.

## 0.35.515

- **"Weapon back" works when you put the pole on yourself.** Flow only knew which weapon to
  put back when it had taken it off, or when a weapon in your bags was an upgrade. With a
  fishing pole put on by hand it knew neither, so nothing was offered, in a fight or out. It
  now also asks your gear set for its main hand, and failing that takes the best weapon you
  carry.

## 0.35.514

- **The route no longer "walks" out of Thunder Bluff through the mesa.** With no way on foot
  known in or out of a city (you've only flown or hearthed there), the planner counted the
  straight line: 980 yards from the top of the bluff to a camp in Stonetalon. So it sent the
  route to Thunder Bluff for a trainer in the middle of Stonetalon's steps, and the whole
  route came out 23% longer than the shortest order. Such a walk now counts as a long way
  round, so the planner uses the flight, priced by its real time.

## 0.35.513

- **The self button goes back to your heal once your weapon is on.** A fight that starts with
  your fishing pole on leaves the self button as "weapon back". Flow can't change a button
  mid-fight, but the game can: Flow now hands it the rule beforehand, and the game sets the
  button back to your fight spell the moment the pole comes off. If this game doesn't run
  such rules the button simply stays "weapon back" for that fight; `/flow buffbutton why`
  says which.

## 0.35.512

- **A profession's book or trainer stays on the route.** A route takes the 30 nearest steps,
  and Expert First Aid's seller, 4,600 yards away, fell off the end as soon as a couple of
  nearer quests were picked up. A profession's next tier now keeps a place however far it is,
  the way class training does.
- **Fishing on the target button, your weapon on the self button.** With your fishing pole on,
  the target button casts your line and reels it in, and the self button puts your weapon
  back. If a fight starts with the pole still on, the self button stays "weapon back" for
  that fight: one press and you're armed, while the target key is already your attack. (With
  a self button that has its own key, the self button used to do all the fishing; Flow
  Settings, Your easy key, brings that back.)

## 0.35.511

- **One visit to a town.** The rule from 0.35.510 was too narrow for the route it was made
  for: Sun Rock Retreat's people stand up to 190 yards apart, and the same route went to
  Thunder Bluff twice (a trainer, then later the bank, the auction house and a hand-in). A
  hub is now 200 yards wide, and any step at a place the route has already been to is done
  on that visit when the whole trip is shorter, not only a hand-in.
- **Combo points hang under the real cast bar.** The diagnostics named where this game keeps
  it (the nameplate's cast bar container), so the points sit right under it while your target
  casts, in place of the estimated step down.

## 0.35.510

- **One trip to a quest hub.** On a long route, a quest could be handed in with a long walk
  back to a place the route had already been: three quests handed in at Sun Rock Retreat,
  then Boulderslide Ravine's objectives further on, and much later 2,178 yards back to hand
  that one in. Only the first 14 steps of a route were ordered with care. Now a hand-in at a
  spot the route has already visited is done on that visit, with its objectives before it,
  whenever that makes the whole trip shorter.

## 0.35.509

- **Flow's own arrow at the minimap's edge.** When your next step is off the minimap and the
  game draws no arrow of its own for it, Flow now draws an arrow in the route's colour,
  pointing the way, where the game's would be (it was a solid dot). And the ring of eight
  dots no longer shows round nothing: Flow put it there whenever the game's pin was Flow's,
  but the game draws its arrow only while it tracks that pin, not while a quest is picked on
  the map.

## 0.35.508

- **A quest item you pick up in the world says so.** A step such as "Cycle of Rebirth: 0/10
  Gaea Seed" listed its spots and nothing about how to get them. Where no mob drops the item,
  the step's details now say it isn't dropped: it lies in the world at those spots, to click
  (or which thing to click for it).
- **Hit counts in gear scores.** Flow weighed hit only where the game hands it over as a
  number. Gear that says it as a line ("Equip: Improves your chance to hit by 1%") counted
  for nothing, and was kept aside as "an effect Flow can't score". That line is now read:
  8 points a percent for damage, 4 for tanking, none for healing; spell hit is left out.

## 0.35.507

- **Combo points step below your target's cast bar.** They were meant to since 0.35.417, by
  finding the nameplate's cast bar by name, and on this game they still covered it. While your
  target casts, the points now hang under whatever second bar its nameplate shows, and
  failing that step down by a cast bar's height; they go back up when the cast ends, at once.
  `/flow combo` says what was found during a cast.

## 0.35.506

- **A trade ledger: did buying to resell pay?** Flow kept no record of what Flow Trader bought
  or what your auctions paid, so it couldn't be checked. Now it keeps every Flow Trader
  purchase, and reads the auction house's letters when your mailbox is open (it only reads
  them): each sale and what it paid after the house's cut. `/flow trades` sets them against
  each other item by item: bought, sold so far, still unsold, ahead or behind. It starts
  from this version; earlier trades aren't on record.

## 0.35.505

- **The self button has the sparks too.** The three sparks that run round the target button
  when its spell is ready now run round the self button while what it shows is worth pressing
  (not while it's faded). One setting for both: Flow Settings, Your easy key.

## 0.35.504

- **Flow's map buttons are where they belong.** The Flow Router button is back above the
  game's quest list button, as it was (0.35.503 moved it by mistake). The other two, the route
  on the map and flight masters, are in the map's top left corner: Flow continues the column
  of round buttons other add-ons put there, at their size and round like them. The zone card
  moved to the right of that column; it lay over those buttons.

## 0.35.503

- **How many zones show when zoomed out.** The Flow menu's Zones section has, under a rule:
  Next zone and its steps (the default), Next 3 zones, Next 5 zones, Next 10 zones, All zones.
  That is how many of the numbered zone marks the continent map draws.
- **The trail by what you point at is brighter.** Point at a zone's mark, or at a step's point
  on a zone's map, and the moving dots that come into it and the ones that leave it show
  stronger, so you see where you come from and go to.
- **A dark band behind the arrow's step name.** The yellow line under Flow's arrow has the
  same soft black band as the game's red messages. Flow Settings, On your screen.
- **Flow's world map buttons are in the bar above the map**, top right, a row of three small
  ones (flight masters, the route on the map, the Flow Router), instead of a stack at the
  bottom right.

## 0.35.502

- Flow Router: the line under the rows that says which rows you see is one short line now; on
  two lines it ran into the last row.

## 0.35.501

- **The route from far out.** On a continent's map (or the world's) the route is now one
  numbered mark for each zone, in the order you visit them ("1 Stonetalon Mountains: 12
  steps"), joined by lines, in place of every step's own point and patch. Point at a mark for
  its steps; a zone you come back to later gets a second mark. A zone's own map shows every
  step as before, and pointing at a step in the Flow Router still shows that step alone.
  Flow Settings, Finding your way: "World map: one mark a zone when zoomed out".

## 0.35.500

- **The Flow Router lists every step.** It showed the next ten or so and stopped. Every step
  of the route is in the list now, then the ones held back, overseas or hidden; turn the mouse
  wheel over the list to move through them. A line under the rows says which rows you see and
  how many are steps.
- Flow Dungeon Map: a dungeon the game knows but has no picture of says so again (0.35.498
  changed those words by mistake).

## 0.35.499

- **The zeppelin and boat steps are where the tower and dock are.** Their places were read a
  hundred times too large, so the crossing step had no dot on the world map, "Go here next" on
  it pointed somewhere else, and which zeppelin it named was chance ("Zeppelin to Grom'gol"
  for steps by Undercity). They are on the map now, and the crossing that lands nearest your
  steps is the one named.

## 0.35.498

- **A dungeon's map, drawn as you walk it.** The game has no picture of most dungeons, and an
  add-on can't copy the minimap. So Flow now keeps every spot you walk through inside a dungeon
  and Flow Dungeon Map draws them: the corridors you've been down, more each run, kept for all
  your characters, with you and the bosses you beat marked. It needs the game to say where you
  are in there; where it doesn't, the window says so. `/flow dungeonmap forget <name>` starts
  a dungeon's picture again.

## 0.35.497

- **The crossing is chosen for the steps on your route.** With a dungeon's quests round
  Undercity on a custom route, the route said "Zeppelin to Grom'gol": the crossing went by
  whichever step lay nearest any landing, and counted steps that weren't on the route. Steps
  on your route decide now; held steps and steps off a custom route only count for a
  continent your route has nothing on.

## 0.35.496

- **A dungeon "With my questing" is part of the normal plan.** Its quest pickups and its
  entrance used to come ahead of everything else on your route. They are now ordered like any
  other step, by Shortest or Most XP, and aren't held behind your ticked zones. To do a
  dungeon first and only, use the custom route.
- **"Clear custom route, add this dungeon"** (it was "Only this dungeon") now really is one
  dungeon: other dungeons you ticked stay ticked but stay off the custom route, and come back
  when you return to Shortest or Most XP. "Add this dungeon to custom route" adds one beside
  what's there and clears nothing.

## 0.35.495

- **A profession's next tier is on the route again.** Expert First Aid (a book, sold in a zone
  you hadn't ticked) waited behind every quest of your ticked zones and never showed. A
  profession's trainer or book no longer waits for "your zones first".
- **A recipe sold only across the sea has a seller.** "Flow doesn't know who sells Recipe:
  Curiously Tasty Omelet": it did, on the other continent. The step now leads there by a crossing.
- **Dungeons say where they are.** Each dungeon's row names the zone its entrance is in
  ("Blackfathom Deeps, Ashenvale 22-30"). Under a rule at the end of the Dungeons list: Flow
  Dungeon Map and Suggest dungeons.
- **Shareable dungeon quests.** In a dungeon's menu, a quest a group member can share with you
  is marked "share", and its hover says whether it can be shared or has to be fetched.
- **Flow menu.** "Your waypoint" is now "Waypoint", and says what a waypoint does (the arrow
  goes there first, your route isn't changed). Route includes has "Follow paths I've walked".

## 0.35.494

- **The arrow no longer walks you to the inn and then straight over the mountains.** Flow
  learns the ways out of a city from where you cross on foot. A hearthstone landing at the
  Thunder Bluff inn had been learned as a way "between Thunder Bluff and the Barrens", so a
  step in Stonetalon led to the inn and then in a straight line. A city now only opens into
  its own zone, a way learned otherwise is forgotten, and nothing is learned in the first
  seconds after a jump. With no way known on foot, the arrow goes by the flight master.
- **Flow Dungeon Map lists every dungeon.** Its new Dungeons button opens the list, and
  `/flow dungeonmap` opens that list when you're not in a dungeon and none is on your route.
- **Tab completes /flow commands.** Type `/flow dun` and press Tab: one command that fits is
  written out, several are completed as far as they agree and listed in chat.

## 0.35.493

- **A finished dungeon still opens.** A dungeon with every quest done was one greyed line
  ("all done, 6 quests") or not listed at all. Now each is a row under Finished in the menu's
  Lower level and finished dungeons, and opens the same menu as any dungeon: every quest with
  its state, Straight to the entrance, its map. Wailing Caverns was missing because its quests
  reach within 5 levels of you, so it wasn't a lower level dungeon; finished dungeons of any
  level are listed there now.

## 0.35.492

- **Lower level dungeons.** The Dungeons list in the Flow menu only had dungeons with a quest
  within 5 levels of you. Its last row, Lower level dungeons, now opens the older ones that
  still have a quest for you; each opens the same menu as any dungeon (its quests, onto your
  route, its map). Dungeons you've finished are named there too. A lower level dungeon with one
  of its quests in your log is in the Dungeons list itself, and now counts all its quests.

## 0.35.491

- **When Questie isn't loaded, Flow says what the game says about it.** The greyed line under
  Dungeons and Zones in the Flow menu now gives the reason: Questie is switched off for this
  character, the game calls it out of date, it isn't installed, or it is missing an add-on it
  needs. `/flow menusections` prints the game's word on Questie and QuestieDB.
## 0.35.490

- **Caster gear is no longer kept as "an effect Flow can't score".** A line such as "Equip:
  Increases damage and healing done by magical spells by up to 4" is the item's spell power,
  which the score already counts, but Flow kept every such piece for you to judge. Those now
  go by the usual rules: sold when they're no better for a spec you keep. A real effect (a
  chance on hit, a Use, a reduced mana cost) is still kept for you to judge.
- **Dungeons and Zones never just vanish from the Flow menu.** With nothing to list, the
  section stays and a greyed line says why (Questie's quest data isn't there, or it is still
  being read). `/flow menusections` says what each section found.
## 0.35.489

- **Two staffs no longer take turns as "an upgrade".** With a spec's gear set on, putting on a
  fishing pole saved the set with the pole in it. From then on every staff in your bags was
  an upgrade over the set, so the target button said to equip one, then the other, for ever.
  A set is now only saved with what you put on when that isn't worse for the spec than the
  set's own piece, and never with a fishing pole.
- **Flow Banker tidies up once, at the end.** After Move items (and after Withdraw), when
  everything has moved, the game's Clean Up runs on the bank and then on your bags. It used
  to run after the first half of Move items, while the second half was still moving, and not
  at all after taking things out. The Auto-cleanup tick in the Flow Banker's title turns it off.
- **The batch bar under the cast bar is as wide as its words.** "Making Crispy Lizard Tail
  5/26 (about 1 min 1 s)" ran out of both ends of it.
- **A gold square in the Flow Router marks the quest you selected on the game's map.** It
  goes round that quest's ^ (or its (o) when it's already your next step). Flow only shows
  it: click the ^ to make it Flow's next step too.
- **The moving dots on the map change colour with the route.** Switching between Shortest,
  Most XP and a Custom route left some dots (often the ones to your next step) in the old
  colour, and a flight's line and its two flight masters too.
- **The three Flow buttons by the map look alike.** On: the border, the picture and a tint
  behind it in the route's colour (blue for Shortest, purple for Most XP, orange for a Custom
  route). Off: a grey border and a grey picture. The red slash on the route button is gone.
## 0.35.488

- **Sparks run round the target button when its spell is ready.** Three small sparks chase
  each other round the edge of the button, like a fuse, while what it shows can be pressed
  now: not greyed out for mana, rage or energy, and your target in range. Out of range the
  red flash shows instead. Flow Settings, Your easy key: "Sparks round the target button
  when its spell is ready".
- **The "waiting for energy" bar drains to the right.** The thin bar across the top of an
  icon (yellow for energy, blue for mana, red for rage) still starts full and is gone when
  you can cast, but the colour now drains away toward the right; it used to shrink toward
  the left.
## 0.35.487

- **Out of range is a red flash of its own on the target button.** The button already went
  red when your target was too far, but only as a tint of the picture: it lost to the grey
  of "not enough mana or energy yet" and sat under the cooldown's dark sweep, so you found
  out you were too far only once everything else was ready. Now a red wash and a red edge
  pulse over the button, on top of any cooldown or greying, for as long as the target is
  out of the spell's range: start moving in while the rest counts down. Flow Settings,
  Your easy key: "Out of range: a red flash on the target button".
## 0.35.486

- **Flow Meters: threat tops out at 100%.** On your own it read 255%. The game gives two
  threat percentages; Flow showed the one that runs past 100 and reads 255 for whoever the
  mob is on. It now shows the scaled one, where 100% is the point a mob turns on you:
  100% for whoever it's attacking, and never more.
- **Flow Meters: no "Group" row when you're on your own.** It only repeated your own figure.
  It comes back as soon as someone else is counted.
## 0.35.485

- **"Next step only" and "All steps in this area" are one choice: "Next step and its area".**
  Since steps in the same area became a group, your next step already showed with the rest
  of its group on the map, the Flow Tracker and the Flow Router, so the two choices looked
  nearly alike. The menu (Steps) and Flow Settings now have the one. What the old area
  choice did differently: it also showed any step within 150 yards of you or of your next
  step, even one the route does much later (a hand-in for after another trip, a vendor, a
  trainer). That view is still there as `/flow nav steps area`. A character that had the
  area choice ticked moves to the one choice.
## 0.35.484

- **Food and drink too weak for your level aren't kept.** Six stacks of Strider Stew (58
  health over 18 seconds) were marked keep at level 25, next to Moist Cornbread at 530:
  the old rule only let a weaker food go once you carried ten of a better one. Now a food
  or drink is sold when it was made for someone 20 or more levels below you, or when it
  restores a quarter or less of the best one you carry. The reason says which ("food for
  level 5, too weak at 25 (restores 58 health)"). Food a recipe of yours still uses stays,
  and so does a hunter's food (a pet eats it). Your own choice for an item still
  wins over this (Overrides, in Flow Seller and Flow Banker).
## 0.35.483

- **Cooking shows the cooking icon, and skinning your skinning knife.** The icon on the arrow
  at a crafting step and on the target button (open the profession, make the batch, skin a
  corpse, gather, fish) was whatever the game gives for the profession's spell, which showed
  as a gem. Flow now uses its own icon for each profession, the one already on your bag
  items: food for Cooking, a pelt for Skinning, and so on. Skinning a corpse shows your
  Skinning Knife when you carry one.
## 0.35.482

- **A step you pick stays on your custom route, whatever kind it is.** Picking the First Aid
  book ("Go here next") showed it for a moment and then it vanished from the list:
  Professions is unticked on a custom route, and that tick cut the very step the custom
  route was made of. A step you picked yourself is now never cut by a Route includes tick.
- **A custom route that waits says why.** When the step you picked can't be done yet, the
  chat line names the reason ("... costs 1g and you have 37s") and says the pick is kept:
  it comes onto the route when it can be done, and your usual route shows until then.
- **Crafting materials: no auction house trip for what a vendor sells for the same or less.**
  Where the auction house is cheaper (Shiny Red Apple was about 7c there against 25c at a
  vendor), the step's details now say what the vendor asks.
## 0.35.481

- **Flow Dungeon Map (new).** `/flow dungeonmap` opens a window with the game's own map of the
  dungeon you're in, or of the run on your route when you're outside; `/flow dungeonmap <name>`
  shows any other. Each floor has a button, the bosses the game places on a floor are skulls
  (point at one for its name) and are listed under the map, and a gold mark is you when the
  game says where you are in there. A dungeon's menu (the arrow's menu, Dungeons) has it too,
  and walking into a dungeon the game has a map of says so once in chat.
  What the game doesn't give, the window says in words: no picture for that dungeon, no
  bosses placed, no position inside. Flow notes what it finds each time you walk into a
  dungeon (`/flow dungeonmap print`), since that differs from dungeon to dungeon.
## 0.35.480

- **The arrow snaps to the middle of the screen while you drag it.** The alignment lines were
  only ever for the target button and the self button, and those settle when you let go. The
  arrow now goes further: Ctrl + drag it and, within a few pixels of the middle of the screen
  (side to side or up and down) or the middle of one of Flow's buttons, it jumps onto the
  line and stays there until you pull it away. A line across the screen shows what it's on.
  Flow Settings, On your screen: "Alignment lines while you move Flow's buttons or arrow".
- **Suggested WoW settings is a table.** Each row has its tick and name, then what Flow
  suggests, how it's set now, and a green tick when the two match or "differs" when they
  don't (which may be how you want it). Beside "Use Flow's suggestions" it says what the
  button would change before you click, and the button is greyed out when nothing would.
## 0.35.479

- **A finished quest handed in across the sea gets its zeppelin step, even with its things in
  the bank.** The Power to Destroy... is handed in at the Undercity, and Flow Banker keeps
  its two books in the bank until you cross. With the books out of your bags the game calls
  the quest unfinished, and Flow dropped the hand-in from the route ("waits for an objective
  Flow can't place"), so nothing of the quest waited across the sea and no crossing was
  planned for it. A thing parked in your bank now counts as a thing you have: the hand-in
  stays planned over there, the route gets "Zeppelin to Undercity", and when you land the
  step to take the books out of the bank comes before the hand-in.
## 0.35.478

- **Druid: Mark of the Wild and Thorns are asked for from Cat or Bear Form too.** They
  were only suggested with no form on, so a druid who travels and fights as a cat ran
  without them. Out of a fight, with nothing targeted to fight and not prowling, they're
  now suggested in Cat and Bear Form as well. Casting one takes you out of the form, as a
  heal does. With an enemy targeted the pull comes first; Travel and Aquatic Form are
  left alone.
- **No "Enter Ragefire Chasm" for a quest that only needs handing in.** The Power to
  Destroy... is finished, and is handed in at the Undercity. Flow Banker had parked its
  two books in the bank for that, the game then called the quest unfinished again (the
  books weren't in your bags), and the dungeon run took that for work to do inside. A
  quest whose things are parked in your bank now counts as finished for its dungeon.
## 0.35.477

- **The arrow's text at the top edge of the screen.** The text goes above the arrow when
  the arrow is in the top half of the screen, unless there's no room above it: with the
  arrow right at the top edge the text would run off the screen, so it goes below. That
  was the case here, and below it was sorted by length, the white distance line first.
  Now, at the top edge, it keeps its reading order: the step's name (yellow) right under
  the arrow, the distance (white) under that, then any other line. Drag the arrow down a
  little (Ctrl-drag) and the text goes above it: name, distance, arrow.
- **One line each in the top half.** There the name and the distance are one line each; a
  long distance line is cut short with "..." (in the bottom half it is wrapped, as
  before).
- **It says why.** The log has a line when the text's side changes, with the reason: the
  bottom half, a lock in Flow Settings, or no room above and by how much.
- **Flow's marks on Flow Banker's grids.** The Bank view and the Deposit view draw each
  thing as a slot; those slots now carry what your bag and bank slots do: what Flow does
  with it (vendor, auction house, to the bank), the icons of the professions it's for,
  and the spec arrows on gear. The Summary stays a plain list.
## 0.35.476

- **Several dungeons on your route at once.** Flow had room for one dungeon run: putting a
  second on your route took the first one off, on "With my questing" and in a custom
  route alike. Now any number can be on:
  - **With my questing** on one dungeon no longer turns another off. Each one's quests to
    pick up go on your route with everything else, in whatever order your route is in
    (Shortest, Most XP), and each has its own entrance step. A quest two of them count
    is picked up once.
  - **Off my route** takes that one dungeon off; the others stay.
  - **Add to my custom route** adds a dungeon's quests beside whatever is in the custom
    route already, another dungeon's included. **Only this dungeon** still clears the
    custom route first and puts just that dungeon in it.
  - In the Flow menu's Dungeons list every dungeon on your route has a tick (it was a
    single dot). "Clear all N dungeon runs" takes them all off.
- **The entrance waits for the outside work, and says when you're ready.** "Enter
  Wailing Caverns" comes after that dungeon's own pickups, as before; with none left its
  step now says "Everything for it is picked up: you're ready to go in", and with other
  dungeons on your route that you can go in now or get their quests first.
- Not changed: a click on a dungeon in the list still opens its menu (the three choices
  and its quests); it doesn't tick it directly as a zone's row does.
## 0.35.475

- **A material is kept for the profession its recipe belongs to.** Silk Cloth read "for
  First Aid: Heavy Silk Bandage; for Cooking: Heavy Silk Bandage". When Flow read First
  Aid's window it asked the game for "the base profession" to file the recipes under, and
  on this game that answered Cooking (or nothing) with First Aid's window open. So First
  Aid's recipes were also on record as Cooking's. Three changes:
  - the window's name is now asked the way Flow's recipe list asks it, which has always
    filed recipes rightly;
  - a recipe in one of Flow's levelling guides counts only for that guide's profession
    (Heavy Silk Bandage is First Aid's), so the wrong records are ignored at once, also
    for recipes you haven't learned;
  - the next time you open a profession's window, its recipes are taken off any other
    profession's record.
## 0.35.474

- **Flow Crafting Plan: what to buy, and what it costs.** Under the steps the window now
  lists what the next step of each profession is short of, added up across professions
  (a herb Cooking and First Aid both want is bought once, for both), with what it costs
  at the price Flow last saw at an auction house:
  - **On your route**: it fits in a fifth of your gold, cheapest first;
  - **Not yet**: it would take more than that;
  - **No price**: Flow hasn't seen one at an auction house yet.
- **Buying it is a step on your route.** For each "On your route" line: "Buy 16
  Peacebloom at the auction house (about 3s 20c)", at an auctioneer that's always there,
  when one is roughly on your way. Flow Auctions' Buy view has a button for it. Its tick
  is Professions under Route includes: with that off there are no profession steps at
  all. The steps Flow already had for a material (kill for it, buy it from a vendor)
  stay: either will do, and what you buy they no longer ask for.
- Not in this: choosing the cheapest recipe at today's prices, or weighing a kill's time
  against a price. The steps are still the levelling guide's own path.
## 0.35.473

- **Move items now takes part of a stack out of the bank.** Flow Banker's Summary listed
  four things to come out (10 Briarthorn, 13 Light Leather, 10 Raw Brilliant Smallfish, 2
  Silverleaf) and Move items did nothing. Each was one stack a little bigger than what
  was to come out (11 Briarthorn in the bank, 10 to take, 1 to keep), and Flow only moved
  whole stacks: none fitted, so nothing moved. Now whole stacks come out first and the
  rest is split off a stack into an empty bag slot. (Splitting a stack out of the bank
  hasn't been tried in the game yet.)
- **An item shows the icon of every profession it's for.** Peacebloom is for Cooking,
  First Aid and Herbalism and showed only one of their icons, whichever came first. The
  top right corner of a slot now shows up to three, a little smaller, side by side and
  always in the same order. A thing for one profession looks as it did.
## 0.35.472

- **Flow Auctions: one title, not two.** On the Sell and Buy views the list under the bar
  had its own title bar and close button ("Flow Auctions" a second time, "Flow Trader").
  Docked under the bar it now has neither: the bar is its title, and it sits right under
  the Summary / Sell / Buy row, as wide as the bar. Opened by itself (`/flow auctions
  show`, `/flow trader show`) a list is still a whole window with its own title.
## 0.35.471

- **What's marked for the auction house is now offered there.** At the auctioneer Flow
  listed 3 things while your bags held 18 slots of Light Leather and more, all marked
  "auction house". Flow marks every material you don't need for the auction house,
  whatever it's worth, but its list of what to post left out anything it had seen under a
  silver each (Light Leather 33c, Medium Leather 90c, Silverleaf 19c), on the belief that
  the game takes whole-silver prices only. Now:
  - such a thing is listed too, at 5% under what Flow saw, in copper;
  - the first time one is posted Flow looks at your bags a moment later: gone means the
    game takes copper prices, and that's settled; still there (or an error) means it
    doesn't;
  - if it doesn't, those things are no longer listed, don't count towards a trip to the
    auction house, and are marked for a vendor instead, with the reason in the tooltip.
    So the mark, the tooltip and the list always agree.
## 0.35.470

- **One Flow tab on the auction house.** "Flow Auctions" and "Flow Trader" were two tabs
  side by side, each with its own window. Now there is one, **Flow Auctions**, with a coin
  on it. It opens a bar with three views, as Flow Banker has:
  - **Summary** (it opens here): what there is to sell and what it would bring, what's
    worth buying, and what your route needs from the auction house. **Post next** lists
    the next thing from your bags at each click, the dearest first.
  - **Sell**: the list of what Flow would post, a button for each (it was Flow Auctions).
  - **Buy**: listings worth buying, a button for each (it was Flow Trader).

  "All in one go" is one button pressed a few times: the game takes a posting only from a
  click of yours, one auction a click. Nothing on the Summary spends your gold; buying
  stays a click per purchase on the Buy view.
## 0.35.469

- **The route takes you to an auction house when your bags hold things to list.** With 38
  of 68 bag slots marked for the auction house and one slot free, the route went on to
  quests: Flow had a step for a vendor when your bags fill, and none for an auctioneer.
  Now: with your bags full (one slot free or none) and anything to list, "Bags full:
  Auction house: list 38 stack(s)" is a real step, planned even with a detour. With six
  stacks or more, or a few and nearly full bags, it's on the route when an auction house
  is roughly on your way. It goes to an auctioneer that's always there (not the
  Crossroads' one, which takes turns with the bank). Its tick is "Repair, selling,
  hearthstone" under Route includes.
- Flow Seller's three buttons at the bottom have a little more room between them.
## 0.35.468

- **A vendor's shop opens as soon as you talk to them.** Some vendors greet you with a
  list of things to say, one of them their shop ("I would like to buy from you"). Flow
  now picks that line, so the shop and the Flow Seller open at once. **Hold Ctrl (or
  Shift) as you click the vendor and Flow leaves the list alone**, as it does for quests.
  It also leaves it alone when the vendor has a quest for you, or the list offers
  something else you may have come for: making the inn your home, a trainer, a flight,
  the bank, the auction house. Off: "Open a vendor's shop as soon as you talk to them"
  (Flow Settings, Loot and selling) or `/flow vendortalk off`.
- **Destroying a grey item for room is now off unless you turn it on**, and guarded
  further. It was on for everyone since 0.35.429. To have it: tick "Offer to destroy a
  grey item when your bags are full at a corpse" (Flow Settings, Loot and selling) or
  type `/flow lootroom on`. When it's on:
  - two clicks: the first names the stack and arms the button for 5 seconds, the second
    destroys it;
  - only a grey item, never a quest item, never one you told Flow to keep or bought back
    from a vendor, never a stack a vendor pays more than 25 silver for;
  - at the second click the slot is read again: it must still hold that item, still grey.
- The Flow Seller tab now writes to the log where it stands at each vendor (showing, your
  bags shut, its bag window not found...), so a tab that doesn't show can be explained.
## 0.35.467

- **Nothing comes out of the bank to be sold without room for it.** With one bag slot free
  the route said "Bank: take 4 thing(s) out to sell": nearly full bags made any bank step
  worth it, also one that only takes things out. Now what comes out to be sold leaves two
  bag slots free, and with no room there is nothing to take out and no step for it. What
  a step or a quest needs out of the bank still comes first and may fill your bags.
- **What's for the auction house comes out only where there is one.** Materials over what
  your professions need are for the auction house. They now leave the bank only at a bank
  with an auctioneer within 500 yards (Thunder Bluff, Orgrimmar): at any other bank they
  stay in, aren't listed by Flow Banker and make no step.
- **A banker and an auctioneer on the same spot take turns.** At the Crossroads the
  Uninspected Shipment (the bank) and the auctioneer stand in the same place, one at a
  time. When Flow has met both within 30 yards of each other it counts on neither: a bank
  step goes to a banker that's always there when you know one on your continent, and that
  auctioneer doesn't make the bank beside it one "with an auction house". Flow can't see
  which of the two is there right now.
## 0.35.466

- **Flow Seller has a tab on your bags.** At a vendor a "Flow Seller" tab stands on your
  bags, a row above Flow Banker's. Click it and the whole Flow Seller opens; click it
  again, or the title bar, and it collapses back to the tab (it was a title bar beside the
  vendor's window). With nothing to sell it starts as just the tab. If your bags are shut
  there is no tab to click, so the title bar stays as before.
- **Icons on the tabs.** Flow Banker's and Flow Seller's tabs show their icon, the same as
  on their windows.
- **Overrides, from Flow Seller.** A new button in Flow Seller opens the list of
  everything you've told Flow to sell or to keep, and what you bought back from a vendor
  (Flow never sells that again). Click a line there to flip it; right-click to let Flow
  decide again. It's Flow Banker's Withdraw, Overrides: one list, now reachable from both.
- **A spare bag goes to the auction house when that pays.** A bag smaller than every bag
  you wear was always vendored. One you can still trade now goes by the price Flow has
  seen at the auction house, like other things: a Red Woolen Bag at 20 silver there
  against 7 at the vendor is marked for the auction house. With no price seen, or a
  soulbound bag: the vendor, as before.
## 0.35.465

- **Flow Banker keeps up with what you do.** Its lists were drawn when the window opened,
  when you clicked in it and after Flow's own moves; crafting bandages at the bank, or
  moving a thing by hand, changed nothing on it. Now any change to your bags, your bank or
  a profession's skill is followed a moment later: the bank is read again, and Flow
  Banker, Flow Crafting Plan and the marks on your bag and bank slots are drawn again.
  One refresh answers a burst of changes, so a batch of crafts doesn't redraw it thirty
  times.
- A move inside a bank bag is now seen at once. Flow's picture of the bank was only
  updated for the main bank's slots, so things moved in or out of a bank bag could be
  miscounted until the bank was opened again.
## 0.35.464

- **Flow's marks on the items in your bank.** The bank's own slots now carry what your bag
  slots do: top left what Flow does with the thing (the gold coin for a vendor, the
  auctioneer's mark, DE), top right what it is (a quest item's !, a profession's icon),
  the border in the item's quality colour, and at the bottom the spec icons with their
  arrows (better, worse or the same as each spec's gear). A material that is over what
  your professions need shows the auction house mark, as Flow Banker would take it out.
  The "goes to the bank" mark isn't shown there: it's in the bank already.
- **Flow's line in the tooltip of a thing in your bank.** "Flow: Keep: for Skinning: Field
  Guide", or "Auction house: more than your professions need". It was only there for
  things in your bags.
- The bank's window differs between game versions, so Flow looks for its slots two ways;
  `/flow bags` says how many it found and how.
## 0.35.463

- **A long fight has its own order.** Flow tells a long fight from the target before the
  pull: a boss, an elite, or (new) a **tough mob**, one three or more levels above you or
  with a skull for a level. For those a cat's order changes at 4 combo points: **Rip
  first** when it isn't on the target (a bleed is worth more the longer the fight lasts),
  then Ferocious Bite with the points after that. Against a normal mob nothing changes:
  Shred from stealth, Faerie Fire, Rake, Claw to 4, Ferocious Bite.
- "Tough mob" is a kind of fight of its own, beside Boss, Several enemies, Elite and
  Normal mob: `/flow rot why` names it, and what Flow learns about your fights is kept
  apart for it. Other classes use their usual order for it until they're given one.
## 0.35.462

- **Prowling, the key no longer turns auto attack on.** With an enemy targeted and no
  fight yet, the first press of the key starts your auto attack ("Start attacking: your
  opener with the next press"). That step didn't know about stealth: prowling up to a mob
  it showed Attack first and Shred next, and with auto attack on you swing the moment
  you're in reach, which ends stealth before the opener. While you're stealthed (a
  prowling druid, a rogue) that step is skipped: the key is your opener from the start.
- **Cat Form: Faerie Fire after the opener.** The order is now: Shred from stealth, Faerie
  Fire (its armour down), Rake, Claw to 4 combo points, Ferocious Bite. Faerie Fire is
  advised in a fight when it isn't on the target and the game will cast it in Cat Form,
  and it has a press: **Alt + key** in Cat Form (that press held Prowl, which is no use in
  a fight).
## 0.35.461

- **`/flow report`: a problem report you can copy out of the game.** It opens the copy
  window with a short text: Flow's version, the game's build, your class, level and
  faction, the result of Flow's checks on itself, and the self-tests that failed this
  session (type `/flow test` first for those). There's a line to write what you saw.
  **Nothing is sent anywhere**: an add-on can't, and Flow doesn't. If you want it looked
  at, paste it into a new issue on Flow's GitHub page (the address is at the bottom).
  Your character's name and realm are never in it; a name that slips into a line is
  replaced with "(name)".
- **Flow's checks on itself.** Rules that must always hold for your character as it
  stands, checked when you ask for a report. The first two: no step takes out of the bank
  what Flow Banker holds for a quest across the sea, and nothing is both taken out and
  put away. More will be added as conflicts between two parts of Flow are found.
## 0.35.460

- **The route no longer sends you to the bank for what Flow Banker is holding there.** The
  arrow said "The Power to Destroy...: take 1 Spells of Shadow and 1 Incantations from the
  Nether out of your bank", and at the bank Flow Banker listed the same two books to put
  away. Both were Flow: the quest is handed in at Undercity, so Flow Banker parks its books
  until you're on that continent; the route saw the books in the bank and made a step to
  fetch them. That step is no longer made for a thing parked for a quest across the sea. It
  appears when you're on the quest's continent.
- **What a step takes out of the bank is never put away.** Whatever else Flow thinks of a
  thing, while a step on your route asks for it out of the bank, Flow Banker leaves it with
  you.
- **Flow checks itself for this.** `/flow banker` (and the diagnostics) has a line "a step
  takes out what's parked for a quest across the sea (must be none)", and a self-test fails
  when the route and the Banker pull opposite ways for your character as it stands.
- To carry a parked quest item yourself anyway: click it in Flow Banker's Deposit view.
## 0.35.459

- **The arrow's text above it: the step's name on top.** With the arrow in the top half of
  your screen its text goes above it, as before, but in a fixed order now: the step's name
  (yellow) at the very top, the distance line (white) under it, next to the arrow. They
  were sorted by length, so a long distance line could end up on top. Any other line (the
  profession arrow's, the party and dungeon lines) goes below the arrow. In the bottom
  half of the screen nothing changes: everything below the arrow.
- **Lock the side.** Flow Settings, On your screen: "The arrow's text always above it" and
  "The arrow's text always below it". With both off it goes by where the arrow is.
- With the arrow right at the top edge there is no room above it, so the text still goes
  below (it would run off the screen). Drag the arrow down a little, or lock it above.
## 0.35.458

- **Flow Crafting Plan.** A new window (the "Crafting plan" button in Flow Professions, or
  `/flow craftplan`) lists your crafting professions in the order to work on them: one
  whose next step you can make now comes first. Each is shown from your skill to where it
  should be at your level, step by step ("50 to 100: 50 x Strider Stew"), set against what
  you've saved in your bags and your bank:
  - **Ready**: you have everything for the step, and it says what it takes;
  - **12 ready**: you can make that many now, and it says what the rest is short of;
  - **Short**: what's missing;
  - **Learn first**: a recipe you don't know yet.

  What these steps and the rest of each guide don't need is sold as you go (0.35.457), so
  the bank empties as the plan is worked through. It goes by the recipes' colours as they
  were when you last opened that profession's window.
- A levelling step that is only for the other faction no longer keeps its materials for
  you (bear meat for the Alliance's Smoked Bear Meat, on a Horde character).
## 0.35.457

- **A material is kept only as far as your professions need it; the rest is sold.** Flow
  kept every one of a material a profession of yours could use: 356 Light Leather "for
  Skinning: Camp Chair", a recipe that takes 3. Now a material has an amount where Flow can
  work one out:
  - a levelling guide's steps: the skill points still ahead of you on each step that takes
    it, times what a craft takes, and a quarter more (yellow recipes miss);
  - a recipe you know that gives no skill any more and makes a thing of its own: one
    craft's worth;
  - Skinning and Herbalism, which level by gathering: one craft's worth of an extra you
    know (the Camp Chair), a stack for one you haven't learned (the Field Guide).

  What's over the amount goes to the auction house like any material you don't use. In
  your bags the slots over it say so ("more than your professions need (3 kept, ...)");
  in your bank, Flow Banker's Withdraw and Summary list what's over, and the amount stays
  in the bank. Where Flow can't tell (kept by kind of material only, a recipe that still
  gives skill and isn't on the guide, a recipe that makes another material such as a bar,
  a skill the game isn't reporting) all of it is kept, as before.
- **A material is no longer kept for the wrong profession.** Flow's list of what recipes
  use had some filed under the wrong profession ("Linen Cloth: for Cooking: Heavy Linen
  Bandage"). A use only counts for the profession whose window has that recipe.
- **Flow Improvements: what you can craft for skill now.** When what you've saved (bags
  and bank) makes at least 3 points of a recipe you know, a line says so: "Cooking: you
  have the materials for about 12 point(s) now (50 to about 62): make 12 x ...". It goes
  by the recipes' colours as they were when you last opened that profession's window.
- **Flow Banker: "Do both" is "Move items".**
## 0.35.456

- **Flow Banker opens on a Summary.** A new first view lists everything that will move at
  the bank: what goes in, then what comes out. Point at a line to see why; click it to go
  to Deposit or Withdraw, where you can change it. **Do both** is on the Summary now (it
  was on Deposit and Withdraw): one click moves all of it.
- **Do both when there's no room on either side.** It still starts on the side that has
  room. With your bags and your bank both full, neither could start; now it swaps a thing
  to put away with a thing to take out, pair by pair, and carries on from there. (Not yet
  tried in the game.)
- **"Overrides", the same on Deposit and Withdraw.** The left button was "My choices" on
  Deposit and "Reset to Flow's" on Withdraw. On both it is now **Overrides**: it lists only
  what you switched yourself, also things you don't have now, and the same button leads
  back ("In my bags" on Deposit, "Flow's list" on Withdraw). On Withdraw's overrides,
  **Reset all** drops every one of them, as "Reset to Flow's" did.
- "Take all" is called **Withdraw all**, to match Deposit all.
## 0.35.455

- **Flow Trader no longer lists deals the market doesn't bear out.** It showed 561 "deals",
  the first "2 x item 14557 for 2000g: usually 10000g each, about +17000g". Checked against
  a day's public prices for the realm, none of the first ten was a deal: each was listed at
  or above what the item sells for. Three things were wrong, and are changed:
  - **"Usually" wasn't the market.** It was the middle of the cheapest price Flow saw on
    each visit, and a visit could be one page of a search, where the cheapest on the page
    is whatever is there. It ran 2 to 40 times over the market. It now goes by whole-house
    reads only, kept apart from now on, so it starts from nothing: four reads (15 minutes
    apart at least) before any resale deal is listed.
  - **It looks at the other listings.** Every listing of an item is counted. A resale deal
    needs at least 5 listings of the item, the cheap ones to be at most 30% of what's
    listed (when most of the supply is at that price, that is the price), and a seller
    above them. The gain is worked out against that next seller's price, not the usual one,
    when it's lower. The line says so: "the next seller asks 3s each (60 listed)".
  - **It looks at your gold.** A deal is cut to what one trade may spend (a quarter of your
    gold unless you changed it) and left out when that buys none. Buy never could spend
    more than that; the list just didn't say so.
- **Names.** "item 14557" is now asked of the game again each time the list is drawn.
- `/flow trader` says how many were left out at the last read, and why.
- Flow still can't see what sells, or how fast: only what's listed. A deal is a guess.
## 0.35.454

- **Flow Banker's buttons no longer overlap.** "Do both" lay over the end of the button on
  the left. The three are narrower now and clear of each other.
- **The left button says what it does.** It's "My choices" (it was "All my choices"): it
  lists every thing you've switched yourself, to the bank or to stay with you, also things
  that aren't in your bags now. Point at it for that; "In my bags" leads back.
- The line above the grid says what the button will do: "Deposit all puts the 7 green ones
  in your bank; the grey ones stay with you."
- The ring at the minimap's edge sits a little further out, so its outer dots are on the
  rim and the game's arrow is in its middle.
## 0.35.453

- The ring at the minimap's edge sat at the tail of the game's arrow, too far in from the
  rim. It's moved out to the arrow's middle.
## 0.35.452

- **At the minimap's edge, Flow's mark is the same ring of eight it is in view.** The four
  wide marks of 0.35.451 were far too big. With the game's arrow at the edge, Flow now
  draws its usual ring of eight dots over it, at its usual size, turned so the arrow's tip
  points between two dots. In view nothing changes.
## 0.35.451

- **The four marks sit round the game's arrow at the minimap's edge.** They sat in a small
  square at the arrow's tail: the game draws its arrow further in from the rim than Flow's
  dot was, and bigger than the square. The marks are wider now and centred where the arrow
  is.
## 0.35.450

- **The game's own marker on your next step is on by default.** It was a try-out you had to
  turn on (`/flow gamepin on`). Tried in the game, it works: the game draws its marker for
  Flow's step, with its up and down arrows. Flow Settings, Finding your way: "The game's
  own marker on your next step"; `/flow gamepin off` turns it off. A pin you set yourself
  is still never replaced.
## 0.35.449

- **Flow Banker: Find.** A new "Find" view with a search box: type any part of a name and
  each thing you have is a line saying how many are in your bags and how many in your bank
  (the bank as Flow last saw it open). `/flow find wool` says the same in chat. And when
  you type in the game's own bag search, a small note under it says what your bank holds
  by that name. The guild bank isn't in it: Flow has never read one.
- The window's last two views are now called "Bank" and "Prices" (they were "In your bank"
  and "Auction prices"), so five fit.
- **At the minimap's edge, Flow's mark goes round the game's arrow.** With `/flow gamepin
  on` the game draws its own arrow at the edge for your step, and Flow's solid dot sat on
  top of it. There it's now four small marks in your route's colour round the arrow, the
  middle left clear, so the two read as one. In view, the ring of eight is as it was.
## 0.35.448

- **Flow Banker: Deposit all, Take all, Do both.** At a bank the window had one button,
  Deposit or Take out depending on the view you were on, and each needed room that the
  other would have made. Now the button on the right is "Deposit all" or "Take all", and
  "Do both" beside it does the two in one click: it starts on the side that has room
  (putting away first frees your bags; with a full bank and room in your bags it takes out
  first) and goes round again while one made room for the other.
- **The views say what happens at the bank**: "Deposit" (what goes in: materials kept for
  later, spare stacks, quest things with nothing to do here) and "Withdraw" (what comes
  out: what a quest or a step of your route needs, and what Flow would now sell). They
  were "To bank" and "To sell".
## 0.35.447

- **Say what a profession is for.** Flow kept every material a profession of yours could
  use, so leather stayed "for Skinning" and herbs "for Herbalism" whatever you gather them
  for, and your bags filled. Two choices in the Flow Professions window:
  - **"sell"** beside Mining, Herbalism and Skinning: you gather with it for gold. What
    only it would use is no longer kept: the Flow Seller takes it to the auction house or
    the vendor.
  - **"Later"**: one crafting profession you mean to take up later (Alchemy,
    Leatherworking...). Its materials are kept for it and go to the bank with your other
    materials; Flow doesn't send you to its trainer until you tick it.
  So "Herbalism and Skinning for gold now, Alchemy later" is sell on both and Later set to
  Alchemy: leather is sold, herbs are kept ("for Alchemy (your profession for later)").
  Also `/flow gather skinning sell`, `/flow gather later alchemy`.
- A self-test failed when the game was reloaded during a flight (the arrow's line is about
  your landing then). Corrected; nothing changes in play.
## 0.35.446

- **A try-out for above and below: the game's own pin on your next step** (`/flow gamepin
  on`, off unless you turn it on). An add-on is given no height here, and the little up and
  down arrows are the game's own. So this hands the game Flow's next step as its map pin and
  lets it draw its own marker, in the world and on the minimap. Whether that marker shows
  above and below for such a spot is what it's for finding out. A pin you set yourself is
  never replaced, Flow's pin isn't treated as your waypoint, and turning it off takes it
  away. `/flow gamepin` says what it's doing.
## 0.35.445

- **The arrow to your corpse says about how long the run is.** It only said the yards; now
  "350 yd ~40s", by the speed you're moving at (a ghost's usual run while you stand still).
## 0.35.444

- **Your buffs come before healing up.** After a fight the self button said Bandage (or
  eat, or drink) while Mark of the Wild or Thorns was missing. A buff spell that's due now
  comes first; then the bandage, the food, the drink and the heal spell, so the drink
  refills what the buffs cost. A cure still comes before everything (a poison or a curse
  is hurting you now), and a buff that's still on (the faded "next" one) doesn't jump
  ahead.
## 0.35.443

- **Several enemies on you: advice that isn't taken no longer holds the icon.** In a fight
  that was lost (three on you, one an elite, 96 seconds), the icon said "War Stomp" 75
  times and "Demoralizing Roar" 58 times. Neither was cast, and nothing behind them was
  ever shown: no heal in Bear Form, with the game's low-health warning on for the last 53
  seconds. A piece of this advice that's shown for three seconds and not cast now steps
  aside for twelve, and the next one gets its turn.
- **Badly hurt in Bear or Cat Form: stun, then heal.** Bash the one on you, then Regrowth,
  then Healing Touch. The heals are advised in the form (casting one takes you out of it).
  Before, a bear was only ever told Demoralizing Roar.
- **Nature's Grasp** is part of it in caster form, after War Stomp: the next mob that hits
  you is rooted, and you can step back.
- **Why isn't Flow buffing my group?** Flow looks at your group every second while nothing
  else is to press; something holds it back until you select someone, and the diagnostics
  didn't show what. While you're in a group and out of a fight, what Flow sees of it now
  goes into the log whenever it changes: what's holding it (an enemy targeted, a form that
  can't cast, a city) and each person with each buff. Nothing changes in play yet.
## 0.35.442

- **"Bags nearly full: hand in N finished quests" can be clicked.** It was only words. Click
  it in Flow Improvements and those hand-ins become your custom route, so they come first;
  errands on the way stay. Clear the custom route from the bar under the Flow Tracker and
  your usual order is back.
- **The other bags line says where the items are and how to clear them**: "2 slot(s) in
  your bags hold quest items with nothing to do on this continent: Incantations from the
  Nether, Spells of Shadow (for The Power to Destroy...). Put them in your bank (Flow
  Banker lists them there), or hand the quest in across the sea". Click it: your waypoint
  goes to the nearest banker.
## 0.35.441

- **Fixed: the arrow pointed at another step's mobs.** With "Wrongly Blamed, Justly
  Corrected" as your next step, the tracker, the Flow Router and the map all led south-east
  to the soldiers, and the arrow said "Next group: 463 yd (Ishamuhale)" and pointed north.
  While you work a kill or collect step the arrow leads from one group of mobs to the next,
  and it chose among the groups of every such step near the front of your route. Your step
  had no group of its own planned, so it took the first one planned at all: the zhevras of
  the tenth step. It now only leads to groups of the step you're on, and of steps that are
  in the same area with it.
## 0.35.440

- **A dungeon with only a finished quest left is its hand-in, not "Enter".** You picked
  Ragefire Chasm to hand in the one quest you'd finished, and the route said "Enter
  Ragefire Chasm". The entrance step was added to every run. It's now only there while
  something is left to do inside: a quest of the run in your log that isn't finished, one
  to pick up first, or one that starts in there.
- **"Only this dungeon" is a custom route.** It was a tick of its own, so the order still
  said "Most XP first" while the route was only the dungeon. It now makes a custom route
  of just that run (clearing any other custom route), and the order says Custom route.
  "With my questing" and "Off my route" take the run out of the custom route again.
- The arrow's line for a flight reads "fly from Camp Taurajo, The Barrens to Orgrimmar,
  Durotar": "fly Camp Taurajo, The Barrens to Orgrimmar, Durotar" read as three places.
## 0.35.439

- **With several enemies on you, the icon shows a way out before more heals.** In a fight
  with five mobs the target button's icon said Regrowth or Healing Touch for nearly the
  whole fight, and a heal cast under five attackers doesn't keep up. With three or more
  enemies on you, a druid is now told, in order:
  - in caster form: War Stomp when it's ready (everything round you is stunned: time for
    one cast), then Rejuvenation (it keeps ticking in Bear Form), then Bear Form;
  - in Cat Form: Bear Form;
  - in Bear Form: Demoralizing Roar on all of them, then Swipe; badly hurt, Bash the one
    on you to get a heal off behind the stun.
  While you're badly hurt in caster form the usual heal advice still comes first.
- The key itself can't change in a fight, so this is the icon's advice: press it on your
  bars, or on the key's modifiers where it's there (War Stomp, Swipe and Bash are).
- Flow Settings, Easy keys: "With several enemies on you, advise getting out of trouble
  first" (on). Other classes have no such plan yet; a rotation adds one with `overwhelmed`.
## 0.35.438

- Two self-tests failed since 0.35.431: with "Next step only", the Flow Tracker and the map
  show the whole area group your next step leads, and the tests still expected step two to
  be hidden. Corrected; nothing changes in play.
## 0.35.437

- **A named mob near you comes before one more of a roaming kill.** With Lok and Nak dead,
  the next step was "Field to Clear: 6 -> 7 Stormhide" and Kuz was step two, 121 yards
  away. As a walk that's right: a Stormhide's nearest spawn spot was 3 yards from where you
  stood. But a spawn spot is only where one can be; with no Stormhide there, the arrow sat
  on an empty field while Kuz stood nearby. A step with many spots gets done as you go (its
  mobs are marked wherever you are); a step with one spot only gets done by going there.
  So when the route starts with a roaming step and a single-spot step is within 250 yards
  of you, that one is now your next step.
- Steps that aren't in an area group are planned exactly as before. Grouping only adds
  "these go together"; it never takes a step off the route. A self-test now checks that
  every step is on the plan whether it's in a group or not.
## 0.35.436

- **Fixed: the dark band behind the red messages covered one line of three, and at the wrong
  times.** It guessed: it counted the lines as they were added and how long each should
  stay, counted a line said twice as one, and kept its own clock. It now looks at the lines
  the game is drawing, several times a second, and is exactly their box: as tall as the
  lines showing, as wide as the longest, and it fades as they fade.
## 0.35.435

- **A quest's objectives that are near each other are done together.** At the Razormane
  camp, with Lok's and Nak's skulls taken, the route left for the Stormhides of Field to
  Clear and came back for Kuz afterwards. Steps were grouped into an area only when their
  spots lay within 150 yards of each other, and the three skulls of Betrayal from Within
  are one spot each, about 500 yards apart: no group, so nothing kept the route there.
  Now two objectives of the same quest within 600 yards of each other are one area as
  well, and the route finishes them before it goes on.
## 0.35.434

- **One stack of what you use up stays with you; the spare stacks go to the bank.** Three
  stacks of Heavy Wool Bandage and three of Wool Bandage took most of a row. Things you
  use up (food, water, potions, bandages, scrolls) never went to the bank at all, however
  many stacks you carried. Now Flow Banker keeps one stack of each with you, the fullest,
  and lists the others to put away ("spare: one stack stays with you"); bandages you make
  later top that stack up.
- **Of bandages you keep the best kind you carry.** A lesser kind (Wool Bandage beside
  Heavy Wool Bandage) is all spare.
- Your own choice for an item in the Flow Banker window (carry it, or bank it) still
  decides for all of it, and anything a step on your route uses stays. Cloth and other
  materials go to the bank as before.
- Two self-tests failed on the last reload: one when you reload while prowling (the cat
  key is on your opener then, as it should be), and one because a new setting said "easy
  buttons": it's "A glint round the target and self buttons' edges" now.
## 0.35.433

- **A dark band behind the game's red messages.** The lines the game writes at the top of
  the screen ("Inventory is full", "Out of range") have nothing behind them, and red on a
  red or brown ground is hard to read. Flow now draws a soft black band behind them: as
  wide as the longest line showing, as tall as the lines showing, with faded ends, and it
  fades out when they do. The game's own frame isn't changed. Flow Settings, On your
  screen; `/flow errorband on|off`.
## 0.35.432

- **The top right bag mark sits out over the corner.** The profession and quest marks in the
  top right of a bag item were drawn inside the border; the ones in the top left sit out
  over it. The right one is now up and out too, a little further, so more of the item's
  own picture shows.
- **Poor items have a darker grey border**, so it no longer looks like the white of a
  common item.
## 0.35.431

- **Everything in an area is done together.** Steps of your quests that are done in the
  same place (the same field, the same camp) are now one group. Flow works the groups out
  from where each step's spots are: two steps are in the same area when their spots lie
  within 150 yards of each other, areas join up, and a group is never wider than 900
  yards. Nothing in it names a zone, a quest or a class.
- **The route treats a group as one stop.** Once it reaches a group it does all of its
  steps before going on, in the order the planner found, with a quest to pick up before
  the step it's for. A step that has to wait for something outside the group stays where
  it was. Before, steps in one field usually came out next to each other only because
  they were near each other.
- **The Flow Tracker and the map show the whole group while it's next**, even on "Next
  step only". Each of its lines ends "(this area: 4 steps)", and each card names the
  others ("In this area with ...").
- Flow Settings, Finding your way: "Do everything in an area together" (on). `/flow
  areas` lists the groups of the last plan; it's in the diagnostics.
- Not in it yet: one line that folds a whole group, and deciding when a group is "done
  enough" to leave (a rare drop holds you there until it's done or you skip the step).
## 0.35.430

- **Blood Shards say what they buy, and stay out of the bank.** A Blood Shard was "kept
  for a quest you haven't done" and marked for the bank at your next visit. It's what
  Mangletooth's repeatable hand-ins take, so its tooltip and its line in Flow Improvements
  now say: who takes it and where, every hand-in it can buy with what each gives, which
  one suits the role you play, and that you can sell it instead if you'd sooner have the
  slot. The Banker leaves it with you. This holds for anything a repeatable hand-in takes,
  not only Blood Shards.
- **Its line in Flow Improvements sets your waypoint on the NPC who takes it** when you
  click it, so you can go and see the hand-ins.
- **"Bags nearly full" names the items, not their quest.** It said "3 slot(s) of quest
  items have no use here ... The Power to Destroy... (2), Blood Shard (1)": there's no
  item called The Power to Destroy. It now reads "Incantations from the Nether, Spells of
  Shadow (for The Power to Destroy...)". And what a repeatable hand-in takes is no longer
  counted as having "no use here".
## 0.35.429

- **A clear quality border on every item in your bags.** A solid edge in the quality's
  colour, with a dark line inside it so it reads against any icon: grey for poor, white
  for common, green, blue, purple and up. The game only draws a thin glow, and none at all
  for white or grey. Flow Settings, Loot and selling; `/flow bagborders on|off`.
- **A glint round the easy buttons' edges.** A short lighter streak runs once round the
  coloured edge of the target button and the self button, then nothing for six seconds.
  It's only for looks: it's a lighter shade of the edge's own colour, never pulses, and
  has nothing to do with what the button would cast. Flow Settings, On your screen;
  `/flow sheen on|off`.
- **Bags full at a corpse: one click makes room.** The game can't destroy an item that's
  still on a corpse, only one in your bags. So with the loot window open, your bags full
  and something left on the corpse, a red button appears by the loot window: "Make room:
  destroy 3 x Cracked Bill (worth 12c)". It names the grey stack in your bags a vendor
  would pay least for (never a quest item, never better than grey). Click it and Flow
  destroys that stack and takes what's on the corpse, so it can be skinned. With no grey
  item in your bags it says so and destroys nothing.
- **With Skinning, junk is taken from a corpse you can skin**, even with "Leave junk
  behind when looting" on: a dead beast or dragonkin that's your target and the corpse
  you're looting. Other corpses keep their junk as before. So you no longer have to turn
  that option off to skin.
## 0.35.428

- **Quests done in the same place are picked up first.** Killing Stormhides for Chen's
  Empty Keg, you walked into Field to Clear, which wants the same Stormhides. The route
  ordered steps only by the walk between them: "Accept: Field to Clear" was one more spot
  to visit, before or after the Stormhides as the distance fell. Now, before the route is
  planned, Flow works out where each nearby quest you could pick up is done. When that's
  among the spots of a step of yours, and its giver is within 700 yards, the pickup comes
  before that step, so one visit does both. Both cards say so ("Take it first: it's done
  in the same place as ..."). It goes by where things are, so it catches the same mobs
  and different mobs in the same field.
- Flow Settings, Quests: "Pick up quests done in the same place first" (on). `/flow
  overlap` lists what was put first in the last plan; it's in the diagnostics.
- A self-test still expected "Custom route" under Order when you aren't on one (it left
  with 0.35.423). Corrected; nothing changes in play.
## 0.35.427

- **Fixed: the route went to a zone you hadn't ticked, ahead of the ones you had.** With
  The Barrens and Thunder Bluff ticked and "Finish selected zones" on, the route at the
  Crossroads was eighteen low-level quests to pick up in Durotar, and none of your Barrens
  steps. Flow plans the thirty nearest steps, and that cut went by nearness alone: the
  Durotar quests were nearer than the Barrens steps they were meant to wait for, and took
  their places. Steps outside your zones now only make the cut after every step inside them.
- **A zone you haven't ticked never offers a quest to pick up.** With "Finish selected
  zones" on, an unticked zone stayed on the route "for after", new quests and all. Now only
  what's already in your quest log there stays for after; Flow doesn't send you to pick up
  quests (or to repeatable hand-ins) in a zone that's off. With no zone ticked, no new
  quests are offered anywhere.
- The diagnostics now check this on every snapshot ("zones check" under /flow nav why), so
  a plan that breaks your zones is flagged without anyone having to notice it.
- The "Repeatable hand-ins" tick in Route includes sits after the errands. (One self-test
  still failed over where 0.35.421 had put it.)
## 0.35.426

- **A dungeon's menu lists its quests, one by one.** Flow menu, Dungeons, then a dungeon:
  under its choices is every quest Flow knows for that dungeon, each with an icon for what
  it is for you: done (a green tick), in your log and ready to hand in, in your log, to
  pick up (a yellow "!"), starts inside or not yet (a yellow "?"), not for you (a red
  cross). Before, they were lines of a tooltip, and the ones you'd done, couldn't do or
  weren't ready for were only numbers.
- **Point at a quest for what it asks and the next thing to do to get it.** Who gives it
  and where; for one that opens after other quests, those quests in order with their
  givers, even when they have nothing to do with the dungeon; for one you can't get, why
  (another class's, an earlier part that has to be done inside first, a level to reach, a
  chain that's too long). Click a quest you can go and get: your waypoint goes to its
  giver, or to the giver of the first quest of its chain.
- **Three plain choices in place of the ticks.** "Off my route", "With my questing" (its
  quests go on your route with everything else, then the entrance) and "Only this dungeon"
  (your route is just this dungeon: every quest you can get and the chains that open them,
  then the entrance). "Quests: include long lead-in chains" is gone: "Only this dungeon"
  takes the long chains (up to 6 quests), "With my questing" the short ones (up to 3).
  "Straight to the entrance" and "Add to my custom route" stay.
- **The level of each dungeon's quests** is beside its name in the Dungeons list ("Ragefire
  Chasm 13-16: 5 of 6") and in its menu.
- `/flow dungeonquests` prints the same list; it's in the diagnostics.
## 0.35.425

- **Fixed: "Set hearthstone" at an inn you only came to for a hand-in.** At the Crossroads
  to hand in a quest, with your home at Camp Taurajo and the rest of your route round it,
  Flow told you to set your hearthstone at the Crossroads. Three things were wrong:
  - Hand-ins counted as questing round an inn. They don't now: you go there once and leave.
  - Steps that aren't on your route counted too (locked ones, ones in a zone that's off).
    Only the objectives on your route count now.
  - One step more round this inn was enough to move your home. It now takes a clear lead:
    at least three steps round this inn, and twice as many as round your home.
- "You've accepted a quest by this inn" now counts from when you last set your hearthstone.
  It never ran out, so quests taken at an inn days ago still made it a place you were
  "questing from".
## 0.35.424

- **Your hearthstone and travel spells are part of the way to your next step.** The trip to
  your next step was worked out over walks and flights (0.35.422). It now also has the inn
  your hearthstone is set to (when the game says the stone is ready, or how long is left)
  and where each travel spell you know lands. So "hearthstone, then fly" is found when
  that's the quickest way, not only "walk" or "fly". When the quickest way starts with a
  cast, the arrow's line says so: "Quicker: hearthstone to Camp Taurajo, then fly Camp
  Taurajo to Crossroads". Flow never casts it for you. A way with the hearthstone in it
  has to save two minutes and a quarter of the trip, since the stone is one use an hour.
- **A mage's teleports** (Orgrimmar, Undercity, Thunder Bluff, Stormwind, Ironforge,
  Darnassus) are travel spells Flow knows: a step in that city is a cast away, and the
  city's flight master is a short walk from where you land. Flow doesn't check for a Rune
  of Teleportation.
- **The order of your steps is priced the same way.** A trip between two steps used to
  count a flight only between the flight masters nearest its two ends. It's now priced
  over every flight master and travel spell you know. Your hearthstone isn't counted in the
  order of steps, only on the trip you're making now.
- A flight master inside a city you're outside of counts when Flow knows the gate in, and
  the arrow goes by the gate. Flying into a city and walking out to a step counts too.
- `/flow transit` also says whether your hearthstone was counted, and why not.
- Not changed: boats and zeppelins stay steps of their own, and Teleport: Moonglade isn't
  flown on from (only the druids' own flight masters leave from there).
## 0.35.423

- **A narrower Flow menu.** Four of its texts were long enough to set its width:
  - "Quest levels" shows "+2" beside it (or "+0", "+3", "any") in place of "Up to 2 above
    (yellow in your quest log; as Flow comes)". The full words are still inside it.
  - "Go to the nearest..." is "Nearest...".
  - The greyed "Custom route (pick a step: its ^ or Go here next)" row under Order is gone;
    "Custom route" shows there only while you're on one.
  - "Finish the selected zones first (Zones, below)" is "Finish selected zones". (It acts on
    the zones ticked under Zones, which can be more than the one you're in.)
## 0.35.422

- **When flying is quicker, the arrow takes you to the flight master.** At Camp Taurajo with
  a hand-in at the Crossroads next, Flow knew the flight was quicker, but only said so in
  small text ("by air") and on the hover card. The arrow still pointed straight at the
  Crossroads, on foot. Now the arrow leads to the flight master and its line says where to
  fly: "112 yd to the flight master: fly Camp Taurajo to Crossroads", then "Talk to the
  flight master: fly to Crossroads". After you land it goes on to the step. The world map's
  dotted path ends at the flight master too.
- **The flight is picked by its time, not by nearness.** Flow used to consider one flight
  only: from the flight master nearest you to the one nearest the step. The way to your next
  step is now worked out over every flight master you know on the continent (walks and
  flights, each by its seconds, the quickest way through them). A flight is only the way
  when it takes under four fifths of the walk, as before.
- A flight master inside a walled place (Thunder Bluff, Orgrimmar) only counts as a walk
  away while you're inside it.
- `/flow transit` prints the way to your next step, place by place; it's in the diagnostics.
- Not changed yet: the order of your steps still prices a flight by the nearest flight
  masters, and your hearthstone, teleports, boats and zeppelins are still worked out apart
  from this.
## 0.35.421

- The "Repeatable hand-ins" tick of 0.35.419 sits after "Low-level quests" in Route includes,
  not between it and "New quests". (One self-test failed over the order; nothing else changes.)

## 0.35.420

- **Fixed: Flow handed in a repeatable quest for you, twice.** At Mangletooth with Blood
  Shards in your bags, Flow's automatic hand-in took Razorhide, and took it again when his
  window came back: a second buff over the first, and the shards for it gone. Flow was only
  meant to leave repeatables alone, and did so only in the list of new quests. It now leaves
  a repeatable hand-in to you at every point: it isn't opened from an NPC's list, isn't
  accepted, and neither Complete nor the reward is pressed for it. Flow says so once in
  chat. This goes by the game's own flag and by the quest data, so it holds for every
  repeatable hand-in, not only Mangletooth's.
## 0.35.419

- **Repeatable hand-ins are a tick in Route includes.** The one step for an NPC's repeatable
  hand-ins (Mangletooth's Blood Shard blessings, since 0.35.411) belonged to no kind, so
  nothing in the menu turned it off. "Repeatable hand-ins (when you carry what they take)"
  is now a tick of its own, on by default. Unticked, the step leaves your route and its
  lists. It no longer depends on "New quests" either: with that off and this on, the step
  still shows. On a custom route it has its own tick, like the other errands.
## 0.35.418

- **A failed quest gets a step that says what to do.** With the escort of Free From the Hold
  gone mid-quest, the route went on pointing at the end of the escort in Ratchet. Flow only
  read "complete or not" from the quest log. It now also reads "failed": a failed quest's
  objectives and hand-in leave the route, and one step takes their place, at whoever gives
  the quest: "Failed: abandon Free From the Hold and take it again". Flow doesn't abandon
  quests for you.
- **An escort's step says what to do when the escort is lost.** The game doesn't always
  mark the quest failed, so the tooltip of an escort's step now says who it starts with,
  and to abandon and retake it there if they're gone. (Read from the objective's words:
  "Escort ...", so English only.)
- The diagnostics say for each quest in your log whether the game has marked it failed.
## 0.35.417

- **Combo points no longer cover your target's cast bar.** The combo point bar hangs right
  under the nameplate's health bar, which is where the game draws the cast bar when your
  target casts. While it casts, the points now step down under the cast bar, and go back up
  when the cast is over, so both can be read. `/flow combo` says what the points are hung
  under and lists the nameplate's parts.
## 0.35.416

- **The bank step asks for enough of a thing a quest uses at each objective.** The Angry
  Scytheclaws uses a Sunscale Feather at each of three raptor nests. Flow asked for one
  feather from the bank, or none once you carried one. It now asks for one for each
  objective still to do, less what you carry, and never more than the bank holds: with one
  in your bags and nine banked, "take 2 Sunscale Feather out of your bank".
- Three self-tests failed when the game was reloaded with a Ctrl key binding: since
  0.35.400 a held Ctrl stops Flow accepting and handing in quests, and they still only
  allowed for Shift. Corrected; nothing changes in play.
## 0.35.415

- **Fixed: Flow Talents couldn't spend your points** ("the game has no talent called
  Improved Wrath"). The game renamed that talent to Starlight Wrath. It's the first talent
  of the druid's build, and since it could never be taken under its old name, no point
  after it could be either. The build uses the new name (and still fits a client with the
  old one).
- So a rename can't do that again, for any class: a talent the game doesn't have, under
  any of its names, is left out of the build and the window says which, instead of
  standing in the way of every point after it.
## 0.35.414

- **Docked self button: SHIFT, CTRL, ALT and C+S line up.** Each name was sized by the icon
  above it and stood on the lower row, so SHIFT sat bigger and higher than C+S and none of
  them was in the middle. They're one size now, on one line, midway between the two rows
  and centred on their columns.
## 0.35.413

- **New: a quest journal.** Flow now notes every quest you take and hand in and every level
  you gain: when, where, at what level, the XP a hand-in gave, and what the route had as
  its next step at that moment (so it can be seen later where you left the route, and
  whether that was quicker). `/flow journal` shows the last events and a summary: how many
  hand-ins were the route's next step, how many weren't on it at all, how long a quest is
  held on average. It's kept for each character, on your computer only.
- The journey before this version can't be rebuilt: the game keeps which quests are done,
  not when or in what order, and Flow kept nothing either.
## 0.35.412

- **Fixed: a step's details ended a list before it began.** For a thing nothing is known to
  drop (the Piece of Krom'zar's Banner in Counterattack!), the tooltip said "Piece of
  Krom'zar's Banner drops from (level): chance" with nothing under it. The heading now only
  shows when there's a mob to list.
- **Fixed: a ")" on a line of its own** at the bottom of a step's tooltip on the Flow
  Tracker: "(Change the route on the world map)" was split from its closing bracket.
## 0.35.411

- **Repeatable hand-ins are one optional step, not a row of quests.** Mangletooth in Camp
  Taurajo trades Blood Shards for buffs through six repeatable quests, and Flow listed all
  six as quests to pick up, in an order that meant nothing. Now, for any NPC:
  - a repeatable quest is never a step to pick up;
  - the NPC's repeatables together are one optional step, on your route only when it's on
    your way: "Mangletooth: Agamaggan's Strength for Strength (you carry 14 Blood Shard)";
  - it names the one that suits the role you play (tank: Strength; damage: Agility; healer:
    Intellect) and lists the others. What each gives is as in classic, not checked here:
    read its text before you hand anything in;
  - it's only offered while you have what they take. If that's in your bank, the step says
    so and Flow Banker offers to take it out;
  - Flow never hands these in for you.
- `/flow repeatables` lists them. For add-on authors: `ns:Register("repeatBuff", questID,
  { gives, roles })`.
## 0.35.410

- **New: point at your Hearthstone and the map shows where it goes.** With the world map
  open, hovering your Hearthstone (in your bags or on a bar) puts a red dot with a white
  ring on the inn it's set to, with the inn's name beside it. It goes when the tooltip
  does. The Hearthstone's tooltip also says where it takes you, and says so when that inn
  isn't on the map you have open. Flow knows the place for the inns in its list.
## 0.35.409

- **Fixed: Leaders of the Fang sent you back to Nara Wildmane for its gems.** 0.35.401 put
  an objective Flow can't place at whoever takes the quest whenever the quest's words name
  them, and nearly every quest's words do ("bring the gems to Nara Wildmane"). It now needs
  the words to say the thing is done in front of them (as Stalk With The Earthmother's do),
  and never applies to a dungeon's quest. The four gems are listed again as inside Wailing
  Caverns, and the hand-in waits for them: the dungeon run (Flow menu, Dungeons, Wailing
  Caverns, On your route) takes you to the entrance.
- A self-test about the paladin's seal failed for everyone: it expected Seal of
  Righteousness for DPS, which 0.35.405 changed to Seal of Command once it's known.
  Corrected.
## 0.35.408

Fixes from the review of pull requests 29 to 34.

- **Flow Batch: Make works.** Every press of Make ended in an error and made nothing (the
  profession's name was handed on where the craft call belongs). Fixed. And when the game
  refuses a craft just started ("Requires Forge", no room in your bags), its tick comes
  back instead of being lost.
- **Your role changing by itself no longer costs you gear.** Since 0.35.405 the role you
  level as follows your talents, so it can change at an update or with one talent point.
  When it does, Flow ticks "Keep set for" for the role you just left, so its gear isn't
  marked to sell, and says so. And a spec's gear set is only saved from what you're wearing
  when you're wearing all but one piece of it, so a new role's set isn't overwritten with
  the old role's gear.
- **Find Herbs / Find Minerals on the key can be switched off**: "Offer Find Herbs / Find
  Minerals on your Flow key" in Flow Settings (Easy keys), for a gatherer who tracks
  nothing on purpose. While it's offered, Flow reads your auras once a second, not ten
  times.
- **A hearthstone or teleport crossing isn't dropped from the route** because a step it was
  only planned after left the route.
- A talent sheet Flow can't read is tried again less and less often (up to once a minute),
  not every five seconds for the whole session.
- A self-test from pull request 33 would have failed at every login (its made-up talent
  sheet read as five trees); corrected.
## 0.35.407

- **Flow Batch: make several things at once, in any profession.** A new **Flow Batch** tab on
  the profession window lists every recipe your bags hold the materials for (Copper Bar, Tin
  Bar, Light Armor Kit, Cured Light Hide...), each with how many you can make. Tick the ones
  you want (three of the eight, say), leave the count empty for all you can or type a number,
  and press **Make**: each press starts the next ticked recipe for its count and unticks it.
  The button says what the next press makes, and waits while the last batch is still going.
  Crafting has to start from your click, so it's one press per recipe, not one for all of
  them. `/flow batch` opens it too.
  (Thanks, YourBIMpossible: pull request 34.)

## 0.35.406

- **Paladin: cast the seal you want and Flow suggests it from then on.** No settings or command needed: in Auto, a
  seal you cast yourself that differs from Flow's suggestion is kept for the role you're playing, every fight,
  until you cast another (it used to last only until the fight ended). Casting the seal Flow suggested, or using
  Flow's key, changes nothing. A seal you picked in Settings stays: a cast then lasts the fight. /flow seal auto
  (or Settings, Auto) goes back to your role's seal.
  (Thanks, YourBIMpossible: pull request 32.)

## 0.35.405

- **Your role: set it in Settings, or Flow reads it from your talents.** Settings, Easy keys, "Your role": Auto,
  DPS, Heal or Tank (also /flow spec dps|heal|tank|auto). Auto is now the talent tree you've put the most points in
  (before talents, or with two trees tied, your class's usual levelling role); it used to be the recommendation
  only, whatever your talents. Your choice always wins over your talents, everywhere Flow uses your role: gear,
  food, a paladin's seal, blessing and Righteous Fury, a druid's Bear Form.
- **Your talents are read on WoW: Forever.** Forever's talents are one sheet with no classic talent API, so Flow saw
  none and Auto stayed on the recommended role whatever you'd spent. Flow now reads the sheet's three trees, and
  tries again a few seconds later when the game hasn't loaded your talents yet (at login), instead of seeing none
  until your next /reload.
- **Paladin: Righteous Fury when you tank.** Suggested when your role is Tank (your choice, or Protection talents in
  Auto) and it's missing or running out between fights. With "Your role" set to DPS or Heal, never, whatever your
  talents.
- **Paladin: the seal follows your role.** Tanking: Fury; DPS: Command once you have it; healing in a group: Wisdom;
  otherwise Righteousness. A seal you pick (Settings, /flow seal) now goes on at once even while another seal is up.
- **Paladin: the blessing follows your role, and the one you cast.** Healing: Wisdom; tanking: Kings once you have
  it; otherwise Might (it was always Might). A blessing you pick (Settings, "Paladin blessing", or /flow blessing)
  stays, and replaces the one you have up. In Auto, cast another blessing on yourself and Flow keeps that one for
  the role you're playing; casts from Flow's own keys and blessings on someone else don't count. /flow blessing
  auto, or Auto in Settings, forgets it.
- **Druid: Bear Form when tanking.** With your role Tank, Flow suggests Bear Form (Dire Bear Form once known) when
  you target an enemy or are in a fight.
  (Thanks, YourBIMpossible: pull request 33.)

## 0.35.404

- **The Flow key turns on Find Minerals or Find Herbs whenever the minimap tracks nothing.** It used to offer it
  only at a mining or herb step on the route, so after dying or logging in you gathered blind. One press; the game
  lets an add-on cast only from a key press. Away from a gathering step it never replaces tracking you chose
  (Find Fish, Track Beasts); town tracking (Flight Master, Repair) doesn't count. With both skills, Find
  Minerals, or Find Herbs when an herb step is on the route. Only when there's nothing else for the key to do,
  and never in a fight, mounted, on a flight or while you eat or drink (a cast would stand you up). If the
  minimap still reads it off after you cast it, Flow stops asking instead of asking again.
  (Thanks, YourBIMpossible: pull request 31.)

## 0.35.403

- **Food no longer jumps ahead of your buffs and rotation.** The self button put Well Fed food before your aura,
  seal and blessing, and the Flow key put it before the rotation's own suggestion. Now your buff spells come first
  and food comes when they're up. The food is scored for the spec Flow plays you as at that moment (it used to be
  scored once, when your bags were read, so a spec or talent change kept the old pick). Healing up still comes
  before both on the self button: a cure, a drink, a heal spell or food that heals you shows before the Well Fed
  food and your buff spells (only a bandage waits, since the Well Fed food heals you too). `/flow rot why` lists
  your Well Fed foods best first, what each gives, Flow's pick, which ones are skipped and why, and says when
  you're already Well Fed.

- **Flow now suggests the Well Fed food that's best for your fights.** It used to suggest the first Well Fed food
  in your bags, so Smoked Sagefish (mana every 5 seconds) could come before Dry Pork Ribs (Stamina and Spirit).
  Now it reads what each food's buff gives (Stamina, Strength, Agility, Intellect, Spirit, mana or health every
  5 seconds, attack power, spell damage and healing, alone or several at once) and picks by your class: Stamina
  first for everyone, Strength and Agility for those who hit, mana and Intellect only for those with mana. For
  paladins and druids the stats that count are the ones Flow's gear advice weighs for your spec. Food whose buff
  does nothing for you (mana food on a warrior or rogue) isn't suggested for the buff. Two foods that score the
  same: the higher level one, then always the same one, whatever order your bags are in.
  (Thanks, YourBIMpossible: pull request 30.)

## 0.35.402

- **Flow no longer says "Turn in" for a quest you haven't finished.** When a quest's objective was off the route
  (a quest 3 or more levels above you held until you level, an elite, a zone you didn't pick), its hand-in had
  nothing left to wait for, so "Turn in: Deepmoss Spider Eggs" showed at 0/15. Now the hand-in waits off the
  route with its objective, listed with the reason, and comes back when the objective does. A step that only
  goes after another one to save a trip still stays: class training isn't held back because the quest that
  teaches Bear Form is.
  (Thanks, YourBIMpossible: pull request 29.)

## 0.35.401

- **Stalk With The Earthmother has steps.** It was listed as "no known spot". The quest
  data's own words say what to do ("buy or catch a Raw Brilliant Smallfish, then use the
  Knife Set to fillet it in front of Boarton Shadetotem"), and two general rules now use
  that:
  - an objective the data can't place, in a quest whose words name whoever takes it, is
    done at that person: the arrow goes there;
  - a thing a quest needs first that lies in your bank is fetched at the bank step, before
    that objective.
  With the smallfish in your bank the route reads: take 1 Raw Brilliant Smallfish out of
  your bank, then the objective at Boarton Shadetotem, then the hand-in.
## 0.35.400

- **Hold Ctrl as you click an NPC to look at their quests yourself.** Flow accepts new
  quests and hands in finished ones the moment you talk to someone, which left no way to
  read through a list of six and pick. Shift already stopped it; Ctrl does now too. An NPC
  your route has a quest step at says so in their tooltip: "Flow accepts and hands in
  quests here for you. Hold Ctrl as you click to look at them yourself."
- **Fixed: the step to take quest things out of your bank said "1" of each.** "Take 1
  Savannah Lion Tusk, 1 Plainstrider Kidney" should have been 5 and 5: the game gave no
  numbers for those objectives, and Flow now reads them from the objective's own words. The
  same fix stops one in the bank from counting as enough of five.
## 0.35.399

- A self-test still expected Bear Form's Ctrl + Shift to be bare, which 0.35.396 changed
  on purpose (no bare presses: it takes Nature's Grasp when you know none of bear's own
  for it). The test now checks the new behaviour. Nothing changes in play.
## 0.35.398

- **A quest thing in your bank counts as had, everywhere.** With Chen's Empty Keg's horn,
  kidneys and tusks in the bank, the route had already stopped sending you to collect
  them, but two things still ignored the bank:
  - **the marks and tooltips on mobs** said "Thunder Lizard Horn 0/1" on Stormsnout and
    the rest, as if you still needed the drop (which the game won't even give you while
    you own it). Mobs are no longer marked for a thing that's in your bank;
  - **the hand-in was never planned**, because nothing took the place of the steps left
    out. There's now a step at a banker, "Chen's Empty Keg: take 1 Thunder Lizard Horn, 5
    Plainstrider Kidney and 5 Savannah Lion Tusk out of your bank", and the hand-in follows
    it.
- Flow goes by the bank as it last saw it: open your bank once after an update for it to
  be current. `/flow quest` lists what it counts as in your bank.
## 0.35.397

- **A way to stop a cast always has a press.** Flow already advises your stop when your
  target starts casting (Bash, War Stomp, Hammer of Justice), and the press that holds it
  pulses. But only if a press held it: in caster form War Stomp often had none. Now the
  stop you can cast in the form you're in always gets one: a bare press, else one that was
  only filled in, else Ctrl + Shift (never over a heal or a potion). Bear Form: Bash.
  Caster form: War Stomp. Cat Form has nothing that stops a cast, so nothing is shown.
- Flow doesn't change your form to do it. Shifting to Bear Form for a Bash takes a global
  cooldown and rage you won't have, by which time the cast is over; that stays your call.
- `/flow stops` (and the diagnostics) says which stops you know, which press has one, and
  how many of your target's casts Flow has seen: it can only light the press when the game
  says the target is casting.
## 0.35.396

- **No more bare squares beside the target button.** Each small icon (Shift, Ctrl, Alt,
  Ctrl + Shift) took the first spell you know from a short list of its own, and stayed
  empty when you knew none of them: a level 22 cat had Ctrl and Alt bare. Now a bare press
  takes the next useful spell that no other press has.
  - **Druids:** after a form's own spells come its other useful ones (Faerie Fire (Feral),
    Dash, Cower; Challenging Roar, Frenzied Regeneration), and then the ones that get you
    out of trouble: Nature's Grasp, Entangling Roots, Hibernate, Moonfire. Casting one of
    those takes you out of the form; its tooltip says so. The same lists are used when you
    change form in the middle of a fight.
  - **Every class:** a press left bare takes the next of the fight's other spells.
- Nothing that was on a press moves: only empty ones are filled, and no spell is on two.
## 0.35.395

- **The bar on an icon only shows while its spell is blocked, and it burns down.** As
  0.35.393 had it, the bar filled up and, in a fight, stayed on every spell with a cost.
  Now:
  - it shows only while the game itself says the spell can't be cast for lack of mana,
    rage or energy (an answer it gives in a fight too);
  - it's blue for mana, red for rage, yellow for energy;
  - it starts as long as what you're missing and **burns down** to nothing as that comes
    in, like a countdown: when it's gone, cast.
## 0.35.394

- **An item on the self button no longer hides the spell it replaced.** When a bandage,
  food, water or a potion comes up on the self button, the spell that was there (your next
  buff, say) used to be gone until the item was. Now it moves onto the first small icon
  beside the button (Shift + the key), and the others each move one along; the last and
  smallest drops off while the item is up. When the item goes, everything is back.
- Nothing moves if one of the presses already casts that spell.
- Out of a fight only. At the pull the presses are set as they always are (Shift your
  other heal, Ctrl your heal over time, Alt your potion), whatever was on the button, so
  your hands find the same thing in every fight.
## 0.35.393

- **New: an icon shows what its spell is waiting for.** A thin bar across the top of the
  target button's icon, and of the small icons beside it, while the spell there costs more
  mana, rage or energy than you have. It's empty at none and full at the spell's cost, in
  the colour of what it costs (mana blue, rage red, energy yellow), and it fills as that
  comes in: when it's full, the spell can be cast. With enough already, there's no bar.
- In a fight this game hides your mana, rage and energy from add-ons. The bar still works
  there, because it's the game's own kind of bar and is handed the hidden numbers to draw.
  Flow can't tell "enough" from "not yet" then, so the bar stays up and a full bar means
  ready.
- "Show what a spell is waiting for on its icon" in Flow Settings (Easy keys) turns it off.
  `/flow powerbar` says what Flow can read right now.
## 0.35.392

- **"Set hearthstone" now comes when you start questing somewhere, not for passing an
  inn.** The step is only offered at an inn you've **accepted a quest near** (within 500
  yards), so a town you walk through no longer asks for your home.
- **It can now be offered at a second inn of the zone your home is in.** With your home at
  the Crossroads, Camp Taurajo was never offered, because both are in the Barrens. Once
  you've accepted quests at Camp Taurajo and more of your quests' steps are round it than
  round the Crossroads, the step is there.
- The earlier rules still apply on top: only in a zone ticked under the Flow Router's
  Zones, and your home stays while most of your quests are round it. The diagnostics'
  hearthstone line says why a step wasn't offered.
- Quests accepted before this version aren't counted: the step appears after the next
  quest you accept by that inn.
## 0.35.391

- **"Select in quest log" opens the quest's section when it's collapsed.** The link's first
  click opens the log with the quest selected and its second opens the quest itself, by
  passing your click to the quest's own line in the game's list (which is also what turns
  the map to the quest's zone). A quest under a collapsed section has no line, so the link
  gave up and left you to open the section and find it. Flow now opens that section first,
  on the first click and again if it's still shut when the second is made ready.
- It's still two clicks on the link when the log is closed: one opens it, one opens the
  quest. Flow can't do the second for you, because opening a quest's details from an
  add-on is what blocks the map's own buttons in a later fight.
- `/flow buttons` says whether this client lets Flow open a section, and what the last try
  did.
## 0.35.390

- **A step's card says "Add to custom route".** The button under a step's details read "Go
  here next". It does the same thing (the step's quest line joins your custom route and is
  your next step) under the name that says so. The same entry in the right-click menus now
  reads "Add to custom route (go here next)".
- **Fixed: a step's card cut its last line in half.** When the text ended in a long line
  (such as "The quest data doesn't say where each objective is done, but it marks these
  spots ..."), the card's background stopped partway through it. The card and the arrow's
  panel now measure their text after it's wrapped.
## 0.35.389

- **New: the people a quest sends you round to are each a step.** Traditions of the Bluff
  needs a bundle of herbs, cedar twigs, sinew thread and flint and tinder from four people
  in Thunder Bluff, and Flow showed one step: go to the nearest marked spot. Now, for any
  quest whose objective the quest data can't place but which marks two or more people:
  - each person is a step of its own, at that person;
  - where the data says what they hand over (the mark's own words name the item, or the
    quest's text says "... from Nida"), the step reads "Get Bundle of Herbs from Nida
    Winterhoof" and is done once it's in your bags;
  - otherwise it's "Talk to (name)", done once you've talked to them;
  - the objective itself comes after them, then the hand-in.
- `/flow questdata` (and the diagnostics' "quest data") now also lists these quests, with
  the quest's own words, the people marked and the steps Flow made of them.
## 0.35.388

- **Fixed: Flow sold a relic you had no relic for.** An idol has no plain stats, only its
  effect, so it scored 0 against an empty slot's 0 and was sold as "not better than your
  gear for any role". Two rules now cover what the score can't see, for every class:
  - **something you can wear in an empty slot is put on**: it shows as an upgrade on your
    bags and your Flow key offers it ("Equip Idol of Shifting Tides (that slot is empty)");
  - **gear with an effect is never sold by Flow**: an item you can use with an "Equip:",
    "Use:" or "Chance on hit:" line is kept, with the effect in its reason, because Flow
    can't put a number on it. It's yours to judge: Shift-click it in the Flow Banker to
    sell it. The exception is when you already wear one with the very same effect.
- **Sets Flow keeps take those pieces too.** A piece for a slot a spec's set leaves empty
  now counts as wanted for that set even at score 0. The set of the spec you're in is saved
  as soon as it's on; the other specs' sets pick it up the next time you put them on (Flow
  doesn't swap your gear around behind your back to do it).
- Sets Flow manages are the specs ticked under "Keep set for" on your bags. A set that isn't
  one of those (Fishing, your own) is never changed.
## 0.35.387

- **Fixed: the route sent you to hand in a quest you hadn't done.** "Turn in: Pigments for
  Paints" was step 1 with 0 of 30 Mirkweed Pods. The quest's objective was held off the
  route (a level 26 quest at level 22), and with it gone nothing stood before the hand-in.
  The same happened to Steelsnap and WANTED: Bruuz. A hand-in now waits with its objective:
  it's listed, locked, with the reason.
- **The Warsong Reports has places now.** The three "updates" aren't dropped by anything:
  the scout, the runner and the outrider hand them over, and the quest data lists those
  three as having the items. Flow goes to them ("You get it from ...: talk to them").
- When a quest needs something that comes out of an item you carry (a Warsong Report is in
  the Bundle of Reports), the step's reason says to open it.
## 0.35.386

- **"Quest here?" stops asking while you travel.** The bar about a zone that isn't one of
  yours came up after 30 seconds in it, whatever you were doing. Now it only comes up once
  you've **accepted a quest in that zone**, and never while you're on a custom route.
- **A flight path no longer pulls a custom route aside.** On a custom route, a flight
  master you don't have is only added when you're within 150 yards of it. It used to be
  800 yards and came first, so walking past the bat handler in Silverpine turned the arrow
  away from a quest step that was nearer. Your usual route is unchanged.
- **Expert First Aid, Cooking and Fishing: Flow Improvements says it's a book.** The line
  read "you can learn Expert First Aid now", which sends you to a trainer who can't teach
  it. It now reads "Expert First Aid is a book, not at a trainer: buy Expert First Aid -
  Under Wraps from (who sells it)", and a tier taught by a quest says that.
- **Fixed: the step to buy that book had no place when its seller is on the other
  continent**, and said "Flow doesn't know who sells" it. The seller across the sea is a
  place now, so the step is on your route with the crossing that gets you there.
## 0.35.385

- **Fixed: a gear set put an old weapon back on, and then Flow offered the upgrade again.**
  The game's set is a snapshot from the day it was built: Feral (Cat) still held a hammer
  after the Staff of Orgrimmar went on later, so clicking the set's icon swapped the staff
  out and your Flow key then offered it back. Sets keep up now:
  - **click a spec's set icon**: the set goes on, then Flow puts on anything in your bags
    that's better for that spec (the same judgment as the upgrade on your Flow key) and
    saves the set. It says what it put on;
  - **put on an upgrade while in a spec's set**, by the Flow key or by hand: the set is
    saved with it. Only when nothing in your bags is better for that spec than what you now
    wear, so taking a piece off or putting on something worse never rewrites the set.
- A set that isn't a spec's (Fishing, one of your own making) is left exactly as saved.
- "Gear sets keep up with your upgrades" in Flow Settings (Loot and selling) turns it off.
## 0.35.384

- **Dungeons wait while you're on a custom route.** A custom route is you on a mission, so:
  - the gold dungeon key above the Flow Tracker doesn't suggest a run;
  - a dungeon run's steps (its quests to pick up, "Enter ...") stay off the route, also
    while the custom route is waiting and your usual route is showing in its place.
  The exception is a run you added yourself with "Add to my custom route".
- **"Suggest dungeons" says what it does.** Point at it: it's the gold key that appears when
  a run is worth doing at your level. It only suggests; nothing goes on your route until
  you click the key or tick a dungeon's "On your route".
## 0.35.383

- **A dungeon's menu is one clear menu.** Under Dungeons in the Flow menu, clicking a
  dungeon used to open a list of grey notes, with its choices folded away under "More",
  and "Cancel this run" was the only way to untick it. Now:
  - the dungeon's row has an arrow (it opens a menu) and stays ticked while its run is on;
    the folded Dungeons row says which run that is;
  - its menu starts with the dungeon's name in gold: point at it for all the notes (its
    quests, who gives them, what's skipped), shown beside the menu instead of in it;
  - **On your route** is a tick: on prepares the run, off cancels it, and the menu stays
    open;
  - **Only this run on your route**, **Straight to the entrance** and **Quests: include
    long lead-in chains** are right there, and every entry says what it does when you
    point at it (what "prepare" adds to your route, what a long lead-in is);
  - **< All dungeons** goes back to the Flow menu, and **Clear the dungeon run** is in the
    Dungeons list while one is on.
- **New: add a dungeon to your custom route.** "Add to my custom route" in a dungeon's
  menu puts the run's quests and its entrance in your custom route, beside the quest lines
  you added from Flow Improvements or "Go here next", and turns the run on. Take it out
  from the same entry, or clear the custom route as always.
- Still one dungeon run at a time: ticking another dungeon's "On your route" replaces it.
## 0.35.382

- **The Flow menu's counts are of the choices that matter.** "Route includes" said things
  like "10 of 13" because it counted every tick under it. It now counts only the kinds of
  step: not "on their own faint arrow", not the dungeon key's tick, and not a greyed one
  that can't be changed. "Your waypoint" no longer shows "on" or "off" for its one map tick.
- **For the quests Flow can't place: what the quest data says about them.** The diagnostics
  have a new "quest data" section, and `/flow questdata [quest number]` prints it: for each
  quest with a "no known spot" or "needs ... first" step, its objectives as the data has
  them, what each item is said to come from, what it needs first, the spots marked for the
  quest as a whole, the game's own marker, and what you carry. Nothing on the route changes
  yet: this is so the fix for The Warsong Reports and Stalk With The Earthmother is built
  from the data, not guessed.
## 0.35.381

- **The Flow Router button on the map has a filled arrow, on the left.** It was a thin
  chevron on the right of a little list. Now the arrow is solid and sits on the left, like
  the game's own quest log button under it, with a faint second chevron trailing it; the
  little route list is on the right. It still points right while the Flow Router is closed
  and left while it's open.
- **Flow's map buttons glow blue under the mouse.** The Flow Router, Flow route and Flow
  flight masters buttons only brightened their thin border. Each now gets a blue halo, a
  faint blue wash and a bright edge while you point at it.
## 0.35.380

- **New: the minimap shows what your next step needs, and only that.** While your next
  step is at a banker, an auctioneer, your class trainer, a profession trainer, a flight
  master, a repairer, an innkeeper or a mailbox, Flow ticks that kind in the game's minimap
  tracking, and unticks it when the step is done. So you can keep the tracking menu all
  unticked and see just the one kind you're heading to.
  - A kind you ticked yourself is left alone and stays on: Flow only unticks what it ticked.
  - Find Herbs, Find Minerals and other tracking spells are never touched, and nothing
    changes in a fight.
  - **Let Flow show what your next step needs** is a tick at the bottom of the game's
    tracking menu, and "The minimap shows what your next step needs" in Flow Settings
    (Finding your way). Unticking it takes Flow's ticks back.
  - `/flow tracking` lists the kinds this client has, which are on, and which one your step
    needs.
- For add-on authors: which kind goes with which step is one `ns:Register("trackFor", ...)`
  (`Modules/Nav/Tracking.lua`).
## 0.35.379

- **No "Set hearthstone" where you're only passing through.** The step is now offered only
  at an inn in a zone ticked under the Flow Router's Zones. With Undercity unticked, a trip
  through it for a quest no longer asks you to move your home there (and lose the way back
  to the Crossroads).
- **New: Quest levels, in the Flow menu.** How far above you a quest may be: your level, 1,
  2 (as Flow comes), 3 or 4 levels above, or any. Quests above it aren't offered to pick
  up, and solo, one already in your log waits off the route until you're within it. Until
  now this was fixed at 2: the point where the game's quest log turns from yellow to orange.
  Elite quests still wait until you're 3 levels above their mobs.
- **Your hearthstone or Teleport: Moonglade can be the crossing.** With steps waiting on
  another continent, Flow only knew zeppelins and boats. Now it also measures your
  hearthstone (when it's ready and set over there) and a travel spell you know, each by how
  far it lands from the nearest of those steps, and the shortest way is the step:
  "Hearthstone to The Crossroads (95 steps wait in Kalimdor)". The arrow shows the cast's
  icon and your Flow key casts it. It comes after what's left to do here; "Go here next" on
  it to go now. `/flow crossings` lists the casts you have.
## 0.35.378

- **Fixed: a `/reload` wiped your custom route on a developer install.** One of Flow's
  self-tests (which run at each `/reload` there) picked a step and cleared the pick to check
  the route's colour, and since 0.35.358 a cleared pick clears the custom route's lines: it
  did that to your real ones. The order still said Custom, with nothing in it, so the usual
  route showed. The test works on lines of its own now. Installs from CurseForge or a
  release never ran it.
- **Flow notes what happens to your custom route.** Each time a line is added, removed,
  finished or the whole custom route is cleared, Flow keeps a line saying what did it and
  when (the last 8, per character, across reloads). `/flow focus` shows them with the order
  and your pick, and so do the diagnostics.
## 0.35.377

- **A custom route now does the errands on the way.** It used to be only your quest lines'
  steps, so landing in the Undercity with spells to train or a flight path to learn, the
  route walked you past them. Now a custom route is your lines **in place of the quest
  kinds**, plus the errands ticked under **Route includes** in the Flow menu:
  - on from the start: class trainer, weapon skills and riding; repair, selling and
    hearthstone; the bank; flight paths to learn; crossing to another continent;
  - off from the start: professions.
- **Route includes shows it.** On a custom route its first row is your custom route, ticked
  and greyed (clear the custom route to leave it), and Current quests, New quests, Low-level
  quests and Battlegrounds are greyed with "your custom route instead". The other ticks are
  the custom route's own: change them, or use Select all and Clear all, and your usual
  route's ticks are as you left them when you clear it. Clear all leaves just your lines.
- A crossing is still only on a custom route for a line that needs it. `/flow focus` lists
  the errand ticks and how many errand steps the route kept.
- For add-on authors: a `routeKind` can say `custom = "lines"` (the picked lines stand in
  for it) or `custom = false` (starts unticked on a custom route).
## 0.35.376

- **Every gear set has a default picture, and its icon's menu can put it back or change it.**
  Right-click a set's icon on your bags:
  - **Reset to the default** drops the picture you picked for that set and hands the default
    to the game as well, so the Equipment Manager shows it too. Use it on sets you had before
    Flow gave sets pictures (your Feral (Cat), Feral (Bear) and Restoration sets): they get
    their spec's icon;
  - **Make this the default for (set)** makes the picture the set shows now the default for
    sets of that name, on all your characters. From then on a reset, or Flow building that
    set again, uses it;
  - **Forget my default** goes back to Flow's own.
- Flow's own default is one rule for everything it builds: a spec's set has its spec's icon,
  Fishing has the fishing one, and any set added later has one by having an icon. A set of
  your own making has none until you make one: a reset leaves it with the game's picture.
## 0.35.375

- **The gear set icons on your bags are bigger, and have a menu.** They're 26 pixels now (20
  before). Right-click one for:
  - **Icon size**: Small, Medium or Large;
  - **Picture**: your specs' icons, Fishing, and a few plain ones (shield, sword, staff, armor,
    bag). The pick is kept for that set and handed to the game, so its Equipment Manager shows
    the same where the game allows. For any other picture the menu says where the game's own
    chooser is: character window, Equipment Manager, pick the set, Change Name/Icon;
  - **Build a set**: the sets Flow can make for you that you don't have yet.
- **Sets get a picture that matches.** A spec's set shows its spec's icon (Cat Form for Feral
  (Cat), and so on) instead of whatever the game gave it; a set you made yourself keeps the
  game's picture unless you pick one.
- **New: a Fishing set.** With Fishing and a pole in your bags, "Build sets" (and the icon
  menu) makes a "Fishing" set: Flow puts your pole on, saves the set, and puts your own gear
  back. From then on its icon is on your bags: one click and the pole is in your hands, and
  the target button casts as it does whenever you hold one. Click your spec's icon to switch
  back.
- For add-on authors: a set Flow can build is one `ns:Register("gearSet", ...)` (its name,
  icon, when to offer it and what goes on); `Modules/Gear/SetRecipes.lua`.
## 0.35.374

- **"Quest here?" asks once, and takes No for an answer.** Leaving Durotar on the zeppelin,
  the note came up, you said no, the game flickered between zones and it asked again.
  - **No is for good**: the second button is now "No thanks", and Flow never asks about that
    zone again on this character. To quest there later, tick it in the Flow Router (Route,
    Zones).
  - **It waits until you've settled**: the note only comes up after 30 seconds in a zone
    without a break, so passing through, a zeppelin leaving and the game's flickers between
    zones don't bring it up.
## 0.35.373

- **Fixed: the stutter in the first seconds after the game loads.** It was Flow's own
  self-tests. They ran 8 seconds after every login, spread over frames since 0.35.336, but
  they're about 3 seconds of work and single tests take half a second, which no spreading can
  cut up: the log showed 17 to 21 frames of 150 ms or more after each login, the longest near
  600 ms. They no longer run by themselves after login, for anyone. `/flow test` still runs
  them when you ask.
- **Players no longer pay for them at logout or `/reload` either.** The diagnostics ran every
  test as you logged out, about 3 seconds each time. Only a developer install does that now.
- **Lite mode covers raid groups and battlegrounds.** Flow already eased off inside a dungeon
  or raid and in a boss fight. Now also whenever you're in a raid group, wherever you are, and
  in a battleground or arena. And it eases off more:
  - the route is gathered at most once every 20 seconds, however many quest and bag events
    arrive (each gathering is about 60 ms of work);
  - the arrow and minimap run at 2 a second, the map and tracker every 2 seconds, the meters
    once a second; trips aren't timed.
  Your buttons, the rotation, the meters and your bags run as always. `/flow perf` says
  whether it's on and why; Flow Settings, In a group, "Ease off in raids, dungeons and
  battlegrounds" turns it off.
- Fixed a self-test that failed while you were on a custom route.
## 0.35.372

- **"Go here next" works on a step across the sea.** Those steps are locked rows (they can't
  be walked to), so the entry was greyed out. Now picking one adds its quest line to your
  custom route and makes its zeppelin or boat your next step; Flow says so in chat. In the
  Flow Tracker's and the Flow Router's right-click menus, and on the step's card.
- **The crossing comes first when you're standing next to it.** It was always planned after
  everything left on your continent, wherever you were, so in Orgrimmar with steps waiting in
  Silverpine the route still sent you back out first. Now, within about 800 yards of the
  tower or dock:
  - with your hearthstone ready (the way back is one cast), the crossing is the next step;
  - without it, the crossing is planned with the rest by its distance;
  and far from it, it still waits until you've finished here. The step's details say which.
## 0.35.371

- **Flow Improvements' link button says what it does.** Hovering it now reads "Add to custom
  route" at the top, then the step on its own line, then the explanation: its quest line
  becomes your route, with any lines you added before. A step that's already on your custom
  route says so, and one that can't be walked to from where you are says "Open the step" and
  why it isn't added.
## 0.35.370

- **Quest levels beside steps follow the game's map filter.** The level in brackets after a
  step's number ("3 [16]", in the Flow Tracker, the Flow Router, the world map's pins and a
  step's tooltip) now goes by the game's own **Show quest levels**: untick it in the map
  filter and the brackets are gone from Flow too.
- **And they're coloured by what the quest is worth to you**, while the game's **Quest
  difficulty color** is on:
  - **red**: 5 or more levels above you; **orange**: 3 or 4 above (hard);
  - **yellow**: about your level, full XP; **green**: a few levels below, easy and still full XP;
  - **olive**: 6 to 9 below, the XP is dropping; **grey**: 10 or more below, next to no XP.
  A step's tooltip says it in words ("Level 16: well below you: the XP is dropping").
- Show quest levels is read from the game for certain. The name of the colour setting
  couldn't be checked from outside the game: Flow looks for it under the names it's likely to
  have, and `/flow questlevels` says which it found. If it finds none, levels stay coloured.
## 0.35.369

- **New: the route takes you to the zeppelin or the boat.** Steps on another continent were
  only locked rows with a sentence about how to cross. While any of your steps wait across the
  sea, the route now has a step for the crossing itself: "Zeppelin to Undercity (3 steps wait
  in the Eastern Kingdoms)", with the arrow leading to the boarding place. Flow picks the
  crossing that makes the whole trip shortest: from where you stand to the tower or dock, plus
  from where it lands to the nearest of those steps (Undercity for Silverpine, Grom'gol for
  Stranglethorn, the Ratchet boat when that's nearer). It's planned after what's left to do
  here; on a custom route whose quest line continues across the sea, it's the step you're
  led to. It works the same way coming back.
  - Horde: Orgrimmar to Undercity, Orgrimmar to Grom'gol. Alliance: Theramore and Auberdine to
    Menethil Harbor. Anyone: Ratchet to Booty Bay.
  - The boarding places are Classic's, so they may be a little off on WoW: Forever: the first
    time you cross near one, Flow corrects it from where you actually stood and landed.
  - Route includes has a tick, "Crossing to another continent"; `/flow crossings` lists them.
## 0.35.368

- **New: your gear sets as icons on your bags.** On top of the bag window, just left of the
  Flow Banker tab, there's now a small icon for each of the game's equipment sets (up to
  twelve), each with the set's own picture. Hover one for its name and how much of it you're
  wearing; click it to put the set on. The one you're wearing has a gold edge. Out of a fight
  only: in one the game swaps weapons at most, and Flow says so. Flow Settings, On your
  screen, "Gear set icons on your bags" turns them off.
## 0.35.367

- **Fixed: the arrow vanished after clicking a line in Flow Improvements.** In 0.35.358 that
  click made a custom route of the line's step. For "First Aid 141 of 150" that step has no
  place Flow can take you to, so the custom route was empty: no arrow, nothing in the Flow
  Tracker. Now:
  - a line is only added to your custom route when its step can be walked to from here; for
    one that can't, the click just opens the step, as it did before;
  - if a custom route ever has nothing you can do from where you are, your usual route shows
    again and the bar under the Flow Tracker says the custom route is waiting (click it to
    clear);
  - a profession step you picked is on the main arrow, not the faint profession one.
- **Fixed: Flow Improvements lost its link buttons while you were on a custom route** (Cure
  Poison and Aquatic Form had none). The steps a custom route sets aside can still be opened
  and added from there.
## 0.35.366

- **The Flow menu shows which section you're in.** Pointing at a folded section (Order, Route
  includes, Steps...) pops its entries out beside the menu, and the row's highlight went out
  the moment your mouse moved over to them. The row now stays lit, in orange, for as long as
  its pop-out is open, also after you set a tick in it.
## 0.35.365

- Fixes from the review of pull requests 23 to 28:
  - buying an item back from the vendor's own Buyback tab said "that item bought back"; it
    names the item now;
  - the world map's zone card shows fish names in your game's language where the game has them;
  - a paladin's own seal cast is noticed on this client too (it relied on a call WoW: Forever
    doesn't have).
- Known limit, not fixed here: the paladin's "seal by your talents" reads talents the classic
  way, which WoW: Forever doesn't offer, so on this client the automatic seal goes by your
  role (tank: Fury, otherwise Righteousness) until you pick one in Settings or with `/flow seal`.

## 0.35.364

- **Zone info when you hover the world map.** On the Kalimdor and Eastern Kingdoms maps, the zone
  under the cursor shows a small card in the map's top left corner: its name, level range (coloured against your
  level: red well above you, orange a little above, yellow your level, green easy, grey outgrown)
  and the fishing skill its waters need, in light blue ("130 (205)": some need more). With
  nothing hovered it shows the zone you're in, in the same corner. Settings "Zone info when hovering the world map" and "World map: your
  zone's info without hovering". Ranges from the Classic zones-by-level list; fishing from the
  Classic fishing tables. Hold Shift for the fish a zone's waters give and how often
  ("Raw Brilliant Smallfish 54%"), from Wowhead's Classic catch records; zones with few records say
  "few catches recorded", and zones with almost none (Burning Steppes, Un'Goro) show no list.
  (Thanks, YourBIMpossible: pull request 24.)

## 0.35.363

- **Paladin seal by your spec, your choice, or the fight.** Automatic now goes by your talents:
  Retribution Command, Protection (or tanking) Fury, Holy in a group Wisdom, otherwise
  Righteousness. Settings, Easy keys, "Paladin seal" picks one for this character (also
  `/flow seal command`, `/flow seal auto`). Cast a different seal and Flow keeps that one until
  the fight ends.
  (Thanks, YourBIMpossible: pull request 23.)

## 0.35.362

- **Flow no longer sells crafting materials to a vendor.** Cloth, ore, bars, stone, leather, herbs and every
  other trade good that none of your professions uses, or that your skill has moved past (Rough Stone for a
  Blacksmith past 120), now gets the auction house mark instead, on WoW: Forever too, where Flow has no auction
  prices to go on. The reason says why, with the price when Flow has seen one. One that keeps coming back unsold
  says so, and still isn't vendored.
- **Buying something back from the vendor's own Buyback tab now stops Flow selling it again.** Only Flow's own
  "Buy back" button used to remember, so an item bought back from the tab was sold again on the next visit.
  (Thanks, YourBIMpossible: pull request 28.)

## 0.35.361

- **Solo, quests you can't do yet wait off the route.** A quest in your log that's 3 or more
  levels above you is held (listed, locked, "at level 19") until you're within 2 levels of it,
  unless every mob it needs is near your level; an elite one until you're 3 levels above its
  mobs. In a group they're routed as before. Settings, Finding your way: "Hold hard and elite
  quests while solo".
  (Thanks, YourBIMpossible: pull request 26.)

## 0.35.360

- **The profession arrow sends you for the recipe before its materials**, and no longer to a
  trainer or vendor on another continent: a recipe you don't have yet gets no "gather for it"
  steps until you've learned it.
  (Thanks, YourBIMpossible: pull request 25.)

## 0.35.359

- **Pointing at a Flow Tracker row lights its step on the world map again.** It only did on a
  click. Also: two self-tests that failed on a character with Blacksmithing past Rough Stone, and
  on how the game hands back a texture's points.
  (Thanks, YourBIMpossible: pull request 27.)

## 0.35.358

- **A custom route is now the quest lines you pick, and nothing else.** "Go here next" on a
  step (or its ^ in the Flow Router) used to put that step first and leave the other hundred
  on the route. Now it picks the step's **quest line**: its quest, the quests you still have
  to do before it, and the quests that follow it, to the end of the chain. For a class quest
  that's the whole way to the spell ("Curing the Sick" becomes the line "Cure Poison"). Your
  route, the Flow Tracker and the Flow Router then show only that line's steps, in the best
  order; the next quest of the line is added as soon as you can pick it up.
- **Add more lines.** "Go here next" on another step adds its line, and so does the link
  button of a line in Flow Improvements (it also still opens the step). Two or three lines are
  planned together, by the shortest way through all of them. A trainer or a profession step
  can be picked the same way: a line of one.
- **Remove a step or a line.** Right-click a step of your custom route: "Remove this step
  and what follows it" ends its line before that quest (what comes before it stays);
  "Remove its whole quest line" takes the line out. A line whose quests are done leaves by
  itself, and when the last one is done the route goes back to Shortest or Most XP.
- **You can see you're on one, and leave with a click.** A bar under the Flow Tracker says
  "Custom route: Cure Poison + Aquatic Form" (hover for the lines); click it to clear. The Flow
  menu has "Clear your custom route" at the very top while you're on one. Picking Shortest or
  Most XP clears it too. `/flow focus` lists your lines.
- **The Warsong Reports and quests like it get a place.** Its three "updates" are handed over
  by people the quest data lists for the quest as a whole, not for each objective, so Flow
  said "doesn't know where: first you need Warsong Report". Flow now sends you to those spots
  when a quest's objectives have no place of their own. (It isn't a battleground quest, so
  the Battlegrounds tick doesn't hide it.)
## 0.35.357

- **New: Battlegrounds in Route includes.** Battleground quests sat among your ordinary
  quests: the ones in your log as steps Flow can't place ("from battlegrounds"), the ones to
  pick up as trips to a battlemaster. They're now a tick of their own, "Battlegrounds (their
  quests)", **off until you tick it**: unticked, they're left out of your route, the Flow
  Tracker and the lists; ticked, they're all there again. A quest counts as one when the quest
  data files it under Warsong Gulch, Arathi Basin, Alterac Valley or "Battlegrounds", or when
  the step asks for a Mark of Honor.
- Hover any quest step, a battleground's too, for the XP it gives at your level ("XP: about
  1010 (full XP)", or "40% XP: going grey"): that line was already there, and the tick's
  tooltip now says so.
## 0.35.356

- **Flow Meters count damage taken, interrupts and deaths.** Right-click the meters: the
  second list can now show them, from the game's own counts, like damage and healing.
- **New: Flow Deaths.** Who died, and for each death a play-by-play: what hit them, who did
  it, how much, and the health left, oldest first, the killing blow last. Above it, what
  killed them, how much they took and who healed them; and a graph of their health over those
  moments. Hover a point on the graph and its line lights up; hover a line and its point does.
  Open it with a left-click on the meters while they count Deaths, from their right-click
  menu, or `/flow deaths`.
  It shows the game's own record of each death (this game gives add-ons no combat log to make
  one from), so it holds what the game kept: whether heals are in it, and how far back it
  goes, is the game's choice. **Not yet seen with a real death**: `/flow deaths` and the
  diagnostics say what the game's record holds, so the first death will show what's there.
## 0.35.355

- The README now covers everything added since 0.35.321: the auto-attack badge, opening from
  stealth, combo points on the nameplate, the arrow's stacked words and alignment lines, trips
  Flow learns, quest items in your bags, "Keep set for", Flow Banker's To sell and Take out,
  Flow Trader, Flow Improvements in colour, the one-line tooltip, and the new commands.
## 0.35.354

- For the maintainer, nothing in the game changes: `tools\save-prices.ps1` saves the day's
  public auction prices for WoW: Forever (TradeSkillMaster's public data: the region and each
  ruleset's auction house) into a folder beside the repository, a day a folder, so a price
  history builds up. One fetch a file a day; `-Summary` says what's saved.
## 0.35.353

- **New: a Buy button for what your route sends you to the auction house for.** "The route is
  telling me to buy 8 Dig Rats at the auction house ... a button that would search for that
  item right away, since it's part of my current objective." Open the auction house with such
  a step on your route and Flow Trader opens with it at the top: "8 x Dig Rat for your route".
  **Buy** looks it up, then you confirm and pay, as for any deal. Flow buys the cheapest, no
  more than the step asks for, at up to three times the price it last saw.
- **New: Take out does a bank step.** "The route was taking me to the bank to get the Mild
  Spices out ... a button that takes those things I need out of my bank." What a step has you
  fetch ("Get from your bank: 5 Mild Spices", a recipe you can learn now) is in Flow Banker's
  Take out list, marked "your route", and at the bank the window opens on that list: one click
  on **Take out**. What a step takes out isn't offered back in.
- **A probe for "above or below you".** The game gives add-ons no height, and its minimap
  arrows have no call behind them. The one thing that could tell is the game's own marker in
  the world for a tracked spot; at a reload it never had a frame to measure. Flow now watches
  it while you play and logs what it answers (`/flow height`), so the next diagnostics show
  whether an up or down arrow is possible at all. Nothing is shown yet.
## 0.35.352

- **New: Flow Trader.** When Flow reads the auction house's listings (it does when you open
  it, at most every 15 minutes) it now looks at every one for a deal:
  - **vendor**: listed for less than a vendor pays. Buy it, sell it to any vendor: a certain
    gain, usually small.
  - **resell**: listed at half or less of what the item has usually gone for when Flow looked
    (the middle of its price history, from at least four visits). Buy it and post it again: a
    guess. The auction house's 5% is taken off the gain shown; the deposit isn't, and it may
    not sell.
  The Flow Trader window opens with what it found (a Flow Trader tab on the auction house
  opens it too), the most gain first, each with a button. **Buy** looks the item up again,
  **Confirm** and **Pay** buy it: every payment is your click, Flow pays no more than the
  limit, drops the trade if the price moved, and spends at most a quarter of your gold on one
  trade (`/flow trader share 10` for a tenth). Only things Flow wouldn't keep for you are
  offered; what you buy comes by mail, and the Flow Seller or Flow Auctions sell it on.
  `/flow trader`; Settings, Loot and selling, keeps the window from opening by itself.
  **Not yet tried at a real auction house**: the buttons use the game's purchase calls, and
  the log records each step, so the first trade will show whether this client takes them.
## 0.35.351

- **Fixed: Flow Banker still took quest things out of the bank and then wanted them back in**
  (Half Pendant of Aquatic Agility, Incantations from the Nether, Spells of Shadow). The cause:
  with the books in your bags their quest is finished and handed in across the sea, so they go
  to the bank; in the bank, the game calls the quest unfinished again, a "collect it" step
  comes back on this continent, and Flow asked for them back out. Three changes, so it can't
  come back another way:
  - **A thing in your bank is a thing you have.** A step that only fetches something lying in
    your bank no longer counts as a step.
  - **Parked means parked.** A thing banked for a quest across the sea stays "waiting",
    wherever it lies and whatever the quest log says meanwhile, until you're on the continent
    its quest goes on on, or the quest has left your log. Nothing else brings it out.
  - **One move, not two.** Whatever its reasons say, Flow doesn't offer to move a thing back
    the way it just came until you've changed continent or reloaded. Your own choice for a
    thing is never held back.
  If where you are isn't known (a loading screen), nothing is moved for a quest either way.
  `/flow banker` lists what's parked and what Flow moved this session.
## 0.35.350

- **New: Flow learns how long your trips take, and plans your route by it.** Until now the
  route was ordered by the straight line between steps (or a flight, a gate, a travel spell
  where Flow knew one), so a cliff, a river or a winding road between two steps didn't count.
  Now every trip from one step to the next is timed: the seconds you were travelling (not
  fighting, not standing still), and whether you ran, rode or flew. Flow keeps your quickest
  for each pair of places, and the route uses it:
  - a trip you've made before costs what it took you;
  - a trip between two neighbourhoods you've crossed before is the straight line, stretched
    by how much longer such trips took;
  - anywhere else, the straight line, as before.
  A trip with a hearthstone, a teleport, a death or a long wander in it isn't kept.
  `/flow legs` shows what it has learned; Settings, Finding your way: "Learn how long my
  trips take, and plan by it". Nothing leaves your computer.
- [docs/FLOW-GRAPH.md](docs/FLOW-GRAPH.md): the plan for sharing those trips between players
  and for one optimised order through every quest in the game. A plan only: it lists what has
  to be decided before anything is uploaded anywhere.
## 0.35.349

- **The "Keep set for" ticks moved under your bags**, right below the money line. They were
  above the top edge, where the Flow Banker tab stands.
## 0.35.348

- **Fixed: Flow Banker took things out of the bank, then wanted to put the same things back.**
  Two causes, both from 0.35.344:
  - it took a quest's things out for any quest in your log, even one Flow can't lead you
    through (32 Raw Brilliant Smallfish for Stalk With The Earthmother), and then banked them
    again as a material you keep. Now a thing comes out for a quest only when Flow can lead
    you through that quest here, and the same list keeps it out of "To bank";
  - a thing banked because its quest goes on across the sea stopped counting as "waiting"
    once it had left your bags, so it was offered straight back out.
  What Flow keeps for later stays in the bank. Only what sells or auctions, or what a quest
  here can use now, comes out. `/flow banker` has a line that must read "taken out and put
  back: none".
- **To sell's bottom-left button is now "Reset to Flow's"**: it drops every sell or keep
  choice of yours (and buy-backs) at once, so Flow decides what sells again. "All my choices"
  there showed a list that read as "keep everything". One line is still flipped with a click
  and reset with a right-click.
- A self-test about the Flow Tracker failed whenever the tracker had a row when it ran; it
  expected pointing at a row to light the world map, which a click does.
## 0.35.347

- **Fewer Flow lines on a tooltip.** Hovering a quest item in a Flow Banker cell showed eight
  of them, most saying the same thing twice. Now:
  - **An item in your bags gets one Flow line**: what Flow does with it, whether it goes to
    your bank, and the reason that matters: "Flow: Keep, to your bank at the next visit: for
    your quest: The Power to Destroy...". (It was three lines; "vendors won't buy it; quest
    item" is left out when there's a real reason beside it.)
  - **A Flow Banker cell adds three lines**, not five, and leaves the item's own Flow line
    out: where it goes and why, why Flow keeps it, and the clicks.
## 0.35.346

- **New: Flow Improvements colours each line by how pressing it is.**
  - **White**: worth doing, nothing is lost by waiting.
  - **Yellow**: close to a limit, or important. A profession within 15 points of its cap that
    you can already train further ("Cooking 62 of 75: you can learn Journeyman Cooking now"),
    nearly full bags, training and upgrades.
  - **Red**: you're losing something until it's done. A profession **at its cap** ("Herbalism
    is capped at 75: learn Journeyman Herbalism"): every skill-up since is lost. Full bags
    with quest items to hand in: loot is being lost.
  The same colours are in the tooltip of the Flow Improvements button, and a line's own
  tooltip says what its colour means.
## 0.35.345

- **Fixed: a thing you clicked in Flow Banker's To sell disappeared, with no way back from
  there.** A click told Flow to keep it, and it left the list. Now it stays in To sell, marked
  "Kept: ... (your choice)", and the list works like To bank:
  - **click** a line to flip it: a thing that sells is kept, a kept thing sells;
  - **right-click** for Flow's own choice again;
  - **All my choices** (bottom left) lists every sell or keep choice you've made, also for
    things you don't carry now, to flip or reset the same way.
  Things you once bought back from a vendor are listed there too ("Kept: ... (you bought it
  back)"). The things you clicked before are back in the list as Kept.
## 0.35.344

"20 items in my bags are quest items, I can't carry anything." Looking at those bags: 11 of
the slots belonged to quests that were already finished, and two of those hand-ins weren't on
the route at all; 4 were for quests that go on across the sea; 3 were leftovers.

- **Fixed: a finished quest's hand-in could be missing from your route.** The route is planned
  from the 30 nearest steps, and with many quests to pick up nearby, a hand-in further off (two
  finished quests in Ratchet, 4 bag slots) never made it. While your bags are nearly full (4
  slots free or fewer), the hand-in of any finished quest whose items you carry now always
  stays on the route, comes early, and says what it gives back: "Turn in: Chen's Empty Keg
  (frees 3 bag slots)".
- **New: quest things you can't use here go to the bank.** Flow Banker now puts away the items
  of a quest whose next step is on another continent, and leftovers that wait for a quest you
  don't have yet. When a quest here can use one again, To sell lists it ("In your bank: ...
  (your quest: ...)") and Take out brings it back; the route's bank step counts it.
- **Fixed: Flow Banker wanted to bank what a quest in your log asks for** when it wasn't a
  "quest item" by kind (14 Earthroot for Gathering the Cure, the day before the hand-in).
- **A leftover whose quest is 15 or more levels away is sold**, when a vendor buys it (2 Small
  Furry Paws for a level 60 quest).
- **New: `/flow questbags`**: every quest thing in your bags and what clears it: hand in
  (finished), sell, bank, finish (in progress here), or "Flow can't place it". Flow
  Improvements says the first thing to do while your bags are nearly full.
## 0.35.343

- **New: your own "sell it" or "keep it" for any item**, the way you already choose "bank it".
  In Flow Banker:
  - **To bank** (the things Flow keeps): **Shift-click** one to sell it. The Flow Seller takes
    it at the next vendor, whatever Flow's rules say ("you chose to sell it").
  - **To sell**: **click** a line to keep that thing instead ("you chose to keep it"). A line
    that's there by your own choice is marked "Your choice:"; a click on it, or a right-click
    on any line, goes back to Flow's choice.
  - A thing you chose to keep (or once bought back) is undone with **Alt-click** in To bank.
  Tooltips say which clicks do what. Per character; `/flow banker` lists your choices. A thing
  vendors won't buy can't be chosen to sell.
## 0.35.342

- **New: "Keep set for" ticks at the top of your bags**, one for each of your specs (a druid:
  Feral (Cat), Restoration, Feral (Bear)). Ticked, Flow keeps gear that's better for that spec
  and what's in its set, as before. **Unticked, that gear is no longer kept**: it's sold,
  auctioned or disenchanted like anything else you don't need, unless a ticked spec wants it.
  The spec you level as is always kept. The keep reason now names the spec ("better for
  Feral (Bear)", "in your Restoration set"). Per character.
- **New: Build sets.** The button at the end of that row makes the game's own equipment sets
  (character window, Equipment Manager) for the ticked specs, named after the spec; ticking a
  spec that has no set builds it too. The game only saves a set from what you're wearing, so
  for a spec you aren't wearing Flow puts on what's better for it from your bags, saves the
  set, and puts your own gear back on (a few seconds, out of a fight only). `/flow keepsets`
  says how it stands; Settings, Loot and selling, hides the row.
## 0.35.341

- **New: "To sell" in Flow Banker**, beside To bank, In your bank and Auction prices. It lists
  what the Flow Seller takes at the next vendor or auction house, each with where it goes and
  why ("40 x Linen Cloth (vendor: your First Aid is past it)").
- **New: things in your bank that Flow would now sell come back out.** "Linen Cloth says
  sell, your First Aid is past it, but it doesn't take it back out of my bank." To sell lists
  those too, marked "In your bank"; at a bank, **Take out** brings them to your bags (as many
  stacks as you have room for) and the Flow Seller sells them at the next vendor or auction
  house. The route's bank step says so: "Bank: put 4 stack(s) away, take 2 thing(s) out to
  sell". Gear and quest items are never taken out, nor anything you chose to bank yourself.
- **Why Flow keeps a thing**: in To bank, a thing's tooltip now gives Flow's reason ("Flow
  keeps it: for First Aid: Wool Bandage"), not only whether it goes to the bank.
- **A bought-back item isn't kept forever any more.** "It says you bought it back before, so
  now Flow thinks I want to keep it forever, and that's not true." Alt-click it in To bank
  and Flow goes by its usual rules for it again (its tooltip says so). `/flow banker` lists
  what's on that list.
## 0.35.340

- **New: a quest's materials can be bought at the auction house.** "Gathering the Cure has me
  collect 5 Earthroot. Can't I just buy those?" When a quest asks you to collect something
  Flow has seen for sale at the auction house, buying it is a step too: "Buy 5 Earthroot at
  the auction house (about 6s): Gathering the Cure", at an auctioneer, once you can pay. It's
  optional, so it's on your route only while an auctioneer is close to your way (you're going
  for wool anyway). Whichever you reach first settles it: buy them and the collecting step
  goes; collect them and the buying step goes. The collecting step's details name the price
  as well. Settings, Finding your way: "Offer the auction house for a quest's materials".
- **Fixed: what a quest in your log asks for is kept from the first moment.** Flow keeps
  such items ("for your quest: Gathering the Cure"), but its list was only filled once a
  search through the upcoming quests had finished: a moment after login, and longer in a
  fight. Until then nothing was held back for a quest. Now your log's items count at once.
- The log names which of your own items a sale at a vendor sold (it only had how many), so
  "it keeps getting sold" can be checked after a reload.

## 0.35.339

- **Fixed: clicking the auto-attack badge beside the target button didn't turn auto attack
  off.** The badge listened for the release of the mouse button, and with the game set to act
  on the press ("cast on key down") a click that way does nothing. It now listens for the half
  of the click your game acts on. Turned off, auto attack stays off until you attack again:
  your next attack on the target key starts your swings, as every attack does.

## 0.35.338

- **The auto-attack badge shows the game's own Attack picture for your shape.** In Cat Form it
  showed Claw's picture, which is the very picture on the target button, so it looked like a
  second copy of that button. It now shows what the Attack button on your action bar shows:
  your weapon as yourself, the cat's or the bear's own attack in a form.

## 0.35.337

- **The auto-attack badge glows on the inside while auto attack is on**, the way the game's own
  buttons do when they're switched on: a yellow glow from the border inward that fades toward
  the middle (the game's own highlight, the one on the action bar's Attack button). The orange
  ring round the outside from 0.35.335 is gone.

## 0.35.336

- **Fixed: the freeze a few seconds after every login or /reload.** It was Flow checking itself:
  all of its self-tests (some 550) ran in one frame, 8 seconds after login, and the game stood
  still for over a second while they did. They now run a few milliseconds a frame, spread over
  a few seconds, with the same results. In a fight they wait.
- Flow now notes any frame that takes far too long in the first 40 seconds after login, and
  when it happened, so what's left of a hitch (Flow's or not) can be found.

## 0.35.335

- **Druid: Prowl is suggested before a pull.** In Cat Form, out of a fight, with an enemy
  targeted and you not prowling yet, the self button offers Prowl. Once you prowl, the target
  key holds your opener from stealth (Ravage, Pounce or Shred when you have them; Rake before
  that), and moves to your cat rotation when you hit. It isn't suggested with nothing targeted:
  prowling slows you, so it shouldn't be asked for while you travel.
- **The auto-attack badge pulses while auto attack is on.** The soft glow added in 0.35.327
  didn't show. The badge now has a ring that pulses on the same beat and in the same orange as
  Flow's other "this is live" marks; the weapon-coloured edge stays inside it.

## 0.35.334

- **Combo points on the nameplate are a bar in sections now, like the game's own bars.** In
  place of the separate squares: one bar right under your target's health bar (under its power
  bar when the nameplate shows one), as wide as that bar, with the game's bar texture and a dark
  edge, cut into five sections. It fills a section for each combo point, in the game's own combo
  point colour.

## 0.35.333

- **Your combo points on your target's nameplate.** A row of small pips under the nameplate of
  the enemy you have targeted, one for each combo point you can hold: the ones you have are
  lit gold, and all of them turn red when you're full. For a rogue, and for a druid in Cat
  Form. With no points yet the empty pips still show. It's on from the start; off in Flow
  Settings (On your screen) or with `/flow combo off`. The game needs enemy nameplates on for
  there to be one to draw under (the V key by default).

## 0.35.332

- **A quest item with nothing to click no longer gets a button.** On "The Stagnant Oasis" the
  Flow Tracker showed the Dried Seeds as a button, and clicking it did nothing: the seeds are
  used by clicking the fissure in the water, not the item. Flow showed whatever the game calls
  the quest's item; it now shows it only when the item has a use of its own (a horn you blow,
  a sampler you fill). The same goes for the target key's "use your quest item". `/flow
  questitems` says which quest items have no button, and why.

## 0.35.331

- **"Show on map" for a step in another zone: click it again and the map zooms out to where
  the step shows.** The first click opens the game's map, which always opens on the zone
  you're in. With the mouse still on the link, a second click now goes to the map's own bar of
  parent maps (World > Kalimdor > The Barrens) and the game turns its map to the nearest one
  both zones are on, usually the continent, where the step's dot is drawn. One more click on
  the zone, the game's own, and you're there. Flow still doesn't turn the map itself: that is
  what breaks the map's buttons in a later fight. With the map already open, the first click
  does it.
- **"Select in quest log": the second click is ready at once.** The first click opens the log
  with the quest selected; the next click on the same link opens the quest itself. You no
  longer have to move the mouse off the link and back for that. A small note says so.

## 0.35.330

- **Fixed: the alignment lines when you move Flow's buttons were wrong, and didn't say what
  they lined up with.** With the two buttons docked, the one you dragged was compared with its
  own docked partner, which moves with it: so a line always ran through the pair wherever it
  was, and it never settled on the middle of the screen. It was also compared with the edges
  of the arrow's frame, a box you can't see. Now the lines only use what's on screen and stays
  put: the middle of the screen, Flow's other button when the two aren't docked, and the middle
  of the arrow. A line to the middle of the screen runs right across; a line to another thing
  runs just from the button to that thing, and that thing is outlined in white while the line
  shows.

## 0.35.329

- **The route plans a visit to each group of a quest's mobs, not one spot a quest.** A kill or
  collect step used to count as a single stop at whichever of its spots was nearest. Ten boars
  aren't at one spot, so such a step is now planned as up to three visits, one to each of its
  nearest groups of spots, as many as what's left to get is likely to need (about four a
  group). Each visit is ordered like any step, so another quest's group or errand that lies
  between two of them comes in between, and the turn-in waits for the last visit. The step is
  still one line on your route; the arrow leads from group to group in the planned order. Flow
  can't see what's alive, so how many a group yields is a guess, and the plan is made again as
  you go. Off: Flow Settings, Finding your way.

## 0.35.328

- **Flight masters on the map: one pick, and point at a line for its flight.** Click a flight
  master and its lines go out, bolder than before: green where you can fly, red where you
  can't yet. Move the mouse onto a line, or just near it, and that line is drawn bolder still
  with the flight's time at its middle ("Crossroads to Camp Taurajo: about 1 min 20 s"), or
  what's missing. The next click, on any flight master or anywhere on the map, clears the
  lines. Picking a second flight master is gone: pointing does its job.
- **Right-click a flight master again to take the waypoint off.** A right click points Flow's
  arrow there, as before; a right click on the same one now removes that waypoint, and its
  tooltip says which of the two a right click will do.

## 0.35.327

- **Alignment lines while you move Flow's buttons.** Ctrl + drag the target button or the self
  button: when its edge or middle comes level with the middle of the screen, or with the edge or
  middle of Flow's other button or the arrow, a line shows there. Let go while a line shows and
  the button settles exactly on it: middle to middle, its top on the other's bottom, edge to
  edge. (The snap happens when you let go: the game doesn't let a frame be nudged while it's
  being dragged.) Off: Flow Settings, On your screen.
- **Druid: prowling, the key no longer says "Attack".** With an enemy targeted the key offered
  auto attack, which makes you swing the moment you're in reach and throws the opener away. The
  opener (or Rake, or Claw) starts your swings by itself, as every attack does, and does so
  again each time you attack after turning them off.
- **The auto-attack badge shows what you hit with, and glows softly when on.** A claw in Cat
  Form, a paw in Bear Form, your weapon otherwise; its edge is the colour of the weapon in your
  main hand. While auto attack is on, a faint glow breathes round it instead of the whole badge
  blinking. Click it to turn auto attack off or on, as before.

## 0.35.326

- **Druid: prowling, your key is your opener; the moment you attack it's your cat rotation.**
  In Cat Form with Prowl up, the target key holds the best opener you know (Ravage, then
  Pounce, then Shred; before those, Rake). When stealth breaks, the game itself moves the key to
  Claw and your other presses to their Cat Form spells, in the middle of the fight, the same
  way the key already follows a change of form. Ravage and Shred only land from behind the mob;
  the icon's reason says so. `/flow key test` lists what the key holds while stealthed.

## 0.35.325

- **From group to group in a quest's area.** A kill or collect step took you to the nearest of
  its spots, became a ring ("You're in the area"), and stopped there. Now the ring's line says
  how far the next group of spots is, and when you walk out of a group, or stand in one for 20
  seconds with no fight and nothing looted, the arrow points to the nearest group you haven't
  just worked: "Next group: 140 yd (Deviate Hides)". The next group can belong to another kill
  or collect step near the front of your route, so you work through several quests' mobs on
  the way instead of finishing one and walking back. A worked group rests for five minutes.
  Flow can't see what's alive, so a group may be empty when you arrive; standing there a moment
  sends you on. Off: Flow Settings, Finding your way. `/flow hop` lists the groups.

## 0.35.324

- **The target and self buttons' small icons run toward the side of the screen the button is
  on.** In the left half of the screen they go off to the left, as before; move a button into
  the right half and they go off to the right instead, biggest nearest, bottoms level with the
  button. Each button goes by where it is; docked, the two swap together as one mirrored block.
  What sat on the other side (the key's name when docked, the auto-attack badge) swaps over, so
  nothing lies under the icons.

## 0.35.323

- **The arrow's lines of text are stacked by length, like a triangle pointing at the arrow.**
  The step's name, the distance line, the profession arrow's line and the party and dungeon
  lines all sit on one side of the arrow now, the shortest next to it and the longest furthest
  away. With the arrow in the top half of your screen they're above it; in the bottom half
  they're below it. If the arrow sits so close to the top edge that the lines wouldn't fit above
  it, they go below instead, so nothing runs off the screen: drag the arrow down a little
  (Ctrl + drag) to get them above.

## 0.35.322

- Fixed: quest rewards got neither the green arrow nor the gold coin when one choice was an
  upgrade for another spec only. "The Disruption Ends" offers a Binding Girdle (better for
  healing, not for the cat you level as) and a mail Cinch Belt you can't wear that sells for
  more: the coin waited for nothing to be better for ANY spec, and the arrow is only for the
  spec you level as. The coin now goes on the one that sells for most whenever nothing is an
  upgrade for the spec you level as; the spec marks still show the girdle's healing arrow.
- **Click flight masters on the map.** Click one and lines go to every other flight master
  on the map: green where you can fly (you have both flight paths), red where you can't yet.
  Click another and the line between them is drawn bold, with the flight's time at its middle
  (your last flight of it, or Flow's estimate: "Crossroads to Camp Taurajo: about 1 min 20 s"),
  or what's missing ("learn the flight path at Bragok first"). Click a third and it takes the
  second's place; click one of the two again, or anywhere on the map off them, to clear. A
  flight master's tooltip says the flight from the one you picked. Right-click one to point
  Flow's arrow there (a left click did that before, which is why a "selection" seemed to stick:
  it was your next step's flight).

## 0.35.321

- **Leaving junk behind: a skinner is told, instead of Flow working round it.** 0.35.320 took
  the junk from beasts so they could be skinned; that's gone. A corpse can only be skinned once
  nothing is left on it, so now Flow just says so: turn "Leave junk behind when looting" on
  while you have Skinning and a line in chat tells you, with how to turn it off (`/flow loot
  junk`); if it was already on, you're told once. The setting's tooltip says it too. The note
  by your cursor and the corpse that stays open the second time stay as they were.

## 0.35.320

- Fixed: with "Leave junk behind when looting" on, a corpse you'd looted opened and shut at
  once, every time. Flow takes everything but grey items and closes the window when only junk
  is left; the junk keeps the corpse sparkling, so you open it again, and Flow shut it again
  before you could take anything. Now it closes the window only the first time it looks at a
  corpse: open it again and the window stays, to take what you like by hand. When it closes, a
  short note by your cursor says why: "Flow left the junk: Thin Black Claw (open it again to
  take it)"; the first time in a session, a line in chat too. An item whose quality the game
  hides is taken, never left as junk. Each corpse's take is in the diagnostics' log.
- **Corpses you'll skin are emptied, junk and all.** A corpse can only be skinned once nothing is
  left on it, so leaving the junk kept you from skinning. From a beast or a dragonkin while you
  have Skinning, Flow now takes the junk too; the Flow Seller sells grey items at your next
  vendor. Junk is still left on mobs you don't skin.

## 0.35.319

- **Mobs your professions want are marked.** The route's "Loot Kodo Meat" and "Loot Strider
  Meat" steps are along the way, never a stop of their own, and nothing marked their mobs, so
  it was easy to walk past them. Now each mob that drops it has that profession's icon over its
  nameplate (Cooking's for meat) with your count ("0/8"), beside any quest marks, and its
  tooltip says "Flow: loot Kodo Meat for Cooking, 0 -> 8". The count follows as you loot.
- **Which spells take you out of a form** (druid). The game doesn't say it of a spell, so Flow
  watches your casts: cast a spell in Bear or Cat Form and Flow notes whether you stayed in it or
  were shifted out. The spell's tooltip, on your bars and in the spellbook, then says "Flow:
  takes you out of Bear Form" or "Flow: keeps you in Bear Form and Cat Form"; one Flow hasn't
  seen cast in a form says so. A form's own abilities (Maul, Claw...) say so from the start.
  `/flow forms` lists everything seen. Kept for your account, so your other druids know it too.

## 0.35.318

- **Loot rolls show their marks on the item.** The green upgrade arrow was drawn under the
  item's picture on the roll window, so it never showed. Now Flow's marks sit on top of the
  picture, as in your bags: the big green arrow and how much better for an upgrade; otherwise
  what Flow would do with it (the gold coin to vendor it, the auctioneer's mark, DE to
  disenchant); and the spec marks along the bottom (up, down or the same, per spec). The line
  above says it too: "Flow: not an upgrade: Greed, then vendor it". An item that binds when
  picked up never gets the auction mark. The diagnostics' log says which part of the roll
  window the marks went on.
- **The target button blinks red while Maul waits for your next swing**, as the game's action
  bar does: the same red, on the bar's beat. When the button shows another spell, Maul's own
  small picture blinks at its top right. (Other classes' swing spells are one line in their
  class files.)
- Fixed: a self-test from 0.35.316 expected "18.5k XP" where Flow rounds to "19k".

## 0.35.317

- **Bag icons: what Flow will do top left, what the item is top right.** The auctioneer's mark,
  the gold coin (sell) and DE (disenchant) move to the top left, with the (o) for your step's
  item and the bank icon: everything about what happens to the item is in one corner. The top
  right is for what it is: a quest item's "!", a profession's icon for its materials and tools.
  Each corner shows one mark. (For add-on authors: every mark is now a `bagMark` registration
  whose group, "action" or "kind", decides its corner; docs/ARCHITECTURE.md.)

## 0.35.316

- **You pick your questing zones; Flow no longer picks for you.** Until now every zone was on
  the route unless you unticked it, so quests to pick up anywhere around your level pulled you
  into zones you hadn't chosen. Now the route takes quests only in the zones you've ticked in
  the Flow Router (Route, Zones). Your first zones are the one you're in and those where the
  quests in your log are (a zone you'd unticked before stays out). Kept per character: an alt
  has its own. A trainer, vendor or flight master is still wherever it is.
- **The Zones list shows every option, with what it holds.** Your zones first, then the zones
  with quests for your level, each with its levels and how many steps or quests to pick up. A few
  are marked "suggested". Hover a zone for: your steps there, quests to pick up and about how much
  XP, where the quest givers stand (all in one place, or in how many), how far apart the quests'
  mobs are ("about 30 yd apart, close together"), mob levels, elite quests, class quests there,
  and what you could gather. The separate "Where next" lines are gone from the menu (it's all on
  the rows now); `/flow where` still lists them in chat.
- **A note when you're in a zone you haven't picked.** A bar at the top of the screen, its edge
  pulsing orange for a few seconds: "You're in Stonetalon Mountains: not one of your questing
  zones", what it holds, and **Quest here** (one click: it becomes one of your zones) or **Not
  now** (until you leave and come back). Not on a flight, in a dungeon or in a fight; Ctrl-drag
  moves it. Off: "Say when you're in a zone you haven't picked" in Flow Settings (Finding your
  way). The Zones list also has "Quest in the zone you're in".

## 0.35.315

- **The Flow Seller sells your junk first, really.** Flow used to ask the game to sell
  everything in the same instant, and the game didn't always finish them in that order: some
  junk went last and pushed your own items out of the vendor's buyback tab, so "Buy back"
  offered items that were gone. Now each item is sold and Flow waits until it has left your
  bags before the next: all the junk, then the rest, so your own items are the last 12 sold.
  The Sell button says "Selling... 5 left" meanwhile. The "Buy back" list shows only what the
  vendor's buyback tab still holds. Bags are tidied and gear repaired once the selling is done.
- **Ctrl moves the target and self buttons again**, more reliably: Flow now watches Ctrl
  itself as well as waiting for the game to say a key changed, and one button's handle can no
  longer keep the other's from showing. Docked, Ctrl-dragging the self button moves the pair
  (it used to do nothing). If it still won't move, Flow's diagnostics now say what lay under
  your mouse when you pressed Ctrl.
- **The Flow Router button points the game's way.** Its arrow now matches the quest log button
  beside it: right while the list is closed, left while it's open. The button shows a little
  route list in the route's colour. A click opens the list even if drawing the route on the
  map runs into trouble (that's noted for the diagnostics).
- Fixed: two spots where Flow read a value the game hides (a loot name, and a check of what
  lies over the self button that ran every half minute) and was logged as tainting the game's
  own windows. The check over every frame now only runs when you ask: `/flow selfbutton why`.
- Fixed: the self-test for the docked self button expected it at the target button's size; it
  has had a size of its own since 0.35.253.

## 0.35.314

- **Flight masters on the world map.** A new Flow button on the world map, above the route
  on/off button, shows them (click again to hide them; it's off until you click it):
  green rings for the flight paths you have, light blue rings for the flight masters whose path
  you don't have yet (free: talk to them once; the same colour as the route's "Learn the flight
  path" steps), and, in the route's colour joined by a line, the flight your next step is
  quicker by ("Fly from here", "Land here: next step"). Hover one for the flight master's name
  and what it's for; click it to point Flow's arrow there. Also "Flight masters on the world
  map" in Flow Settings (Finding your way). Flight masters you don't have yet are shown for the
  continent you're on.

## 0.35.313

- Fixed: two of Flow's self-tests failed at login after 0.35.311 (the red line in chat). The
  Zones section's quick choices are now **Select all zones** and **Select no zones** (Route
  includes already had a "Select all", and no entry may be in the Flow menu twice), and a test
  no longer trips over the line above them.

## 0.35.312

- **Your next step's flight master is ringed on the flight map.** Open a flight map and the
  flight master that lands you nearest your next step (the one the arrow points at) gets a
  slowly turning ring of dots in the route's colour, with the step's name under it ("Flow: Turn
  in: The Ashenvale Hunt"). Nothing is ringed when the step is about as quick to walk to from
  the flight master you're standing at. The ring takes no clicks: click the flight master as
  always. Off: "Ring your next step's flight master on the flight map" in Flow Settings
  (Finding your way).

## 0.35.311

- **Finish the zones you pick first.** In the Flow menu, Order's "Finish the area you're in
  first" is now **"Finish the selected zones first"**: tick the zones you want under Zones, and
  the route does their quests first and the other zones' after them (nothing is left out). The
  Flow Tracker says "Finishing The Barrens and Stonetalon Mountains first", and a waiting step
  says "(Ashenvale, after your zones)". Off (as before): an unticked zone is left out of the
  route. Also in Flow Settings (Finding your way). The 300-yard "Finish the area you're in
  first" is still there, in Flow Settings.
- **Under the zones, a line and three quick choices:** Select all zones, Select no zones and Current zone
  only, to start a choice and then tick the zones you want. `/flow zones all | none | here`,
  and `/flow zones first` turns the option on or off.

## 0.35.310

- **Spell levels come from your trainer, not from Classic's list.** Flow read your class
  trainer at every visit and kept what it said, but used it only to drop spells a trainer
  doesn't have. Its levels still came from Classic, so it said "Rake: after Cat Form" at level
  20 when WoW: Forever's trainer teaches Rake at 24 (Claw at 28, Prowl at 40, Shred at 20). Now
  the level a trainer first lists a spell you don't have puts Flow's list right, at once and
  from what Flow already saw. `/flow facts` shows what was put right.
- **A class quest's steps say which spell they're for:** "Turn in: The Principal Source (for
  Cure Poison)". On WoW: Forever some spells come from a class quest instead of the trainer
  (Cure Poison, Cat Form), and the route only showed the quest's name.
- Shared facts (`/flow places share`, `tools/share-facts.ps1`) carry these first levels too, so
  one player's trainer visit puts the levels right for everyone.

## 0.35.309

- **Locked steps say more in their row.** A step across the sea names the zone: "in Silverpine
  Forest", and the steps waiting on it "after Silverpine Forest" (they said "overseas" and
  "waits for a step overseas"). A quest step Flow can't place because it needs something first
  that nobody knows the place of now says what: "needs Raw Brilliant Smallfish" (Stalk With The
  Earthmother) or "needs 4 things first" (Traditions of the Bluff, with the four listed on its
  card), instead of "no known spot".

## 0.35.308

- **`/flow audioreset` brings WoW's sound back.** When your speakers go away and come back (a
  monitor's speakers vanish while the screen sleeps, or while you're on Remote Desktop), WoW
  sometimes stops its sound to follow them and never starts it again: the game is silent while
  everything else plays, and its Audio settings show only "System Default". The command
  restarts the game's sound without restarting the game.
- **Flow does it by itself, too:** a few seconds after the game says your speakers changed,
  Flow restarts the game's sound once things settle. The sound may cut out for a moment. Off:
  "Restart WoW's sound when your speakers change" in Flow Settings (More).

## 0.35.307

- **Money reads at a glance, the same everywhere.** A step held back for money said "needs
  13552c". Every price Flow shows is now about three figures in its biggest coin: 52c, 5.52s,
  69.6s, 1.36g, 13.6g, 124g. That's the route ("needs 1.36g"), the Flow Seller, repairs, the
  trainer list, mount savings, auction prices, Flow Prices and the Flow Banker. (Most of these
  showed plain copper before: the game's coin text isn't there in WoW: Forever.) Prices are
  rounded to the nearest, and a price typed for `/flow ah watch` still reads "1.36g".

## 0.35.306

- **"Show on map" and a step in another zone: finding out what the game allows.** Flow still
  can't turn the game's map to the step's zone itself (an add-on doing that breaks the map's own
  buttons in a later fight). It could pass your click to one of the game's own controls that
  does, if WoW: Forever has one. `/flow buttons` (and the diagnostics) now list the map's
  controls for other zones, and say what the map did after the last click Flow passed to a
  quest's line in the log. Nothing changes on screen yet.

## 0.35.305

- **The ring of dots on the minimap is turned 22.5 degrees.** A dot sat straight above and
  straight below your next step's spot, over the game's little up and down arrows. Two dots now
  flank the top and two the bottom, and the arrow shows in the gap between them.

## 0.35.304

- **Bag items for the auction house show the auctioneer's mark** instead of the letters "AH".
  (A game without that picture keeps the letters.)
- Fixed: the arrow's long second line still sat under the step's name. The change in 0.35.302
  never took effect (Flow's own self-test said so at login); it does now.

## 0.35.303

- **Flow's menus widen for long lines.** The dungeon run's details (click the line under the
  arrow) ended in "..." ("You're missing 1 quest (to pick up..."). Every Flow menu is now as
  wide as its longest line needs, up to about two and a half times the old width. A line longer
  than that still ends in "...", and pointing at it shows all of it.
- For an up/down mark on the arrow: `/flow api` (and the diagnostics) now say whether this game
  has its own marker in the world for a tracked spot, which is the one thing that could tell
  above from below. Nothing is shown on the arrow yet.

## 0.35.302

- **The arrow's long line sits above the arrow.** A line such as "2166 yd (to the flight
  master: fly Thunder Bluff, Mulgore to Crossroads...). Hearthstone is about 3 min quicker" ran
  across half the screen under the step's name. Long lines are now above the arrow, wrapped; a
  short one ("184 yd ~40s") stays where it was.
- **The teleport or hearthstone picture by the arrow no longer looks like a button.** It's
  round, smaller and a little see-through, like a mark on a map. Clicking it still opens the
  arrow's details, as clicking the arrow does; your Flow key is what casts it.
- **Recipes say what to do with them.** A pattern or recipe for a profession you don't have:
  the auction house when it's worth it there, otherwise a vendor. For one of your professions:
  learn it now, keep it until your skill reaches what it asks, or let it go when you already
  know it.
- **A quest item's tooltip names the quest in your log it's for**, so you can see which quest
  to finish to get it out of your bags. `/flow leftovers` lists them all.

## 0.35.301

- **Flow Prices: an item's auction price over time, as a chart.** Alt + click an item (bags, a
  chat link, the auction house), click a line in Flow Banker's "Auction prices", or type
  `/flow price <item>`. The chart shows the cheapest buyout (each) Flow saw at each visit to the
  auction house, with time to scale: two scans an hour apart sit close together, a week without
  one is a long stretch. Hover a dot for its price and when. Above it: the price now, the
  lowest, highest and average, and how it moved from the first look to the last.
- Flow now keeps up to 48 points of history an item (it kept the last 8 looks); the looks it
  already had start the chart. A long history thins at its far end instead of losing it.
- The Alt + click can be turned off in Flow Settings, under "Loot and selling".

## 0.35.300

- **A bank icon on what goes into your bank.** Items in your bags that Flow Banker will put
  away at your next bank visit now show a small bank icon in the top left corner, and their
  tooltip says so. It's the same list the Deposit button uses, so a choice you make in the
  Flow Banker (carry this, bank that) changes the icons too.

## 0.35.299

- **"Steps on the map" is now just "Steps"**, in the arrow's menu and in Flow Settings. It
  chooses the same thing as before: how many steps the world map and the Flow Tracker show.

## 0.35.298
- **Where next.** `/flow where` lists the zones with the most to do at your level: for each,
  how many quests you could pick up there (that you haven't done, for your race and class,
  around your level), their levels and about how much XP they'd give you, how many are class
  quests, what you could gather there with your profession (or the skill its herbs ask for),
  and whether it's on another continent. Most XP first. The top five also show in the Flow
  menu's Zones section, under the zones your route already covers. It doesn't choose for you,
  and it doesn't know how close together a zone's quests lie or how long the trip takes.

## 0.35.297
- **Cat Form's quest is found in the quest data, and so is Cure Poison's.** For a spell your
  trainer doesn't have, Flow now takes the class quest chain that starts at that spell's level
  from the quest data and treats it as the spell's class quest: its step is always on your
  route, the spells that wait for it (Rake, Claw, Prowl, Shred) link to it, and Flow
  Improvements says where you are in it ("Get Cat Form (level 20, class quest: "The Great
  Cat Spirit" is in your log)"). A form ranks above ordinary training there.
- A self-test put right after the tooltip's new mob lines.

## 0.35.296
- **A spell your trainer doesn't have points at your class's quests.** Flow said "Rake: after
  Cat Form" and nothing about getting Cat Form: its list had Cat Form at the trainer, and on
  this game the trainer doesn't have it. Flow now looks through the quest data for the quests
  that are only for your class, and when a spell isn't at the trainer and has no quest Flow
  knows, Flow Improvements says so and names the class quests you haven't done, with a link
  to the first one's step. A new form ranks above ordinary training. `/flow classquests`
  lists them all.
- **A leftover quest item links to its step.** "Sunscale Feather ... The Angry Scytheclaws"
  now opens the step to accept that quest, or, while an earlier part is still in your log,
  that quest's step.
- A self-test of the move note put right.

## 0.35.295
- **A step's tooltip in short lines.** Its details wrapped into a narrow column ("Devouring
  Ectoplasm, level 16-17: drops it 100% of the time" over two lines, six times). Each mob is
  one bullet now ("- Devouring Ectoplasm (16-17): 100%") under one heading, bullets and short
  lines are never wrapped, and the hints at the bottom are one a line.
- **Dungeons say "3 of 5".** In the Dungeons list a run reads "Wailing Caverns: 3 of 5" (done,
  out of all its quests) so it no longer runs off the menu. Hover it for each count on its
  own line: quests completed, the ones you're on, the ones you're missing, any that start
  inside, and the total. The line under the arrow reads "Dungeon route: Wailing Caverns, 3 of 5".

## 0.35.294
- **The professions card no longer pops up to train the next tier.** It appeared at login, on
  a new level and in towns whenever a tier was ready ("Train the next Skinning tier"), with
  "Choose others...". Training a tier is already a step on your route and a line in Flow
  Improvements. The card now pops up only for a main profession you've still to learn while
  you have fewer than two, and when what Flow suggests for your class changes (then the
  picker opens). The Flow Professions button on the profession window still opens it any time.

## 0.35.293
- **Your quests by zone, and leaving a zone out.** The Flow menu has a "Zones" section: each
  zone where you have quest steps, with how many and their levels ("Stonetalon Mountains: 6
  steps (2 to accept), levels 17-22"). Untick a zone and the route stops taking you there:
  its quests stay in your log and come back when you tick it again. `/flow zones` lists them;
  `/flow zones off stonetalon`, `/flow zones on stonetalon`, `/flow zones all`. Only quest
  steps count: a trainer or a vendor in a zone you've left out is still used.

## 0.35.292
- **The target button always names its spell.** The line over the icon now always says what
  the press casts, by name ("Wrath"), and who it's for when that's someone else ("Regrowth on
  Beryl"). Hold a modifier and it changes to that modifier's spell ("Moonfire"), without the
  "CTRL + key:" in front. Before, an ordinary spell had no name at all, and 0.35.287 had
  taken the name away while a modifier was held.

## 0.35.291
- Self button: the diagnostics (and `/flow selfbutton why`) now say whether presses came by
  mouse or by its key, what it's set to cast, and every frame that takes clicks and lies over
  it, to find out why a click on it doesn't cast.

## 0.35.290
- **A step that needs something from another continent waits for it, and says where.** "Trial
  of the Sea Lion" sent you to the shrine with half the pendant: the other half is across the
  sea, so its step wasn't on your route, and nothing held back the steps that need it. Those
  steps are now listed as waiting, with what comes first, the zone and continent it's in, and
  how to cross: "first: Trial of the Sea Lion: Get Half Pendant of Aquatic Endurance. That's
  in Silverpine Forest, Eastern Kingdoms. Zeppelin from the tower outside Orgrimmar...".

## 0.35.289
- **Hovering a step in the Flow Router shows that step alone.** The map used to add the step
  before and the step after, muted, with the lines between them ("from" and "to"). Now it's
  only the step you point at, with its areas.
- **"Show on map" says which zone a step is in.** When the step isn't on the map that opens,
  a line across the top of the map says so: "This step is in The Barrens: right-click the
  map to zoom out, then click The Barrens." Flow can't turn the game's map to another zone
  itself: an add-on doing that breaks the map's own buttons in a later fight.

## 0.35.288
- **Cooldowns on the small icons, in a fight too.** The icons beside the target button and the
  self button showed a cooldown number only when Flow could read the time, and in a fight the
  game hides it, so they showed nothing there. Each small icon now has the game's own
  cooldown sweep and countdown, as the big icon does: it darkens and counts down while the
  spell or item is cooling.

## 0.35.287
- **No "CTRL + key: Moonfire" line over the target button.** While you held a modifier that
  line was written over the icon. The modifier is already shown by the key bind ("CTRL +")
  and the picture says the spell, so it's gone. A Flow Action still says what the press does,
  and a buff or heal for someone still says who it's for.

## 0.35.286
- **Trails remember how long each stretch takes.** Flow learned where you walk, not how
  long it took. Each stretch now keeps the quickest you've covered it, and when two known
  ways lead to a step the arrow takes the one you got through faster (a road over a swim),
  not just the shorter line. Time you spent standing or fighting isn't counted. It starts
  from what you walk from now on; trails learned before are used by their length, as before.
- **A full trail network thins itself.** A continent holds 6,000 trail points, and once full
  Flow learned nothing new there. When it's nearly full, points in the middle of a straight
  run are taken out and their neighbours joined, so the same ground takes fewer points.
  Corners, forks and points inside caves and buildings stay.

## 0.35.285
- **A "banker" who isn't a bank is learned as not one.** Flow kept sending you to bank at the
  Crossroads, where an NPC is titled a banker but opens no bank: the quest data marks them as
  one. Flow can't know better until you talk to them. Now, when you talk to someone the quest
  data calls a banker and no bank opens, Flow notes it, says so, and stops sending you there
  (for all your characters). If a bank does open there later, the note is dropped.
- **Gathering for the zone you're in waits behind your quests.** "Herbalism 35 -> 50
  (Mageroyal here needs 50)" was a step like any other and could come first. It's optional
  now: the route takes it in when it's near the way you're going, and the minimap still
  shows the herbs. When your route is about to take you to another zone whose herbs are
  beyond you, gathering comes before you leave, as a proper step.
- Two self-tests put right (a class quest already in your log; the quest item row).

## 0.35.284
- **Flow windows, Flow Meters: the tick means "always shown".** It's just "Flow Meters" now
  (no "(right-click...)"). Tick it and the meters are on and always shown, also if they were
  hidden or off. Untick it and they show as before (in a group, or in combat). "In combat"
  and "in a group" are chosen by right-clicking the meters themselves, and with those the
  tick is off.

## 0.35.283
- **Before you leave a zone, the next one counts for your gathering skill.** When your next
  step is in another zone and something grows there that your skill can't gather, reaching
  that skill is a step now, here, before you go: "Pick Peacebloom or Silverleaf: Herbalism
  35 -> 50 (Mageroyal in The Barrens needs 50)". Until now Flow only noticed once you were
  already standing among herbs you couldn't pick.

## 0.35.282
- **A material nothing drops or sells becomes a step at the auction house.** "Get 57 Wool
  Cloth" sat in the blocked list. When Flow has seen a price for it at an auction house and
  knows an auctioneer, it's a step there: "Buy 57 Wool Cloth at the auction house (about 58
  silver)", and the route waits until you can pay. With no price seen, or no auctioneer known
  yet, it stays listed and says which is missing.

## 0.35.281
- **A quest that needs you to bring something sends you to fetch it first.** "Trial of the
  Lake" wants a Shrine Bauble from the lake, then taken to the shrine; the arrow went
  straight to the shrine. When the quest data says a quest needs an item that isn't one of
  its objectives and you don't carry it, getting it is now a step of its own where it's
  found ("Trial of the Lake: Get Shrine Bauble"), and the quest's other steps wait for it.
- Three self-tests that still expected the old menu are put right.

## 0.35.280
- **Flow Settings: the keys in one place, nothing twice.** The first group is "Easy keys", and
  its four keys are named by button: Target button key, Target button second key, Self button
  key, Self button second key. "Hover to bind keys" was there twice (one came with the
  entries moved out of the menu): once now, with "Show keys bound to spells" beside it.
  Text-to-speech was there twice too (under Bonus mode, and again as "Extras"): once now,
  under Bonus mode.

## 0.35.279
- **Aquatic Form links to its quest.** "Get Aquatic Form (level 16, class quest)" had no step
  to open. It's a quest chain, and Flow now knows it: the line says where you are in it
  ("class quest: "A Lesson to Learn" is in your log") and opens that quest's step on your
  route, or the step to accept its first part.
- **Cure Poison is no longer advised once a trainer has shown it isn't there.** Flow had
  noted that no trainer listed it, but asked again each time you gained a level.
- **A leftover's quest says what comes first.** "…one you haven't done does: The Angry
  Scytheclaws (level 17); it comes after "Echeyakee", in your log". (There's no Accept step
  for it until then: the game doesn't offer it.)
- **The gathering step shows its area on the world map**, as a kill step does, and inside it
  the arrow goes from spot to spot.
- **Flow Router: room under a title that takes two lines.** The first row no longer runs into it.

## 0.35.278
- **The two buttons are now the target button and the self button.** What was the "easy
  button" is the target button (attacks on an enemy; heals, buffs and cures on a friendly
  target and your group); what was the "buff button" is the self button (your heals, food,
  bandage, cures and buffs). Every message, menu, tooltip, setting and the docs say so.
  `/flow selfbutton`, `/flow selfkey` and `/flow selfkey2` are the commands; the old
  `/flow buffbutton` and `/flow buffkey` still work.

## 0.35.277
- **A shorter Flow menu.** The arrow's look, the key bindings and the extras left the
  right-click menu for Flow Settings, where the same choices are ticks and buttons: "The
  arrow" under Finding your way, "Key bindings" with your keys, "Extras" under Just for fun.
  The menu keeps a "Buttons" section with two ticks: the buff button on or off, and docked
  under Flow's icon or not.
- **Flow Meters is one tick in the menu:** shown or not. When they show (in combat, in a
  group, always) and how many rows (2, 5, 10) are on the meters' own right-click menu.

## 0.35.276
- **The gathering step says what to pick.** "Herbalism: 35 -> 50 (Mageroyal here needs 50)"
  named the skill and the herb out of reach, not the ones to gather. It now reads "Pick
  Earthroot, Peacebloom or Silverleaf: Herbalism 35 -> 50 (Mageroyal here needs 50)": the
  herbs on this map you can pick that still raise your skill, the best first. The arrow leads
  to the nearest spot and on to the next; once you're at 50 the step moves on to the next
  herb this zone has beyond you.

## 0.35.275
- **Loot rolls: the upgrade arrow on the roll window.** An item that's an upgrade for you now
  has the green arrow of your bag icons on its picture in the roll window, with how much
  better beside it ("+2.1"), as well as the "Flow: upgrade: Need" line. Flow still never rolls
  for you.
- **Flow Seller says why it stopped at 12.** After selling 12 it used to just show "Sell 7
  items". Above it now: Flow stopped on purpose, because a vendor keeps only your last 12
  sales to buy back; the 7 are still to sell; selling them now means the first ones can no
  longer be bought back, or leave them for your next visit.

## 0.35.274
- Flow Meters: when you cast a taunt (Growl), your threat as the game reports it is noted in
  the diagnostics, at the cast and a moment later, to find out why the meter didn't show the
  jump.

## 0.35.273
- **Every small icon shows its cooldown and whether it can be cast.** The buff button's four
  icons (Shift, Ctrl, Alt, C+S) had neither; Flow's own showed it for spells only. All of
  them now show the time left on a cooldown in the middle, go grey while cooling down or when
  they can't be cast (no mana, none left in your bags), and red when out of range. Items too:
  a potion's and a bandage's cooldown.
- **Threat on nameplates: a little higher, and coloured by your share.** The number sat on the
  level beside the name; it's raised clear of it. When you're not tanking: green way below,
  yellow from 50%, red above 90%, flashing red at 100% and over. Tanking keeps its own
  colours (green: it's on you; orange: you're losing it), since 100% is where a tank wants
  to be.

## 0.35.272
- **A player's tooltip says which of your buffs they have, whoever cast them.** The game's own
  party tooltip lists only buffs you could have cast and leaves out a stronger or group
  version. Hover any friendly player and Flow adds a line for each buff you give others:
  "has it (24 min)", "has Gift of the Wild (51 min)", "has a more powerful one", or "MISSING"
  in red. Only the buffs that fit the person (Thorns for a tank). Flow Settings, In a group:
  "Your buffs on a player's tooltip".

## 0.35.271
- **In a party, you're no longer listed as a party member.** The choices under the arrow showed
  "Your own route", "Join the party route" and "Just <your name>'s quests", which was your
  own route again. The game gives Flow one name for you and signs your messages with another
  (with your second name), so Flow took its own messages for someone else's. It now
  recognises a message of its own coming back and remembers that name as you.

## 0.35.270
- **Flow no longer says "destroy" of a quest item it knows no quest for.** It said so of
  Sunscale Feathers, which a quest you get later uses. Flow now looks through every quest in
  the quest data for the item (not only the short list the data keeps per item), and when it
  finds one you haven't done it says "keep" and names it. When it finds none, the item is
  kept and it says to read its tooltip first. Only a quest you've done makes it sell or destroy.
- **Things only another class can use** (the scrolls: "Classes: Mage") are no longer just
  kept. They go to the auction house when the price there is worth it, else to a vendor, with
  the reason "only a Mage can use it".
- **Flow Banker, In your bank: no empty rows on top.** Your things start at the top left, as
  in the bank; a container with nothing in it comes after them. (Open your bank once for the
  new picture.)
- **A Flow Banker button on the bank's own window**, beside the one on your bags.

## 0.35.269
- **Flow Banker: Deposit no longer overlaps "All my choices".** Deposit sat in the middle of
  the bottom row, over the end of the choices button. It's on the right now, the choices
  button on the left.

## 0.35.268
- **The auction house scan says it's done once, and doesn't start again at once.** With the
  window open, "read N listings" was printed over and over (the game repeats its signal and
  Flow read the list each time). It's read once per request now. And opening the window again
  within five minutes no longer looks everything up again; `/flow ah scan` does it right away.
- **Flow Settings: the key rows have room.** The key shown for "Buff button's second key" ran
  under its Set key button. Each key now has a column of its own between the label and the
  buttons, and the four rows are a little further apart.

## 0.35.267
- **Item tooltips say how many you have.** One line on every item's tooltip, wherever it's
  shown (your bags, a vendor, a quest reward, the auction house, a chat link): "You have 52:
  12 in your bags, 40 in your bank". Nothing when you have none. The bank's count is from the
  last time you had it open. Flow Settings, Loot and selling: "How many you have, on item
  tooltips".

## 0.35.266
- **A leftover quest item now reads the same in your bags and in Flow Improvements.** The bags
  said "quest item: keep" for anything of the game's Quest kind without looking at your log,
  while Flow Improvements said it was left over. Both now go by one check, and by what the
  quest data says the item is for:
  - a quest you haven't done uses it: keep, and it names the quest;
  - nothing left uses it and a vendor pays: sell;
  - nothing left uses it and vendors won't take it: "destroy it for the slot" (Flow never
    destroys anything itself).
- The diagnostics list, for each leftover, the quests the quest data ties it to and whether
  you've done them; and everything a tooltip says for things with no "Use:" line (the scrolls).

## 0.35.265
- **A form's new spell goes on that form's bar.** The game drops a new spell into the first
  empty slot of whichever bar is showing: learn Maul in caster form and it lands on your
  caster bar. Flow now moves it to the first empty slot of the bar that form shows (Bear Form,
  Cat Form, a warrior's stances, stealth). Which form a spell needs is read from its tooltip
  ("Requires Bear Form"). Out of a fight only; a full bar is left alone and Flow says so.
  Flow Settings, New spells and professions: "Put a form's new spells on that form's bar".

## 0.35.264
- **Flow's minimap marker no longer covers the game's icon.** The (o) sat on the step's spot
  and hid the game's own icon there, with its little arrow for "above you" or "below you". It
  can't go behind it (the game draws its icons into the minimap itself), so in view the
  marker is now a ring of small dots round the spot with the middle left clear. At the
  minimap's edge it's still the solid (o).

## 0.35.263
- **The dungeon route gets you ready on the way.** On the dungeon route Flow used to drop
  everything but the run's own steps, so a trip to Thunder Bluff for a dungeon quest walked
  you past your trainer. It now keeps the errands: training that's waiting (class spells, a
  profession tier, a weapon skill), selling and repairs, and your bank, planned in with the
  run's steps. The route's menu (the "Dungeon route" line under the arrow) has a tick, "Get
  ready on the way", to turn that off.

## 0.35.262
- **A material your skill has moved past is let go.** Linen Cloth was kept "for First Aid:
  Heavy Linen Bandage" although First Aid 80 is on Wool Bandage. Once you're at the end of
  every recipe in Flow's guide that takes a material, that profession no longer claims it:
  it's sold, or goes to the auction house when the price there is worth it, with the reason
  "your First Aid is past it (Heavy Linen Bandage)".
- **Spare bags.** A bag lying in your bags that's no bigger than any bag you wear is marked to
  sell ("spare 8-slot bag"). One that's bigger than a bag you wear, or when a bag slot is
  empty, says "put it on".
- The diagnostics now carry the game's own "Use:" line for things Flow can't place (the
  scrolls), so a rule can be written for them.
- Fixed a self-test of the meters' headings that failed on every reload.

## 0.35.261
- **Flow Meters menu: Show and Rows.** Right-click: under "Show", pick "Show in combat",
  "Show in group" (the usual; a training dummy counts) or "Always show". Under "Rows", 2, 5 or
  10 players (the group's row sits on top of them).
- **Dungeons read "Quests: 1/3".** How many of a run's quests are in your log, out of how many
  it has, in the Dungeons list, `/flow dungeons` and the line under the arrow ("Dungeon
  route: Ragefire Chasm · Quests: 2/5").
- **Flow's tooltips have room for their sentences.** The longer explanations were wrapped into
  a narrow column of short lines. A tooltip Flow opens is wider now; the game's own tooltips
  keep their width.

## 0.35.260
- **Ask your group in chat for a dungeon's quests.** On a dungeon run's menu (the arrow's
  Dungeons list, and the "Dungeon route" line under the arrow): "Ask my group in chat who has
  its quests". It says one line in party or raid chat, the quests you still need ("... Can
  anyone share them?"), or the ones you can share when you have them all. Anyone can read it,
  with Flow or without. Nothing is said unless you click it.

## 0.35.259
- **An empty herb or ore spot no longer holds you.** Flow knows where herbs can grow, not
  which ones are up right now (the game doesn't tell add-ons; its own Find Herbs dots are the
  live ones). So it can't check before it sends you. What it does now: stand at a spot for a
  few seconds without picking anything and that spot rests, like one you just picked, and the
  arrow goes on to the next. The step's tooltip says so.

## 0.35.258
- **Flow Meters: this fight, or all fights.** Right-click: "This fight" starts again at every
  pull (as before); "All fights" is everything since the last reset, all the damage (or
  healing) over all the time in combat, for the group and for each player. "Reset the counts"
  starts it over. The list's title says "(all fights)" when it's that.
- **The row choices are players now, with the group on top.** 5 and 10 show the group's row
  and then 5 or 10 players (the group used to take one of the rows). Compact shows the group
  and the top 2, and 2 rows of threat.

## 0.35.257
- **The dungeon route shows.** While a dungeon run is prepared there's a line under the arrow,
  like the party route's: "Dungeon route: Ragefire Chasm, 3 to pick up", then "... 5 quests
  ready: go in". Click it for the run's quests and three choices: leave the dungeon route
  (your usual route; the run is kept), go back on it, or cancel the run. `/flow dungeons
  <name>` now puts you on the dungeon route; `/flow dungeons leave`, `back` and `off`.
- **Dungeon lists say what you've done.** Each run reads "5 quests: 2 in your log, 3 to get;
  1 done", in the arrow menu and in `/flow dungeons`, and a dungeon whose quests you've all
  done is listed as "all done".
- **Flow Meters: flat bars.** A plain colour, no gloss.

## 0.35.256
- **Flow's icon and the buff button are the same size, with the same edge.** Flow's coloured
  edge was drawn over the outer 3 pixels of its picture, the buff button's blue edge round its
  picture, so Flow's looked smaller and the cast bar lay on Flow's edge. Both edges now go
  round the picture, and the cast bar sits inside the edge on both. Docked, the gap between
  the two is a little bigger so the modifier names still fit.

## 0.35.255
- **`/flow dungeons`: the dungeon runs at your level as a checklist.** Each run with its quests
  (who gives each, and where), and one line that says whether you have them all: "You have 2
  of 5: 3 still to pick up before you go in." `/flow dungeons wailing` prepares that run: its
  quests to pick up go on your route, then the entrance. `/flow dungeons off` cancels it. All
  of this was already in the arrow's right-click menu (Dungeons); now it can be read at a
  glance, and it's in the diagnostics.

## 0.35.254
- **Suggested game setting: health and mana numbers on your and your target's frames.** A new
  row under "Suggested WoW settings" (Flow Settings, and `/flow setup`), ticked by "Flow
  suggests": the numbers written on the bars, so you read how much is left. If you already
  show percent or both, that's kept. Flow doesn't change it by itself: tick it and Apply.

## 0.35.253
- **Docked: the buff button has a size of its own.** Hold Ctrl and turn the mouse wheel over
  the buff button and only it grows or shrinks; Flow's icon keeps its size, and the buff
  button stays docked under it. Until you resize it, it's the size of Flow's icon. It still
  can't be dragged while docked (it goes where Flow's icon goes), and the one "drag to move"
  note stays under the pair.

## 0.35.252
- **A herb you can't pick yet now puts gathering on your route.** In the Barrens with
  Herbalism 35, Mageroyal (50) was everywhere and out of reach, and Flow had planned nothing:
  its skill-up step was optional, and on Kalimdor it found no herb spots at all. Now, when
  something grows in the zone you're in that your skill can't gather, reaching that skill is
  a step of its own ("Herbalism: 35 -> 50 (Mageroyal here needs 50)"), at the herbs here
  that you can pick and that still raise your skill.

## 0.35.251
- **"Stop" is now "step" everywhere.** One thing the route has you do was called a stop, which
  read oddly for things that aren't a place ("skip this stop" for making bandages). It's a
  step now, in every message, menu, tooltip, setting, the help and the docs: "Next step only",
  "Hide this step", "12 steps". `/flow nav steps 3` is the command; the old `/flow nav stops 3`
  still works. A quest's own lines stay objectives, and a spot you set yourself stays a waypoint.

## 0.35.250
- **Flow Meters: each list's heading looks like a Flow title bar.** "Threat" and "DPS" (or
  Damage, HPS, Healing) now sit on the same dark bar with the orange accent as the Flow
  Tracker's title, small.

## 0.35.249
- **Flow Meters: right-click to pick what the second list counts.** Damage per second (as
  before), total damage, healing per second or total healing, each from the game's own count
  for this fight. The list's title says which.
- **Pets on the threat list.** Only your own pet was asked about; now every party or raid
  member's pet is too, so a hunter's or warlock's pet holding a mob shows.

## 0.35.248
- **Your threat on each enemy's nameplate.** In a fight, in a group (or with a pet out), a
  small number at the right of each enemy's nameplate: your threat as a share of whoever it's
  attacking. Its colour says where you stand. Tanking (a bear, or a role of Tank): green it's
  on you, orange it's on you but someone has more threat (you're losing it), yellow nearly
  yours, red it's on someone else. Otherwise: grey fine, yellow you're about to take it, red
  it's on you. While it's on you, the number shows who's closest behind ("100% · Beryl 85%").
  Enemy nameplates must be on (V). Flow Settings, On your screen; or `/flow threat on|off`.
  If the game hides threat numbers in a fight, the number is white and Flow can't say more.

## 0.35.247
- **Docked: one "drag to move · wheel to resize" note, under both buttons.** Holding Ctrl
  showed it twice, once under Flow's icon and once under the buff button. Docked, the buff
  button goes where Flow's icon goes, so it has no handle of its own now, and the one note
  sits under the pair. Undocked, each button keeps its own.

## 0.35.246
- **"A more powerful spell is already active": Flow moves on.** When someone already has a
  stronger buff than yours (a higher rank, or one Flow can't see), the game refuses your cast,
  and Flow kept offering it. Now that refusal is remembered for that person and spell: your
  next buff for them, or the next person, comes up at once. Flow asks again after 5 minutes,
  in case the stronger one has run out.

## 0.35.245
- **The world map shows the way to a stop in another zone.** With your next stop on another map
  than you, there was no line at all. Now the dotted line (with its dots walking the way you
  go) leaves from you, bends through the gate when Flow knows one on this map, and runs to the
  map's edge towards the stop. Looking at the stop's own map, it comes in from the edge or the
  gate to the stop. And there's no longer a line from you to a later stop that happens to be
  on your map when the next one isn't.

## 0.35.244
- **Flow's key buffs your party again, with the buff button on.** Out of a fight, with nothing
  else to press and no enemy targeted, Flow's key casts your buffs on whoever in your group is
  missing them (a druid's Mark of the Wild for everyone, Thorns for the tank), straight on
  them: no targeting. Since the buff button came, those had moved to it; now the buff button
  is for you and Flow's key is for the others. Not in a fight, a city or an inn, and for a
  druid only in caster form.
- The diagnostics say, for each person in your group and each buff, whether they have it and
  why Flow isn't offering it when it isn't.

## 0.35.243
- **No more red "Flow error (CHAT_MSG_SYSTEM)" line in a fight in a group.** There the game
  hides system messages and your target's ID from add-ons. Flow tried to read a hidden message
  (looking for "You have learned...") and to compare a hidden target ID (the fight record), and
  each try was an error. Both are now skipped when hidden.

## 0.35.242
- **The small "press this instead" icon has its own place when docked.** In a fight, when
  Flow advises a spell your key doesn't hold, a small pulsing icon says which. Docked, it sat
  on the icon's bottom right corner: under the auto-attack badge and over the gap to the buff
  button. Docked it now stands right of the key bind, with its words after it. On its own it
  stays on the corner. In both it is drawn above everything else.

## 0.35.241
- **The buff button is yours, Flow's key is your target's.** With the buff button on and a
  key on it, out of a fight too (in a fight it already was):
  - **The buff button, for you:** healing up after a fight (your heal spell, bandage, food,
    drink), a poison or curse to take off yourself, your buffs, fishing.
  - **Flow's key, for your target:** attacks on an enemy; heals, buffs and cures on a
    friendly player you target.
  Flow's icon no longer says "cast a heal" on yourself between fights: the buff button does,
  and which key you press says who gets it. "Flow's key keeps its heal and potion" (Flow
  Settings) puts healing yourself back on both. `/flow carekeys` says which it is.

## 0.35.240
- **No "Turn in" for a quest that isn't done because its stop is hidden.** "Turn in:
  Centaur Bracers" was on the route at 10/15: the stop for collecting the bracers had been
  hidden, and the hand-in stayed behind without it. A stop that comes after one you hid now
  leaves the route with it, and the Flow Router says why ("first: ... you hid that stop").
  Unhide the stop and both come back.
- **Fishing is on the buff button only.** With the buff button on and a key on it, the pole,
  the lure, the cast and reeling in are its steps alone; they no longer show on Flow's icon
  as well. Without a buff button key the Flow key fishes as before.
- **The buff button is docked under Flow's icon unless you take it off** (Flow menu, Keys,
  or Flow Settings).

## 0.35.239
- **Docked: modifier, key bind, auto-attack, one above the other.** With the buff button
  docked under Flow's icon, the key bind of each button is at the middle of its right side,
  and the modifier you hold is on its own line above it ("CTRL +" over "Q / MB5"). The
  auto-attack badge is as small as those letters and sits at the bottom right of Flow's
  icon, under the bind; it can still be clicked. On their own the buttons are unchanged.

## 0.35.238
- **Flow Banker, Auction prices: the two lines of words at the top no longer run into the
  list.** The list began at a fixed height that left room for one line. It now starts under
  the words, however many lines they take, with a gap; the window is a little taller for it.

## 0.35.237
- **Docked, all four modifier names are there: SHIFT, CTRL, ALT, C+S.** The names between
  the two rows came from the buff button's own icons, and it only made an icon for a press
  that had something on it. With no potion or healthstone in the bags, Alt had nothing: no
  "ALT", and the C+S icon slid over to stand under Flow's Alt. Docked, each press now keeps
  its own column under Flow's icon for the same modifier, and the four names are written
  once, whether or not the buff button has something on each.

## 0.35.236
- **The label moves are for the docked mode only.** 0.35.233 moved the key binds and spell
  names on both buttons whether docked or not. On their own the buttons are back as they
  were: key above, name below. With the buff button docked under Flow's icon: Flow's key is
  at the icon's bottom right, its spell name on top of the icon; the buff button's key is
  at its top right and its name under it.

## 0.35.235
- **The "Making ... 3/10" bar can't get stuck.** Attacked in the middle of a batch, the bar
  stayed up until a reload: the batch had ended without the game naming the interrupted
  cast, so nothing closed it. A batch now also ends when a fight starts, when an
  interruption comes with no name, and when nothing has been made for a few seconds. It
  says "Stopped: ... 3/10" and goes.
- **It says how long is left:** "Making Linen Bandage 3/10 (about 21 s)", counting down,
  once the first one tells how long each takes.

## 0.35.234
- **Vendor materials are bought when you can use them.** Flow sent you to buy Shiny Red
  Apples for a stew whose recipe you couldn't learn yet, and you carried them for levels. A
  "Buy ..." stop for something a vendor sells now comes only once its craft is otherwise
  ready: you know the recipe and the other materials are in your bags (or bank). Until
  then there's no stop for it.

## 0.35.233
- **One sign for "press this".** The glow on your action bar, the ring round a modifier's
  icon, the small icon in the corner, the heal prompt and the buff button's edge all meant
  "Flow suggests this", each in its own gold and its own blink. They're all the orange of a
  legendary item now, and they pulse together, on one beat.
- **Cast time on the buttons.** While you cast or channel, a thin bar runs along the bottom
  edge of Flow's icon and of the buff button.
- **The buff button shows the global cooldown** (and its spell's own) as a sweep over the
  icon, like Flow's.
- **Key binds to the right, spell names underneath.** Each button's key is written at its
  top right; the name of what it casts hangs under the button from its left edge. Docked,
  each name sits under its own button.
- **Exact stops before spread-out ones.** A quest whose mobs or items are all over an area
  (20 spots or more) is planned a little later than a stop at one exact place nearby, so
  you go to the exact ones and get the spread-out ones on the way. Its details say so.
- **`/flow roll` no longer speaks at every login** (a self-test was calling it out loud), and
  its words say what it is: a suggestion. Flow never rolls for you.
- Not seen in game yet.

## 0.35.232
- **Flow Meters are bars now.** DPS: the first row is the whole group; under it the top
  player with a full bar, and each row after measured against that player. Threat: whoever
  the enemy is attacking is on top, then the most threat; the figures are the share of the
  tank's threat, so 110% or 120% shows before a boss turns on someone, and the bars
  stretch to the highest figure.
- **Whole numbers.** The long strings of decimals are gone. Right-click the meters for
  1, 2 or 3 decimals, the number of rows, "always shown" and off.
- **A stop says how high its mobs are and how often they drop the item.** Hover a stop (on
  the map, in the Flow Router or the Flow Tracker): "Greater Plainstrider, level 11-12:
  drops it 25% of the time", best dropper first, from the quest data's own drop figures.
  A mob to kill shows its level.
- Where the game hides the numbers from add-ons in a fight, Flow can't sort those rows; the
  bars still fill, since the game draws them itself.

## 0.35.231
- **A second key for the buff button.** Like Flow's own key, the buff button can have two
  keys: Flow Settings has a "Buff button's second key" row (with the same check of what the
  key already does), or `/flow buffkey2 <key>`. Both keys press the button, and Shift,
  Ctrl, Alt and Ctrl + Shift with either cast its heals and potion. The button shows both
  ("E / R").

## 0.35.230
- **Auto attack starts whichever press you open with.** Flow already made the first press of
  your key at a new enemy the game's Start Attack (your opener comes with the next press),
  but only the plain key: opening with Shift, Ctrl, Alt or Ctrl + Shift + key cast its
  spell and never started your swing. While that first press is pending, every one of the
  key's presses is Start Attack now.
- **The auto-attack badge:** a click did nothing. If Attack is on one of your action bars,
  the badge now presses that bar slot, which is what the game's own Attack button does; if
  it isn't, it still tries the Attack spell. Each click writes to the log how the badge is
  set and whether your swing changed. If the click still does nothing, put Attack from your
  spellbook on any action bar slot.
- Once a fight is on, Flow can't turn auto attack on from the key: the game allows no key
  to change mid-fight. The badge is for that.

## 0.35.229
- **The spyglass starts on the minimap.** The round Flow Improvements button used to start
  in the middle of the screen; if you've never moved it, it now sits on the minimap's rim,
  bottom right, like the game's own minimap buttons. Where you dragged it to is kept.

## 0.35.228
- **Dock the buff button under the Flow icon.** A tick in the Flow menu (Keys) and in Flow
  Settings joins the two into one block: the buff button right under Flow's icon, its
  little icons under Flow's, with Shift, Ctrl, Alt and C+S written once between the two
  rows, and both spell names below. Untick it and the buff button goes back where it stood.
- **The buff button shows what a held modifier casts**, like Flow's icon: hold Shift, Ctrl,
  Alt or Ctrl + Shift and its icon and name become that press's spell or item.
- **The buff button counts down its spell's cooldown** on the icon, and turns red when its
  target is out of reach.
- **The auto-attack badge wears your main-hand weapon.**
- The name under Flow's icon in a fight no longer starts with "key:": just the spell.
- Not seen in game yet.

## 0.35.227
- **No spell on two presses.** Bash could sit on two of the easy button's modifiers: the
  druid had one list for the pull and another for a change of form, and they disagreed.
  There's one list now, and the easy button never gives a second press the spell an earlier
  one already casts.
- **Shift is the nearest icon, Ctrl the next,** on both buttons; the spells stay where they
  were. Easy button, as a caster: Moonfire is Shift + key, Entangling Roots Ctrl + key.
  Second key: Healing Touch is Shift, Rejuvenation Ctrl. (Where your heal lives on the easy
  button itself, it stays on Shift.)
- **Click the little icons to cast.** A click on an icon beside the Flow icon, or beside the
  buff button, casts what its modifier press casts. "Click the icons beside the Flow icon
  to cast" in Flow Settings turns the easy button's off.
- **Auto-Attack badge:** the crossed swords right of the Flow icon say "Auto-Attack" on
  hover, show dim in a fight or with an enemy targeted while you aren't swinging, and a
  click turns your swing on or off.
- **In a fight** a small crossed-swords mark shows at the Flow icon's top left corner.
- Self-tests: three that failed are fixed (one failed whenever Ctrl was held while the
  tests ran; one didn't know the menu's new divider lines; one waited on the search box).
- The clickable icons and the badge haven't been seen working in game yet.

## 0.35.226
- **The dungeon key has a tick under Route includes.** "Dungeon key above the Flow Tracker
  (suggests runs)" turns the gold key on and off, with the rest of what the route has. (The
  Dungeons section keeps its "Suggest dungeons" tick: the same switch.)
- **Route includes is easier to read:** a line above "Select all" and another above
  "Unhide all stops".

## 0.35.225
- **"Next stop only" is the default** for Stops on the map (the map and the Flow Tracker). It
  was "All objectives in this area" unless you had picked a number. If you never chose, you
  now get the next stop only; a choice you made is kept.
- **The area choice is last in the list and is called "All stops in this area".** What it
  shows hasn't changed: your next stop, plus the stops near you and near it. Where nothing
  else is nearby (a city, Moonglade) that is just your next stop, which is why it could
  look the same as "Next stop only".
- **One word for one thing.** A *stop* is one place on your route where you do one thing; an
  *objective* is a line of a quest, as the game writes it; a *waypoint* is a spot you set
  yourself. Flow's menus and settings now say "stops" where they meant stops. `/flow help`
  has the three definitions.

## 0.35.224
- **Your Flow key casts the teleport or hearthstone.** When the arrow shows a travel spell
  or your hearthstone as the way to your next stop, the Flow key casts it: out of a fight,
  with no enemy targeted, and only when the key has nothing else to do (loot, quest items
  and the rest come first). Both are ten-second casts, so moving cancels one you didn't
  mean.
- **And the Flow Tracker has a button for it** on that stop's row, like a quest's item.
- "Walk there instead" (Flow menu, Arrow) takes it off the arrow, the key and the tracker
  for that stop. "The Flow key casts your teleport or hearthstone" in Flow Settings
  (Finding your way) turns the key and the button off.
- Not seen in game yet.

## 0.35.223
- **The arrow shows the teleport or the hearthstone.** When your next stop is a cast away
  (Teleport: Moonglade) or clearly quicker by hearthstone, that spell's or the stone's icon
  stands where the arrow was, so it's plain what to do; the arrow, half its size, sits
  beside it and still points the way on foot.
- **Walk there instead.** Flow menu, Arrow: "Walk there instead" drops the icon for that
  stop and the arrow is the arrow again; the same place brings it back.
- Not seen in game yet.

## 0.35.222
- **"Regrowth on Bob" now heals Bob.** With a friendly player targeted, the easy button
  showed a heal "on <their name>" but the key cast it on you; only Ctrl + key reached them.
  A heal now goes on whoever the icon names. A heal that names nobody still goes on you.

## 0.35.221
- **Flow Banker: search the auction prices.** A small box under the list: type any part of
  a name and the list narrows to the items that have it.
- **"To put away" is now "To bank".** The words above its grid have room for two lines (they
  ran under the first row of icons).
- **All my choices.** A button in "To bank" switches between the things in your bags and
  every banking choice you've made, also for things you don't carry right now. Click one to
  flip it, right-click to drop it and leave it to Flow again.

## 0.35.220
- **Flow keeps what the game tells it, and gets better from it.** Each time you open a class
  trainer, Flow records what it really teaches (spell, rank, level, price) and which spells
  Flow's own list expected that it doesn't have. Together with the quest spots it learns
  where you do quests the data can't place, these correct Flow's built-in lists at once,
  for all your characters: a spell no trainer has is no longer advised on any of them.
  `/flow facts` shows what it has learned.
- **Sharing them** is the same opt-in as the NPC spots: `/flow places share` now lists these
  game facts too (a class, a spell, a level, a price, a quest number, a map spot: nothing
  about you), and `tools\share-facts.ps1` merges them into `Learned\Facts.lua`, which comes
  with Flow for every player once merged. Nothing leaves your computer by itself.
  A quest spot another player shared is used when you have none of your own.

## 0.35.219
- **No "Get Cure Poison" when your trainer doesn't teach it.** Flow's own class list has
  Cure Poison at level 14, and kept a trainer stop on the route for it after the Moonglade
  trainer showed no such spell. A spell from Flow's list that your class trainer, read at
  your current level, doesn't list at all is no longer advised, and no longer keeps the
  trainer on your route. The log notes it, so the list can be corrected.

## 0.35.218
- **No "Learn the flight path: Silva Fil'naveth".** She and Bunthen Plainswind fly druids out
  of Moonglade themselves; there is no flight path to learn from them (and Silva only
  flies Alliance druids). The quest data marks them as flight masters, so since 0.35.216
  Flow offered them. They're left out now.

## 0.35.217
- **WoW's quest tracker popping up in fights.** With "Show WoW's quest tracker" unticked,
  Flow hid the game's tracker each time it came up, but in a fight it had to wait until the
  fight was over, so in a dungeon it kept appearing. In a fight Flow now makes it
  see-through at once (the game allows that) and hides it after. Each time the game's
  tracker comes up, Flow also writes down what decided it (your setting, a fight, a
  dungeon, Questie's tracker), so a report of it can be traced. If yours is still set to
  "leave it to the game", untick "Show WoW's quest tracker" in the Flow Tracker's
  right-click menu.
- **Leftover quest items.** Flow Improvements lists a quest item in your bags that no quest
  in your log asks for (left from a dropped quest), to look at and destroy for the slot.
  Flow never destroys anything. `/flow leftovers` lists them.
- **Flow Banker: Auto-cleanup.** A tick in the window's header, as in the Flow Seller: after
  Deposit, the game's Clean Up tidies your bank, then your bags.

## 0.35.216
- **Fixed: Flow took stable masters for flight masters.** Xon'cha in Orgrimmar, Seikwa in
  Bloodhoof Village, Shoja'my in Razor Hill: each a stable master, each offered as "Learn
  the flight path". Flow read the quest data's NPC roles with a later game's numbers; on
  WoW: Forever the data uses the first game's, where that number means stable master. The
  same mistake made every "vendor" from the data an innkeeper and every "repairer" an
  auctioneer (the NPCs you had talked to yourself were always right). Roles are now read
  by the data's own list, so the real flight masters, vendors, repairers, innkeepers,
  bankers and auctioneers are found.
- **Flow Banker, "To put away": a grid, and your own rules.** Everything Flow keeps in your
  bags as icons: green edge goes to the bank, grey and dimmed stays with you. Click an item
  to change which; it gets a gold edge and Flow follows your choice from then on, on every
  character. Right-click gives the choice back to Flow. Hover says what Flow would do and why.

## 0.35.215
- **Flow Banker shows your bank as it looks.** "In your bank" is now a grid of slots like the
  bank's own: each item's icon and count where it sits, empty slots as empty squares, the
  item's tooltip on hover, the wheel to scroll. It's read only: a picture of what Flow last
  saw, usable anywhere. Open your bank once on this version so Flow records the slots;
  until then it shows what it knew before, by name.

## 0.35.214
- **Flow Auctions: post with one click an item.** At the auction house a small window lists
  what in your bags Flow marks for the auction house, with the price it would ask: one
  silver under the cheapest buyout Flow last saw (the game takes whole silver only). "Post"
  on a row, or "Post next", puts up every one of that item you carry, for 12, 24 or 48
  hours. The game needs a click of yours for each auction, so it can't post by itself.
  A "Flow Auctions" tab on the auction window opens it; `/flow auctions` lists it all.
- **What doesn't sell goes to the vendor.** Flow counts the deposit lost each time one of
  your auctions runs out unsold. Once those deposits reach what the auction house would
  have earned over the vendor, the item becomes "sell" in the Flow Seller, with the reason
  "didn't sell at auction N times (deposits ...)". A sale wipes the count;
  `/flow auctions forget` wipes them all.
- Items worth under a silver each aren't listed: the game takes no copper prices.
- Not seen working at an auction house yet.

## 0.35.213
- **`/flow meter`: the meters whenever you want them.** It shows Flow Meters and keeps them
  shown, alone too; typed again, they go back to showing only in a group or at a training
  dummy. The Flow menu (Flow windows) has the same switch.
- **Auction house read:** Flow now says when it starts reading every listing ("about half a
  minute"), and during a long read at most one line every 15 seconds with how far it is.
  The read is one pass over the whole list, not page by page, and it worked in the game:
  217,229 listings, prices for 6,006 items, in 36 seconds.

## 0.35.212
- **Your hearthstone stays where your quests are.** In Orgrimmar for a dungeon, with every
  quest round the Crossroads, Flow asked to set your home in the city ("a city beats a
  village"). It now counts where your quests' stops are: with more of them nearer your home
  than the inn you're standing by, your home stays.
- **The flight path of the town you're in.** A flight master you don't have yet, on the map
  you're on and within 800 yards, is now a stop for its own sake. Before, it only joined
  the route when it lay within 250 yards of the way you were going anyway, so in Orgrimmar
  (440 yards off) it was left out.
- **Need or Greed on loot rolls.** When a roll comes up, Flow writes on the roll window
  whether the item is an upgrade for you ("upgrade +2.1: Need") or not ("not an upgrade:
  Greed"), by the same scores as the icons in your bags, and says an upgrade in chat too.
  It never rolls for you. "Roll hints" in Flow Settings (In a group) turns it off;
  `/flow roll <item>` asks about any item. Not seen in game yet.
- **Stopping a cast:** a druid's Bash (Bear Form) and a paladin's Hammer of Justice join
  War Stomp as the spells Flow asks for when your target starts casting.
- The log's group-buff lines no longer include the self-tests' made-up party.

## 0.35.211
- **Flow Meters: threat and DPS.** In a party or raid, and at a training dummy, two small
  lists stacked on each other: threat on your target (percent of the tank's) and damage per
  second in this fight, with the group's total. Three rows each by default: the top two and
  you; if you're one of them, the third. Flow menu, Flow windows: on or off, and 3, 5 or 10
  rows. Ctrl + drag moves them. The numbers are the game's own; in a fight the game may
  hide some of them from add-ons, and then those rows show in the game's order instead of
  being sorted (`/flow meters` says which). After each fight the numbers go into the log.
  Not seen working in game yet.
- **Walking into a dungeon:** Flow says which of that dungeon's quests are in your log and
  which you could have but don't, with who gives them (`/flow dungeon` says it again).
  Bosses and a dungeon map aren't part of this yet.
- **Hovering your first stop** in the Flow Router or Flow Tracker now shows the way from
  you to it; before, only the stop and the one after it showed.
- Flow menu, Flow windows: Flow Banker is listed too.

## 0.35.210
- **Your own waypoint: the map shows it alone.** While you have a waypoint of your own, the
  world map leaves out Flow's route, stops and areas, so it's clear where you're headed.
  Clear the waypoint and the route is back. Pointing at a stop in the Flow Router or Flow
  Tracker still shows that stop. Flow menu, Your waypoint, "On the map, show only my
  waypoint while one is set" turns it off.

## 0.35.209
- **The buff button looks like Flow's icon.** The same size (52), its key written above it
  in the same letters, and its Ctrl, Shift, Alt and C+S icons out to the left in the same
  stepped sizes and order. Its blue edge still tells the two apart.
- **Fixed: an error when looting in a group.** There the game hides a corpse's name and ID,
  and Flow's drop counting compared them anyway (seen in the diagnostics after a dungeon
  group formed). It now skips such a corpse.
- For checking group play: each party buff Flow suggests is written to the log once, with
  how many are in the group.
- The key that follows your form (0.35.205) is confirmed in the game: after shifting to
  Bear Form in a fight the key cast Maul.

## 0.35.208
- **The buff button only when something is due.** It used to be always there, showing the
  buff that runs out first. Now it shows up when a buff, a stone, a bandage or food is due;
  with an enemy targeted (and heals on its key) it shows your heal, ready for the fight;
  otherwise it stays away, like Flow's icon. "Buff button always shows my next buff" in
  Flow Settings brings the old way back.
- **Key messages stand out.** In Flow Settings, what a key already does (and the buttons to
  use it anyway, unbind it or pick another) now sits in an orange box that flashes when it
  appears; a key that was set flashes green.
- A self-test that expected "no known spot" for a quest handed in inside a dungeon now
  expects the dungeon's name (it was right in the game, the test was behind).

## 0.35.207
- **Heal and potion moved to the second key.** With the buff button on and a key of its own,
  Shift + Flow's key and Alt + Flow's key are two more attacks instead of your heal and
  potion. A caster druid's five presses: Wrath, Moonfire (Ctrl), Entangling Roots (Shift),
  Nature's Grasp (Alt), War Stomp (Ctrl + Shift). A heal Flow advises in a fight lights the
  buff button and names its key. "Flow's key keeps its heal and potion too" in Flow
  Settings keeps them on both.
- **Every press follows your form.** Change form in a fight and all of Flow's key changes
  with it, not only the key and Ctrl: in Bear Form at this level Maul, Demoralizing Roar
  (Ctrl), Growl (Shift), Enrage (Alt). `/flow key test` lists each form's presses.
- **Keys in one place.** Flow Settings has a third row, "Buff button's key", beside Flow's
  key and its second key. A key one of Flow's buttons already has moves to the one you set
  it for. A key something of the game's uses: Flow says what, that the key will do only
  Flow's thing while Flow has it (never both), and offers "Use it and unbind" to take the
  other binding off that key for good.
- **Flow menu, Keys:** "Set Flow's keys" opens that page, and a tick turns the buff button
  on and off.
- None of this has been seen working in game yet.

## 0.35.206
- **A second key for heals and potions.** Flow already had a second button with its own key:
  the buff button (`/flow buffbutton on`, then `/flow buffkey <key>`). That key now has
  modifiers of its own, like Flow's key:
  - the key itself: out of a fight your next buff, bandage or food, as before; in a fight
    your quickest heal, on you
  - Shift + it: your heal over time (Rejuvenation)
  - Ctrl + it: your other heal (Healing Touch)
  - Alt + it: your healthstone or healing potion
  - Ctrl + Shift + it: your best bandage (without one, your cure)

  Little icons left of the buff button show what each press casts. All of it is set before
  the pull. Flow's own key is unchanged for now: Shift + key still heals and Alt is still
  your potion. "Heals and potions on the buff button's key" in Flow Settings turns the new
  presses off; `/flow carekeys` lists them. Not seen working in game yet.

## 0.35.205
- **No icons on quest mobs: your enemy nameplates are off.** The skull, the diamond and the
  count sit on nameplates, and the diagnostics showed none in view with the game's enemy
  nameplates switched off. Flow now says so once a session when a quest of yours wants mobs:
  press V, or type `/flow quest plates`.
- **"No known spot" stops.** Three kinds, each handled its own way:
  - *Inside a dungeon* (Testing an Enemy's Strength, the turn-in of Searching for the Lost
    Satchel): the row now says "in Ragefire Chasm" and why it isn't on your route.
  - *From battlegrounds* (Battle of Warsong Gulch): the row says "from battlegrounds".
  - *Quests with no place in the quest data* (the ones new to WoW: Forever, like Stalk With
    The Earthmother): Flow now learns the spot when you do the objective or hand the quest
    in, and uses it the next time that quest is in a log (any of your characters).
    `/flow spots` lists what it has learned. Until someone has done it once, it still reads
    "no known spot".
  - "Make Strider Stew: buy the recipe first" no longer says "buy" for a recipe you own:
    "the recipe is in your bank: learn it at Cooking 50".
- **The easy key follows your form in a fight.** Pull as a caster, go Bear Form, and the key
  casts Maul and Ctrl + key Demoralizing Roar (Swipe once you have it); back out of the form
  and they are Wrath and Moonfire again. The game does the switch itself, from a list Flow
  hands it before each pull. Shift, Alt and Ctrl + Shift keep what they had at the pull.
  "The key follows your form in a fight" in Flow Settings turns it off; `/flow key test`
  shows what each form is given. Not seen working in game yet.
- **Druid caster keys:** Moonfire is on Ctrl + key now and Entangling Roots on
  Ctrl + Shift + key (the key still opens with Roots before the pull).
- **Regrowth isn't suggested again while it's still healing you** (21 s). Hit a lot in a
  fight, Flow asks for another heal instead (Healing Touch).
- For route checks: `tools\route-check.ps1` now lists every stop Flow can't place, sorted
  into expected ones (a dungeon, a battleground, waiting for another step) and ones to fix.

## 0.35.204
- **Map numbers keep their distance.** A stop's number used to sit right against its point
  even when that put it on top of another number or point. Now it keeps a little room from
  everything else, and where there's none by the point it moves one or two steps further
  out, with a thin line back to its point.
- **Point at a stop in a list, see only that stop.** With the map open, hovering a row in the
  Flow Router or the Flow Tracker hides the rest of the route: that stop shows with its
  area, and the stop before and the stop after stay as muted points joined to it, so you
  see how the route gets there. Hovering a point on the map itself leaves the map as it is.
  The highlighted point is smaller: it fills the point instead of covering its neighbours.
- **"Select in quest log", second click.** The first click opens the log with the quest
  selected (as before). With the log open, a click on the link now goes to the quest's own
  line in the game's list, which opens the quest's details. Not seen working in game yet.
- **For "this mob has no icon":** `/flow quest` (and the diagnostics) now list every
  nameplate in view with the marks it got, who Flow thinks drops each item, and whether
  markers and enemy nameplates are on. A marker that fails says why in the log.

## 0.35.203
- **A recipe in your bank isn't bought again.** Flow Banker put a bought recipe in the bank,
  and the route then asked to buy it once more. Recipes now stay in your bags, and one that is
  already in the bank counts as yours: nothing happens until your skill can learn it, then
  the route says "Bank: take out ...".
- **Flow Banker anywhere.** Its window has three views now: "To put away" (as before), "In
  your bank" (what Flow saw there the last time the bank was open, with how long ago) and
  "Auction prices" (the cheapest buyout Flow last saw for each item). The mouse wheel
  scrolls. A "Flow Banker" tab on your bags opens it; `/flow banker bank` and
  `/flow banker prices` too.
- **A flight master with no flight path for you yet is tried again later.** Flow dropped
  such a stop for good; some only fly you after a quest or event. Flow can't see which, so
  the stop now comes back each time you gain a level, until their flight map opens.

## 0.35.202
- **Auction prices on WoW: Forever.** This client only has the newer auction house, which
  Flow couldn't read, so it knew no prices. Opening the auction house now starts two things:
  a read of the whole list where the client allows it (about once in 15 minutes), and a
  price lookup for each tradeable item in your bags and on your watch list, one search at a
  time. Flow says in chat how many it priced; the prices feed "auction or vendor" in the
  Flow Seller and bag icons. Which auction calls the client has is logged for the
  diagnostics. Not seen working in game yet when this was written.

## 0.35.201
- **Flow no longer asks you to sit by every campfire.** The camp-buff step is off unless you
  tick "Sit by a campfire for the camp buffs" in Flow Settings (Your easy key).
- **Someone with no flight path for you isn't a flight path stop.** Flow took Seikwa for a
  flight master and sent you there. When you talk to such an NPC and no flight map opens,
  Flow says so, drops the stop and doesn't offer it again.
- **Point at a row of the Flow Tracker with the map open** and its stop lights up on the
  map, as it does from the Flow Router.
- **Flow Banker moves with Ctrl-drag**, and stays where you put it.
- Fixed two self-tests that the new bank and flight path kinds broke; "quests only" routes
  leave those two kinds out.

## 0.35.200
- **Flow Banker.** At a bank, a Flow Banker window lists what you won't need soon: profession
  materials, trade goods you told Flow never to sell and recipes waiting for skill, when no
  stop on your route uses them. "Deposit" puts them in, a stack at a time; nothing moves
  until you click. Quest items, tools, food, water, bandages, potions and gear always stay
  with you. With four or more stacks to put away (or two with your bags nearly full), the
  route gets "Bank: put N stacks away" when a banker is close to the way you're going (its
  own tick under Route includes). `/flow banker` lists them; `/flow banker on|off`.
  Not built yet: fetching things back as a stop before the crafting that needs them.

## 0.35.199
- **Before you leave a zone, Flow says what's still to train or level there.** When your
  next stop is in another zone, chat lists, once, what Flow Improvements still has about
  training and professions: spells to train, professions behind your level, a tier to buy.
  It tells you; it doesn't hold the route back.
- The tag for the modifier you hold ("CTRL+", "SHIFT+") is on the same line as the key's
  bind, just left of it, in the same size: "SHIFT+ MB5 / Q".

## 0.35.198
Found by running the new route check (`tools\route-check.ps1`) on a real route: Flow's 30
stops came to 31,663 yards where the shortest order was 19,599.
- **Full bags no longer send you to Moonglade.** A druid's Teleport: Moonglade counts as
  "one cast away", so with bags full the nearest merchant was the one in Nighthaven, 10,000
  yards from everything else, and the route went there and back. A spot reached only by a
  travel spell is now left out when the same errand (a merchant, a trainer, a mailbox) can
  be run on foot. A stop that is only there, like the class quest, is still a cast away.
- **Flight paths to learn as you pass.** Five flight masters stood within 160 yards of that
  route and none was a stop. The route now has "Learn the flight path: <name>" for each
  flight master whose path you don't have, taken only when it's close to the way you're
  going anyway. It's its own kind of stop ("Flight paths to learn" under Route includes).
  Flow counts a path as learned once you've opened that master's flight map.
- **The arrow says when your hearthstone is clearly quicker**: "... Hearthstone (Thunder
  Bluff) is about 4 min quicker", beside the distance. The estimate was only in the arrow's
  panel. Flow still never uses the stone for you.
- The route check reads exports from the first version of the format too.

## 0.35.197
- **After a fight: eat and drink in one sit, or bandage when that covers it.** The key
  followed your recovery order whatever your mana was, and a drink came only when you were
  nearly empty. Now:
  - When you'll sit to drink (low on mana, or you've cast three or more spells and carry a
    drink), **food comes before the bandage**, even when you're only a little hurt, and the
    **drink is offered the moment you're eating**: one press for food, the next for water.
  - When no drink is needed and **a bandage covers what you're missing**, the bandage comes
    first: eight seconds standing, not thirty sitting.
  - Otherwise your own order, as before.
  The game hides your mana here, so "spent" is counted in casts: each cast that costs mana
  adds one; out of a fight one comes back every 12 seconds, drinking one every 3. "After a
  fight: eat and drink in one sit..." in Flow Settings (Your easy key) turns it off.

## 0.35.196
- **A second opinion on the route.** `/flow export` (and every diagnostics snapshot) now
  writes your quests and their objectives, your professions, every stop Flow knows of (on
  the route, locked or hidden, with where it is and what it waits for), the route in order,
  your flight paths, the flight masters around, and Flow Improvements, as lines a script
  can read. `tools\route-check.ps1` reads them, plans the shortest walk through the same
  stops by itself, and reports where Flow's order differs and by how many yards, what one
  use of your hearthstone would save, and what isn't on the route at all: quests in your log
  with no stop, flight paths you pass without learning, improvements with nowhere to go.
  For developers and for Claude: see CLAUDE.md.

## 0.35.195
- **The arrow no longer points the wrong way for a while and then flips.** Since 0.35.172
  the arrow follows trails you've walked by default, and a trail up to half again as long as
  the straight line can set off well to one side, or back to its nearest point, before it
  bends round. In open country that looked like an arrow pointing the wrong way, until you
  walked far enough off the trail for Flow to drop it. A trail is now followed only while
  it heads within 60 degrees of where the stop is; otherwise the arrow points straight at
  the stop. Trails into caves are kept whatever their heading. Flow notes in its log each
  time it turns a trail down, so this can be checked.

## 0.35.194
- **The suggested spell on a modifier of its own: Ctrl + Shift + your key.** When Flow
  advised something your key couldn't cast mid-fight, it was a little icon in the corner
  of the big one, to find and press on your action bar. There is now a fourth small icon
  in the row left of the big one, marked **C+S**: Ctrl and Shift together, plus your key,
  cast it. It holds the fight's next most likely spell that no other press already casts
  (for a druid caster with a potion on Alt: Nature's Grasp; without one, Moonfire), and it
  pulses when that's what Flow advises, so you can see which keys to hold. Like the other
  three it's set before the pull and stays for the fight; something on none of the presses
  still shows in the corner and glows on your bar. Hold Ctrl + Shift out of a fight to see
  it on the big icon.
- The "drag to move, wheel to resize" note that shows while you hold Ctrl is now below
  the button and its text, small and faint (it brightens when the mouse is on the handle).
  It used to flash above the button, over the key's name, at every Ctrl + key.

## 0.35.193
- **A friendly player targeted: your buffs, then a heal.** Out of a fight of your own, with
  a living friendly player targeted (in your group or not), your key casts your buffs for
  others on them: a druid's Mark of the Wild, then Thorns. With those on, the key becomes a
  heal when they're hurt; hurt and in a fight, the heal comes before the buffs. Where the
  game hides their health (it may, as it hides yours), Flow heals them while they're in a
  fight, and otherwise puts one heal over time on them and stops. Not in a city or inn.
  Mana sense: buffs for others only with half your mana or more, heals with a quarter. A
  tick in Flow Settings (In a group) turns it off.
- **Nature's Grasp when it's on you.** A melee mob that is on you and has just hit you (or
  swung and missed): Flow advises Nature's Grasp, ahead of Entangling Roots, because Roots
  is a cast and gets pushed back under blows. Entangling Roots stays the advice for a mob
  still on its way. Only with mana left to cast after it. In a fight your key can't change,
  so it shows in the corner of the icon and glows on your action bar; when you carry no
  healing potion or healthstone, Alt + key casts it.
- **Skinning only when it can be done.** The key offers to skin only a corpse that has been
  emptied (you opened it, or the game says nothing on it is yours) and is within reach
  (about 10 yards).
- The tag that names the modifier you're holding ("SHIFT+") is on the left again, right
  above the modifier names.

## 0.35.192
- Fixed a self-test that 0.35.189 broke (the Flow Tracker's title now stops at the locked
  count, which stops at the +/- button: the test still looked for the old arrangement).
- The log no longer says "the button did NOT get the click" after Ctrl, Shift or Alt + your
  key: those presses do reach the button (the line above it said what they cast), they just
  weren't counted.

## 0.35.191
- **The easy button skins.** After you've looted a kill, with its corpse still targeted, the
  key skins it: when the game writes "Skinnable" on the corpse and you have Skinning with
  the skill for it (red means too low: then it isn't offered). Loot first, then skin, one
  press each, walking up as for looting. The same is read for corpses that Herbalism,
  Mining or Engineering gather from, on game versions that have those. "The Flow key skins
  a looted corpse" in Flow Settings (Loot and selling) turns it off.
- **The easy button raises a dead friend.** With a dead player targeted, out of a fight,
  the key casts your resurrection on them (a druid's Revive, Resurrection, Redemption,
  Ancestral Spirit). Not on someone who has released. A tick in Flow Settings (In a group)
  turns it off.

## 0.35.190
- **A Flow Talents tab on the game's talent window.** Flow already put a small button in
  that window's title bar, and the game reported it there, but it wasn't being seen. It's
  now a tab standing on top of the window, near its right end, with a gold outline and
  bigger letters, where nothing of the window can cover it; click it for Flow Talents (what
  to take now, and at each level). It's also put on every kind of talent window the client
  has, in case the one you open isn't the one Flow picked. The same goes for the tabs on
  the spellbook (Flow Key Bindings), the profession window (Flow Professions) and the
  character window (Flow Improvements). The first time one shows, Flow notes where in its log.

## 0.35.189
- The Flow Tracker's title showed "|..." in place of its lock while the route was being
  worked out ("updating route..." left no room, and the cut went through the lock's picture
  code). The lock and its number now have a place of their own beside the +/- button, and
  only the title's words are ever shortened.

## 0.35.188
- **The easy button's modifier icons run out to the left.** The CTRL, SHIFT and ALT icons
  used to run off to the right of the big icon; they now run to its left, CTRL nearest. The
  crossed swords for auto attack moved from the left to the right of the big icon, and the
  "SHIFT+" tag you see while holding a modifier sits above the icon's right corner, clear
  of both.

## 0.35.187
- **The easy button uses the quest's item.** Standing at a quest's stop, out of a fight and
  with no enemy targeted, your Flow key uses the item the quest gave you (the totem at the
  well, the dust at the stone): the same item that sits on the quest's row in the Flow
  Tracker. Not at the quest's turn-in, not while mounted, and with an enemy targeted the key
  stays with the fight (click the icon in the Flow Tracker for an item you use on an enemy).
  "The Flow key uses a quest's item at its stop" in Flow Settings (Quests) turns it off.

## 0.35.186
- The Flow Tracker's title showed its locked stops as "9...": "9 blocked" didn't fit beside
  "1 here, 29 stops". It's now a small lock and the number, and the title's tooltip says
  what the lock means.

## 0.35.185
- **The quest's item on its Flow Tracker row: click to use it.** A quest that hands you
  something to use (a totem for a well, dust for a stone) shows that item's icon at the
  right end of its row in the Flow Tracker. Click the icon and the item is used; hover it
  for the item's tooltip. Flow takes the game's own "quest item" for the quest where the
  client has one, else the item the quest data (Questie) says the quest gives you, when
  it's in your bags and has a use. The icon can only be placed out of a fight (the game's
  rule for anything that uses an item): one that should appear or go during a fight does so
  when the fight ends. `/flow questitems` lists what Flow found.

## 0.35.184
- **A lift is learned going down too.** Flow only learned a way between maps when you rode
  INTO a walled place. A druid who flew into Thunder Bluff and rode the lift down had taught
  it nothing, and it still knew no way up. A lift ride now counts in either direction (the
  rim, a jump off the edge and a city wall still don't).
- **The "Waypoint" tooltip no longer covers the spot you're about to click.** It sits down
  and to the right of the cursor and follows it.

## 0.35.183
- **Flow Improvements: a link icon and a hide icon on every row.** The link icon, or a click
  on the row, opens what the improvement is about: for a stop, its card (where it is, "Go
  here next", "Point the arrow here"). The hide icon puts the row under Hidden; a click on
  the row no longer hides it.
- **Improvements lead you there.** Training leads to your class trainer even while the route
  has that stop locked (not enough money yet) or you've hidden it; a class quest leads to
  its giver, or to its next step when it's in your log. And a spell that waits for another
  ("Maul: after Bear Form") now links to where that other one comes from: the Bear Form
  quest's stop. A stop with no known place says why in chat.

## 0.35.182
- **The Flow menu, tidied.** Every Flow menu (the arrow's, the Flow Tracker's, a stop's, the
  Flow Router's Route button) now has the same sections in the same order, each one a row
  that pops out: **Order**, **Route includes**, **Go to the nearest...**, **Your waypoint**,
  **Dungeons**, **Party**, **Stops on the map**, **Arrow**, **Keys**, **Extras**, **Flow
  windows**. Nothing is loose at the bottom any more (two rows used to be called "More"),
  and nothing is listed twice (the faint profession arrow was). "Unhide all stops" is under
  Route includes, the arrow's look is its own section in every menu, and Flow Settings, Flow
  Improvements, Flow Professions and Flow Setup open from Flow windows. A section that is
  one switch says "on" or "off" beside its name.
- **Text-to-speech has a switch you can find.** NPCs reading their words aloud is Flow's
  "Spoken" extra; it was only in Flow Settings, under "Bonus mode". It's now a tick in every
  Flow menu: Extras > "NPCs read their words aloud (text-to-speech)". Flow Settings names it
  text-to-speech too, and `/flow bonus off` still turns all extras off.
- **Flight paths are ways between maps too.** `/flow gates` now lists the flight paths Flow
  knows and the people who carry you (the druids' flight masters), beside the ways on foot.
  And for a walled place with no way known on foot (you flew into Thunder Bluff, so Flow
  knew no way out): when flying from a flight master you know gets you nearer your stop,
  that flight master is the way. The arrow leads there and says where to fly. Flow learns
  flight paths when you open a flight master's map.

## 0.35.181
- The intro on the arrow after a login or /reload said "no quest database" while Questie was
  installed and still starting up. It now says "Questie starting up" then, "Questie linked"
  once Flow can read it, and "no quest database" only when there is none.

## 0.35.180
- **On a flight, the arrow tells you about the flight.** You can't steer in the air, so its
  two lines become "Flying to Thunder Bluff" and "landing in ~2m 10s, then: Train 1 spell(s)
  at your class trainer". It did some of this for flights taken from a flight map, but a
  flight that starts with a word to someone (the druids' ride out of Moonglade) wasn't seen
  as a flight at all: the arrow showed the walking time (11 minutes, in the air). Flow now
  notices any flight, takes where it lands from the ride you were standing by, times it the
  first time and counts down from then on. A /reload in the air keeps the flight.
- **Flow Improvements: one line an entry.** In the button's tooltip a long entry wrapped
  under its number. Each numbered entry now stays on one line, the tooltip may grow to
  twice its usual width for it, and one longer still ends in "..." (the list has it whole).
  The list itself also widens for its longest row, up to twice its usual width.

## 0.35.179
- **No crack in the beam.** Standing on a waypoint, the light through the ring is one picture
  drawn upright and again mirrored below it, and a thin dark line showed where the two met
  (the picture has a see-through row round its edge). Both now end on the picture's
  brightest row, so they meet with nothing between.
- **The easy button's key is written above it**, the way CTRL, SHIFT and ALT are above the
  smaller icons beside it. It used to sit in the corner of the icon, over the spell's picture.
- **"Waypoint".** Holding Ctrl over the world map turns the cursor into the map pin (a click
  sets your waypoint): that stays as it is, and the first two times a tooltip at the cursor
  says "Waypoint".
- **Menus:** the "Go to the nearest (your waypoint)" section is now "Go to the nearest...",
  and "Shortest path" (the default) is listed above "Most XP first", in the menus and in the
  Flow Router.
- For developers: `tools\look.ps1` saves a picture of the game's window (only that window),
  so Claude can check how something looks while you play. See CLAUDE.md.

## 0.35.178
- **The way back from Moonglade.** "How do I get back now? Where do I go from Moonglade?"
  Flow knew the way in (Teleport: Moonglade) and no way out, so the arrow pointed across all
  of Kalimdor. The way out is a person: Bunthen Plainswind (Horde) and Silva Fil'naveth
  (Alliance) fly druids home for free. While a druid is in Moonglade and the next stop is
  outside it, the arrow now leads to them and says so ("140 yd to Bunthen Plainswind: he
  flies druids to Thunder Bluff, free"), the panel says the same, the map's path ends at
  them, and the route counts the flight, so what's in Thunder Bluff comes next. A stop next
  door (Felwood) is still walked. `/flow rides` lists them; more can be registered
  (`ns:Register("ride", ...)`).
- **Set your hearthstone, in the right place, before you leave.**
  - Only Alliance inns were listed, so a Horde character never got the "Set hearthstone"
    stop at all. Thunder Bluff, Bloodhoof Village, Orgrimmar, Razor Hill, the Crossroads,
    Camp Taurajo, Brill, Undercity, the Sepulcher and Sun Rock Retreat are in now, with
    Stormwind, Ironforge, Darnassus and five more Alliance towns.
  - **A city beats a village.** In Thunder Bluff with your home in Bloodhoof Village, the
    route gets "Set hearthstone: Innkeeper Pala (Thunder Bluff)" as you arrive. Walking back
    down into Mulgore doesn't offer Bloodhoof Village again; a town far from your city (the
    Crossroads) is still offered when you get there.
  - **Home first, then the trip.** A stop that's a teleport away (Moonglade) waits for the
    "Set hearthstone" stop where you are. Hide that stop and nothing waits.
  - The arrow's panel says when your hearthstone then a run is clearly the quicker way to
    the next stop (an estimate: Flow never uses it for you), and `/flow nav why` says where
    your home is and whether the stone is ready.

## 0.35.177
- **Flow's right-click menus fold.** The menu on a stop, the arrow, the Flow Tracker and the
  rest used to be one long list. Now the part about the thing you clicked is open as before,
  and each section after it (Order, Route includes, Arrow, ...) is one row that says what
  it's set to ("Order  Shortest path", "Route includes  4 of 6"). Point at the row, or click
  it, and its entries pop out beside the menu. Ticks you set in a pop-out keep it open.
- **The easy button suggests a drink again.** It never did, with water in the bags. Two
  things could cause that and the saved data can't say which, so both are covered: where the
  game hides your mana (as it hides your health here) Flow now counts you as low when one of
  your heals is out of reach, and a drink is recognised by any "restores ... mana" wording
  (a fraction in the number was enough to miss it) or by its use being the Drink spell.
  `/flow rot why` has a new "Drink:" line that says which it was: your mana as the game
  reports it, whether a heal is out of reach, and which drink Flow would take.
- **Locked stops say why in a few words.** "Flow doesn't know where: Questie has no spot for
  Fish Chunks. Your quest log says how." ran out of the Flow Router and across the quest log
  beside it, once for every such quest. The row now says "no known spot" (or "no known
  seller", "needs a Mining Pick", ...), the reason's column can't grow past its share of the Router,
  and the whole sentence is in the stop's tooltip and in chat when you click the row.
  These stops are quests with no place on the world map that Flow can read: a dungeon
  (Ragefire Chasm), a battleground, something you craft, or one of WoW: Forever's own quests.

## 0.35.176
- **The next profession tier waits until you can pay for it.** Third and, this time, checked
  answer to "Journeyman Skinning ... I don't have it, but it is taking me there". Flow read
  the trainer's own line today: Journeyman asks for skill 50 and no level, and costs 5 silver.
  The skill was there (58); the 5 silver wasn't (2s 30c); and the stop had no price, so the
  route sent you to a trainer you couldn't pay. The stop now carries the tier's price (what
  that trainer, or any profession's trainer, charged for it; 5 silver for Journeyman until
  seen), and the route skips it until you have the money, as it does for your class trainer.
  0.35.173 blamed the profession list and 0.35.174 a level rule; both were wrong.
- **Leaner bags**, from going through a druid's 40 slots:
  - **No auction price known: to a vendor.** Green gear and better materials you have no use
    for used to be held with the auction house mark. They go there now only on a price Flow
    has seen that beats the vendor after the house's cut and the listing fee (a listing that
    doesn't sell costs the fee); with no price known they're sold to a vendor. Rare (blue)
    tradeable gear is still never vendored unseen. "Sell what has no auction price" in Flow
    Settings (Loot and selling) turns this off.
  - **Ammunition your class can't shoot** (bullets in a druid's bags) is sold.
  - **Spell reagents of other classes** (a Light Feather is a mage's and a priest's) are sold.

## 0.35.175
- **Bear Form: the class quest in your log comes first.** "Moonglade" was in the log, but
  its stop is at the far end of Kalimdor, so the route left it for last and the Flow Tracker
  never sent you. A class quest that leads to a spell you don't have is now a milestone: it
  isn't put off for being far or in another zone. And a druid's **Teleport: Moonglade**
  counts as travel: a stop in Moonglade is one cast away, the arrow says "cast Teleport:
  Moonglade", and its panel says so too (or, if you don't know the spell yet, where it comes
  from). Other travel spells: `ns:Register("travelSpell", ...)`.
- **Thunder Bluff's lifts, not its rim.** Walking along the edge of the bluff the game's map
  flips between Mulgore and Thunder Bluff, and Flow took each flip for a way up: four in
  twenty minutes, on a mesa with two lifts. A way into Thunder Bluff is now learned only when
  you stood still as the map changed (a lift carried you). The ones learned before are
  forgotten: ride a lift up once more.

## 0.35.174
- **A quest in your log is always on your route.** Thunderhorn Cleansing and Stalk With The
  Earthmother were in the log but not on the route: Flow dropped any objective it had no place
  for. Now: an objective that's "do this at a place" (Cleanse the Thunderhorn Water Well) is
  a stop at the place the quest data has for it; one the quest data has no place for goes to
  the game's own marker for the quest when the game has one; and where neither knows, it's on
  the list with a lock and the reason ("Flow doesn't know where: no spot for Pine Salve. Your
  quest log says how"), instead of not being there at all. The same for a finished quest with
  nowhere known to hand it in, and for a quest the quest data doesn't have.
- **The class quest for a spell is always a stop.** Flow Improvements said "Get Bear Form
  (class quest)" while the route never went there: the quests to pick up are chosen by zone
  and level, and a class quest can fall outside both. The part of the chain you can pick up
  now is worked out on its own and always put on the route ("Accept: Heeding the Call (Bear
  Form)"), and the improvement names the quest and links to that stop. `/flow nav why` says
  where each class quest stands.
- **Upgrades at vendors.** Gear a vendor sells carries the same badge as your bags and quest
  rewards: per spec, a green arrow up (better than what that spec wears), a red one down, or
  a dash. When something for sale is better for the spec you level as, Flow says so once in
  chat with the price.
- **Profession tiers: the trainer's word decides.** Flow now reads what a profession trainer
  says about the next tier each time you open one (the level and skill it asks for, the
  price, whether you can learn it) and goes by that. (This entry first said WoW: Forever asks
  for more than classic's skill 50 for Journeyman. It doesn't: see 0.35.176.)
- **Click bindings: a false alarm fixed.** 0.35.171's check expected the buttons under other
  names and called a working left and right click dead (also in Flow Improvements). Your
  click bindings are the game's defaults; that wasn't why party frames ignored clicks.

## 0.35.173
- **Professions are read from every list the game has**, not only its two profession slots:
  the slots, the trade skill lines and the profession's own spell, put together. A profession
  Flow can see you have but can't read the skill of is yours all the same: no trip to its
  trainer, and no skill-ups planned from a number it would have to make up. `/flow skills`
  shows what each part of the game reports (also in the diagnostics).
  (This was meant to stop the route sending a druid to the Skinning trainer too early. It
  wasn't the cause: the slots had Skinning all along. The real fix is in 0.35.174.)

## 0.35.172
- **The way up Thunder Bluff, and into the next zone.** The game gives add-ons no map of
  walkable ground and no heights, so a stop on the bluff and one at its foot looked a few
  yards apart and the arrow pointed through the cliff. Flow now learns the **ways between
  maps**: each time you walk (or ride a lift) from one map into another, the spot is kept, for
  all your characters. A stop in another part of the map then goes by the way you've used:
  the arrow leads to the lift ("by the way into Thunder Bluff"), then on; the route counts the
  ride, so everything on the bluff is done together instead of mixed with stops below; and
  the map's path bends through it. Capital cities are walled: where Flow doesn't know a way
  in yet, the arrow's panel says so, and one trip in teaches it. `/flow gates` lists them.
  (One ride up each lift after this update: Flow can't tell lifts from old trails.)
- **The dots follow the path.** On the world map the stretch from you to your next stop is
  drawn along the trail the arrow is following, through the gate or the cave's entrance, not
  as a straight line; later stretches bend through their gates and entrances too.
- **Trails you've walked are used by default** ("Arrow follows paths you've walked" was off
  unless ticked): round a cliff or along a road you've walked before, when that's at most half
  again as long as the straight line. Flow still has no terrain data: in places you've never
  been it points straight.
- **A recipe isn't bought long before you can learn it.** "Buy Recipe: Longjaw Mud Snapper"
  (it needs Cooking 50) was on the route at Cooking 32, and once bought Flow asked you to use
  a recipe the game wouldn't teach yet. A bought recipe now joins the route when your skill
  is within 10 points of it, and "use it" waits until you can.

## 0.35.171
- **Auto attack starts at the pull.** Casting at an enemy doesn't turn your auto attack on in
  WoW: Forever, and your key can't change once the fight is on, so a caster never swung. Now,
  with a new enemy targeted and no fight yet, the first press of your key turns auto attack on
  (instant, the game's own Start Attack: on, never off) and your opener comes with the next
  press. If two presses don't start it, Flow lets it go and shows your opener. Off: "Start
  auto attack at the pull" in Flow Settings (Your easy key). While it's on and the enemy is
  out of reach the game may say "You are too far away". One enemy can be left out:
  `ns:Register("noAutoAttack", "<its name>", { why = "..." })`.
- **The heal prompt clears when your health is full.** Your health is hidden from add-ons
  here, so Flow only counted down by the clock and could ask for a heal for a minute at a full
  bar. The game still says when your health changes: out of a fight, six seconds with no
  change means it's full, and the prompt goes.
- **"Show on map" and "Select in quest log" open the map** when it's closed. The game opens
  its own window (Flow passes your click to the zone name over the minimap, or the Quest Log
  button), so Flow's code still never runs the map. In a fight the links do what they did.
- **Clicking a party member does nothing?** `/flow clicks` lists what each mouse button does
  on unit frames (the game's Click Bindings). Binding a spell to the plain left or right
  button takes it from "Target" / "Open menu", and moving the spell to a modifier later
  doesn't give it back: the plain click is left with nothing. Flow says so (also in Flow
  Improvements) and where to fix it. `/flow under` says what's under the mouse.
- **`/flow inventory`**: every item in your bags with what Flow would do (sell, auction house,
  keep), why, which rule said so, the vendor price and the last auction price. Saved with the
  diagnostics, to go through the bags slot by slot.

## 0.35.170
- **The path on the world map moves.** Its dots drift slowly from each stop toward the next,
  so you can see which way the route goes. The game moves them, so it costs Flow nothing while
  they drift. "Path moves along the route" in Flow Settings turns it off (`/flow map move off`).
- **Path opacity**: a slider in Flow Settings (Finding your way), from barely there to solid.
  50% is the look it had (`/flow map opacity 10-100`).
- **Shortest path is the default route order** for a character that never chose one (it was
  Most XP first). Your own choice stays as it is.
- **Flow Settings are grouped by when you use them**, not by which part of Flow they belong
  to: Your easy key, In a group, Finding your way, Quests, Loot and selling, New spells and
  professions, On your screen, Just for fun. WoW's own settings (Flow's suggestions) stay
  apart, at the bottom. Nothing was removed; the ticks only moved.
- **Show WoW's quest tracker**: a tick in Flow Settings (On your screen) and in the Flow
  Tracker's right-click menu. With Questie's tracker off, the game's own came back at every
  /reload; unticked, Flow hides it and keeps it hidden. "Hide Questie's tracker" now reads
  "Show Questie's tracker", so both ticks say the same thing.
- **Flow buttons on WoW's windows**: a small button in the title bar of the game's talent
  window opens Flow Talents; the spellbook has one for Flow Key Bindings, the profession
  window for Flow Professions, the character window for Flow Improvements. Nothing opens until
  you click. `/flow buttons` lists them; "Flow buttons on WoW's windows" in Flow Settings turns
  them off. (If one doesn't show on your client: open that window, type `/flow buttons`, and
  the window's name is in the diagnostics.)
- The "press audit" self-test failed on its second run in a session (it counted a press left
  over from its first); it now cleans up, and no longer writes to your log.
- For contributors: `docs/MERGING.md` is how pull requests are merged, with the list of what
  review keeps finding; CONTRIBUTING.md has the short version to check before sending one.

## 0.35.169
Fixes from the review of pull requests 18 to 22 (0.35.164 to 0.35.168):
- **Profession window:** the goal box shows only when there is something to make (it said
  "nothing to make here" with a dead "Make 0" beside the make-now list), and on a narrow
  profession window the lists sit under it instead of over it.
- **Cannibalize:** asking how far the corpse is goes through Flow's guarded check (the game
  forbids that question in a fight). With a corpse to eat, the other ways to heal up are still
  offered on Ctrl and Alt + key.
- **Buff button:** its "what's next" list read every buff of yours ten times a second, in
  fights too; now once a second, out of a fight.
- **Route planning with flights:** your speed and each pair of flight masters are worked out
  once a plan, not for every pair of spots; with fewer than two known flight masters the
  planner isn't asked at all.
- **Only the dungeon run** is a tick of its own under what the route includes (the three
  routes it sat with are ticks since 0.35.157), kept per character. A run you prepared no
  longer forces its "only if you pass by" quests to the front of the route.
- **Artisan Cooking, First Aid and Fishing** go on the route at skill 225, which their quests
  ask for, not 200. A capped profession whose trainer Flow can't place is listed with the
  reason instead of vanishing.
- **Guides:** Thorium needs Mining 245 (not 230). Cooking 225 to 250 goes through Monster
  Omelet and Tender Wolf Steak again. The enchanting rods are named, count when they carry
  another item number on this client, and no longer ask for a Blacksmithing stop nobody plans.
- Self-tests: one called an item function Forever doesn't have (so it failed at every login),
  one only held on an English client.

## 0.35.168
- **Profession guides: Tailoring, Leatherworking, Alchemy, Enchanting and Engineering, 1-300.** Each follows
  the cheapest levelling route: trainer recipes plus the fewest bought patterns (Runecloth Gloves; Wicked
  Leather Gauntlets and Runic Leather Headband; Superior Mana and Major Healing Potion; the Enchanting formulas
  for Minor Agility, Lesser Strength, Lesser Mana Oil, Greater Stamina and Superior Defense; the Thorium Widget
  and Thorium Tube schematics), with vendor prices for the thread, dye, vials and rods they need. Herbs come
  from Herbalism nodes; cloth, leather and enchanting dust show as Auction House buys. Enchants say which rod
  they need and Engineering says when you need the Arclight Spanner; an engineer's Blacksmith Hammer is kept.
  The Artisan trainer is the one each profession really uses (Annora in Uldaman for Enchanting).
  (Thanks, BIMpossible: pull request 22.)

## 0.35.167
- **Profession guides: the recipes to 300.** Cooking now goes past 225 with the bought Artisan recipes the
  levelling guides use (Monster Omelet, Tender Wolf Steak, Spotted Yellowtail, then Nightfin Soup, Sunscale
  Salmon, Mightfish Steak, Lobster Stew and Baked Salmon), with their vendor prices and the fish they need.
  Blacksmithing 265-300 is Imperial Plate: its plans are quest rewards, so the stop says to accept Derotain
  Mudsipper's quest in Gadgetzan (and why) instead of "buy". Thorium Bars smelt from Thorium Ore, and Mining
  knows the Mithril and Thorium skill colours. The last three bandages are learned from your side's Triage
  doctor, not the city trainer.
  (Thanks, BIMpossible: pull request 21.)

## 0.35.166
- **Dungeon key: the quests and the route show.** The run's tooltip, its menu and the "Prepare" chat line now
  list each quest: what to pick up, who gives it and in which zone, the lead-ins, the ones in your log and the
  ones that start inside. Once you prepare a run, the route goes to the pickups first and then to the entrance
  (the entrance used to show only once every pickup was in your log, so the route never said where the run
  went). A giver Questie can't place is named on the entrance stop.
- **Route: Dungeon run.** A fourth choice next to Quests only / Optimal / Completionist in the Route menu (and
  "Route: only this run" in a run's own menu): the route holds only that run's stops: its quest givers, the
  objectives and turn-ins of its quests in your log, then the entrance. The run's quest givers on the other
  continent now get pins on that continent's map and rows in the Flow Router marked with where they are, and
  when nothing is left on your side the arrow says how to cross (zeppelin or boat). Picking another route or
  cancelling the run turns it off.
- **Travel time, flights counted.** When a stop can be done at more than one spot (a forge, an anvil, a cooking
  fire, a trainer), Flow picks the one quickest to reach, counting the flight paths you know, not the one
  closest in a straight line. Every forge and anvil you've used and every Blacksmithing and Cooking trainer's
  is now a choice. Smelting no longer counts for half, so the plan doesn't send you far out to smelt.
- **Cannibalize.** Undead: after a fight, hurt, with a dead humanoid or undead targeted close by, the buff button
  and the Flow key show Cannibalize before food or a bandage (turn it off in Buff items).
- **No heals above 80% health.** The buff button and the Flow key no longer suggest food or a bandage
  to heal while you're above 80% health.
- **No learn tips for professions you don't have.** Recipes and patterns for a profession you lack, or need
  more skill than you have, are no longer offered as "Learn" in your bags.
  (Thanks, BIMpossible: pull request 20.)

## 0.35.165
- **Professions: training goes on the route, and plans stop at your cap.** The next tier (Journeyman, Expert,
  Artisan) is now a route stop from 25 points below your cap, as soon as your level allows, for every
  profession you have. Cooking, First Aid and Fishing get their Expert book (buy it, then read it) and their
  Artisan quest instead of a trainer. The skill plan no longer plans past your cap: Cooking 62 of 75 plans to
  75, then "Train Journeyman Cooking", instead of buying 45 apples for points you can't get yet. Vendors of the
  other faction are no longer picked for a "Buy" stop.
- **Quests: more checks before planning a pickup.** Flow now leaves out quests over their highest level, parts
  of a quest you aren't on, breadcrumbs for a quest you're already on or past, quests Questie marks as never
  offered, and quests that need a reputation, profession skill or spell you don't have. Lead-in quests count
  as done as soon as the game says so, even before Flow's list has them.
- **Buff button: Well Fed food before a bandage.** Hurt after a fight and not Well Fed with the food for it in
  your bags: the button shows the food first, since one meal heals you and buffs you.
- **Well Fed food first.** Not Well Fed and carrying the food for it, the buff button and the Flow key show
  that food before elixirs, weapon stones, oils and your buff spells (it lasts longest, and you sit to eat).
- **Buff button: lure for your fishing pole.** With a fishing pole on and no lure on it, the buff button shows
  "Put <lure> on your pole", lit, anywhere (not only at a fishing stop). It picks the lure with the biggest
  bonus you carry and can use first, the smallest last. Healing up after a fight still comes first. At a
  fishing stop without your pole on, the button shows "Equip your Fishing Pole" (your weapons go back on when
  you leave, as with the Flow key). Then it casts your line, and with a buff key set (/flow buffkey Q), that
  key reels in while the line is out: press it when the bobber splashes.
- **Professions: follow the levelling guides' path.** The skill plan now makes what the public levelling guides
  make at each skill, instead of grinding one recipe on until it turns grey (Cooking 62 no longer says 105
  Charred Wolf Meat). Cooking has a Horde path (Kodo, Strider Stew, Lizard Tail) and an Alliance path (Bear
  Meat, Crab, Wolf Kabob) to 130, then Omelet and Roast Raptor to 225; fish you catch stand in for the meat
  they match. First Aid runs to 300, Blacksmithing to 270. Recipes sold by a vendor get a "Buy" stop, and the
  plan and profession window say when the guides switch recipe. Recipes only a quest teaches are left out.
- **Buff button: shows your next buff ahead of time.** Out of combat the blue buff button now always shows the
  next buff it would do (a missing aura or blessing, your stone or oil, buff food), faded, so you can use it
  when you choose. It lights up only when a fight is near: an enemy targeted, a kill stop, or just after a fight.
  Your bandage or food when hurt and the campfire steps are faded the same way until then. Hover it for why.
  (Thanks, BIMpossible: pull request 19.)

## 0.35.164
- **Profession window: make-now list is honest about chance.** Orange rows say "sure skill points"; yellow and
  green say "maybe ... (not every time)", since a couple of yellows can give nothing. On the same number of
  whole points, the sure recipe now comes first.
- **Profession window: the goal gets its own box.** What Flow wants you to make next (with its materials and
  the Make button) now sits in its own box under the right side of the profession window, with a legendary
  orange border. The box under the left side keeps only the lists: make now from your bags, cheapest to buy,
  and the upgrades fold-out.
- **Map: a quieter next-stop marker.** The stop you're heading to on the world map is smaller (12 instead of 16)
  with a thin, faint white ring instead of a bold one.
- **Profession window: make now from your bags.** A new list above the cheapest one shows the recipes your bags
  can make right now that still give skill, most skill points first, with how many you can make.
- **Profession window: cheapest recipes for a skill point.** Under the profession window Flow now lists the
  three recipes that cost the least in materials for each skill point, cheapest first. Costs come from auction
  prices Flow has seen, then vendor prices. Hover a row for its materials; click it to show that recipe.
  (Thanks, BIMpossible: pull request 18.)

## 0.35.163
- **Fixed a blocked action** ("Flow has been blocked from an action only available to the
  Blizzard UI"). The cast recorder asked the game how far your target was on every cast in a
  fight, also with a friend, yourself or nothing targeted, which the game forbids there. It now
  asks in a fight only about an enemy.
- **Press audit: does the key cast what the icon shows?** At every key press Flow notes what
  the icon showed, what the key was really set to cast, and what was cast. A press where the
  icon and the key disagree is kept, with a screenshot of that moment (`/flow audit`;
  `/flow audit shots off` for none). `/flow mark [note]` notes "it just happened" yourself.
- **Hit a lot in a fight: a heal that lands at once.** Flow advised Rejuvenation; you healed
  six times and each time with Healing Touch, and left 48 Rejuvenation prompts alone. A heal
  over twelve seconds doesn't answer being badly hurt, so the advice is now your quickest
  direct heal (Regrowth once trained, else Healing Touch), and Shift + key casts the same.
- **Druid caster: Entangling Roots on Ctrl + key** (Moonfire on Alt when no potion holds it).
  Roots is what Flow asks for most in your fights (18 times against Moonfire's once).
- **Flow Talents: "Take these points"** spends your unspent points on the gold talents, after
  you confirm. All or none: if the game refuses one, nothing is kept.
- **Every Flow window's X closes it in a fight too** (six windows used the game's own close
  handler, which can't close an add-on window in combat; Escape still worked).
- **Flow's buttons sit under the game's own windows** (game menu, Settings).
- **The arrival beam is mirrored below the ring**: it fades down as it fades up.
- The menu has "Show keys bound straight to spells"; `/flow test` isn't run in a fight.

## 0.35.162
- **The queue: four things on one key.** Right of the easy button, each a little smaller, are
  the three things your key casts with a modifier held, the modifier written above each:
  - **CTRL**: your second attack (Moonfire while the key casts Wrath; a cat's finisher; a
    bear's Swipe). Between fights it's the next way to heal up (food while the key bandages),
    or the shown heal or buff on a friend you target.
  - **SHIFT**: your quickest heal, on you.
  - **ALT**: your healthstone or healing potion. Without one, the spell that holds or stops
    your target (Entangling Roots, Bash, Hammer of Justice).
  Hold a modifier and the big icon becomes that spell, with a flash and "CTRL+" beside it. In a
  fight the game lets no add-on change a key, so all four are set at the pull and stay; the one
  Flow advises pulses gold, so "press Moonfire on your bar" is now "press Ctrl". Advice that's
  on none of the four still shows in the corner. They replace the "on deck" icons.
- **Why:** you play on the key. In one evening's combat log none of 221 casts was Moonfire,
  though Flow advised it all night, and in one death a heal was advised 65 times without
  Shift + key being pressed once.
- **Shift + key and Alt + key are set the way the game looks them up.** They were set in a way
  the game's own rules only find when no modifier is held; with Shift down, by those rules,
  the press falls through to the key's own spell (Wrath, not your heal). This comes from
  reading the rules, not from seeing it in play (the modifiers went unused): the next fights'
  diagnostics will show what each press cast.
- The diagnostics count Ctrl, Shift and Alt + key presses per fight, and `/flow key test` lists
  what each casts and is bound to.

## 0.35.161
- **A `/reload` is always enough.** WoW: Forever loads new files on `/reload` too (older WoW
  clients needed a restart for them). Checked by adding a file while the game ran: it loaded at
  the next `/reload`. Flow, its update message, its guides and its notes for AI assistants no
  longer say "restart WoW"; a self-test keeps watch in case that ever changes.

## 0.35.160
- **"Heal: SHIFT+" in gold beside the easy button** while Flow advises a heal in a fight and
  your key holds another spell. In your last death Flow advised a heal 65 times in 80 seconds
  and Shift + key, which casts it, was pressed 0 times: the small corner icon was too quiet.
- **The Well Fed countdown costs nothing while idle.** It read your buffs ten times a second
  whenever the easy button had nothing to show (0.9 ms a second since 0.35.156); now only
  from the moment the button shows Well Fed food until the buff lands.
- Self-tests: three heal tests failed when you reloaded as a ghost (a ghost is never advised a
  heal); they now wait until you're alive. The profession arrow's tests follow the new route
  ticks.

## 0.35.159
- **Flow learns from what you cast.** In every fight, each spell you cast is set beside what the
  easy button advised at that moment: cast as advised, your key while the advice was a spell
  on your bar, or your own pick. For the differences Flow notes the situation (moving, the
  enemy on you, the target far, hurt, low mana, the advice out of range or on cooldown...), and
  each fight remembers its choices, so fights with a choice can be set beside fights without
  it. `/flow choices` shows the tally: what you do differently, when, and what it did to kill
  speed. The rotation is then changed from that report, reason first, never as a blind copy.
- The diagnostics now keep that tally and what the fight profiler has learned (`/flow fights`).

## 0.35.158
- **Flow Talents** (`/flow talents`, or the "Spend N talent points" advice): your talent trees
  as the game has them, with Flow's levelling build laid over them. Gold is what to take with
  the points you have now; the line under it says what comes at each of your next levels; the
  title says where the build ends up. Hover a talent for the game's own text and why it's in
  the build. It's a reference to read beside the talent window: Flow never spends a point.
- **Druid build**: Improved Wrath first (you cast until Cat Form at 20), then down the Feral
  tree, Heart of the Wild after its last row: 5 / 41 / 5 at level 60. Other classes see their
  trees, without a build yet.
- **Unspent talent points are noticed on Forever.** The reminder and the advice read the old
  talent system's count, which this client doesn't have; they now read the game's own.
- The diagnostics now keep each talent's text and what it leads to, to check builds against.

## 0.35.157
- **Tick what your route includes.** The three routes (Quests only, Optimal, Completionist) and
  their Professions switch are now one tick each, in the route menu (the Flow Router's "Route:"
  dropdown, or right-click the arrow): **Current quests**, **New quests**, **Low-level quests**
  (grey ones too: the old Completionist), **Class trainer, weapon skills, riding**,
  **Professions** and **Repair, selling, hearthstone**. Tick any mix; **Select all** and **Clear
  all** do it in one click, and the menu stays open while you choose. Hover a tick to see what
  it covers. Your saved route moves over to the same ticks by itself.
- **Professions: on the route or on their own arrow**, right under the Professions tick ("on
  their own faint arrow"). It no longer needs the Optimal route.
- **Go to the nearest** repairer, vendor, flight master, innkeeper, mailbox or banker sits
  right under those ticks, one click each.
- **Fewer route refreshes.** The game's "quest log updated" event fires even when nothing in
  your log changed, and each one refreshed and re-planned the whole route (25 times in six
  minutes of play). Flow now refreshes only when a quest, a count or a completion really
  changed.
- `/flow nav include all|none|<kind> on|off` sets the ticks; `/flow nav quests|optimal|complete`
  still work.

## 0.35.156
- **The easy button comes up as soon as you target an enemy.** Too far for anything, it shows
  the spell you'd open with, tinted red and saying "Out of range", instead of staying hidden
  until you're close.
- **Well Fed countdown.** When the easy button gives you Well Fed food and you start eating, it
  counts down the 10 seconds to the buff in aqua ("Well Fed in 7"), so you know when you can
  stand up. It only shows; the key never eats a second one.

## 0.35.155
- **The quest log and the Flow Router are separate.** Each opens and closes with its own
  button, and both can be open at once: the Flow Router sits just right of the map, so right of
  the quest log, instead of covering it. The quest log key (L) no longer closes the Router. On
  a maximised map with no room on the right, the Router sits inside the map's right edge, left
  of the quest log.

## 0.35.154
- **No more waypoint on your character.** A "make it where you stand" stop (like "Make 1 x
  Charred Wolf Meat") follows you, but the world map pinned it where you stood when the route
  was last planned: right on you after each re-plan, or somewhere you'd left. It now gets no
  pin, area or line on the map; it's still listed in the Flow Router and Flow Tracker.
- **The Flow Tracker and Questie's tracker are separate.** Opening one no longer folds the
  other: either, both or neither can be open. (`/flow tracker flow|fold` opens or folds Flow's.)
- **The Flow Tracker's title no longer runs under its +/- button**: a long "N blocked" is cut
  short instead.
- **FLOW in the login spin is half see-through**, so the arrow shows through it.

## 0.35.153
- **The Flow key's biggest cost, gone.** Looking for quest NPCs to heal (like "Injured
  Deathguard healed") checked every stop of your route around you, ten times a second, even
  when no stop needed healing: 2.2 ms of work a second, more than choosing your spell. It now
  knows which stops need healing once per route (usually none) and checks only those. The
  "where you are" check skips stops whose spawns are nowhere near you, the same way the map
  does since 0.35.150.

## 0.35.152
- **Fewer route refreshes.** When the profession plan checks whether a craft would be a gear
  upgrade and the item doesn't exist on this client (item numbers differ on Forever), the
  game's "no such item" answer refreshed the whole route, and the refresh asked again. Such an
  item now simply counts as no upgrade. Since 0.35.130 the route has been refreshed about twice
  as often as before.
- **`/flow perf` says why the route refreshes.** Under "route: gather stops" it lists what asked
  for each refresh (a quest update, a skill change, money, the 30-second check...), how often,
  and what those refreshes cost; under "gather: skillplan", the time each profession's plan
  takes.

## 0.35.151
- **`/flow perf` says which Flow Action costs.** Flow Actions (the key's loot, equip, learn,
  fishing and crafting steps) turned out to be the easy button's biggest cost, about four times
  choosing the spell. Its row now lists the steps that took the most time, with each one's
  worst moment, so the next fix goes where the time is. The rotation's own row counts real
  ticks (ten a second) instead of every frame.

## 0.35.150
- **Flow uses less of your computer again.** Since 0.35.140 Flow had grown from about 9 to 12
  ms of work per second. The "in this area" check on the map and Flow Tracker now rules out an
  objective nowhere near you at once instead of checking its spawns one by one; whether you can
  farm a material in this zone is worked out once per route update instead of every time it's
  asked; and the easy button stops making two small throwaway functions ten times a second.
  `/flow perf` now times choosing the spell, Flow Actions and the status icons on their own
  lines, so the next slow spot shows exactly where it is.

## 0.35.149
- **Profession window: upgrades show their materials.** Flow now reads each recipe's materials on
  this client (it saved none before, so every upgrade said "open this window again"). Hover an
  upgrade for what it takes and what you have; click it to show that recipe in the profession
  window. Make works in the new-style window too, and hover text sits beside the panel instead
  of over its Make button. When your next skill-up recipe has nothing to make it from yet, the
  window names it and what to gather, and it updates as soon as the plan does (an upgrade you
  just made stops being asked for). (Thanks, BIMpossible: pull request 17.)

## 0.35.148
- **Quests an NPC doesn't give.** Questie lists some of Forever's own quests with nothing to
  do first (a second "Arugal's Folly", "Return to Quinn (Again)", "Wild Eyes"), so Flow sent you
  to accept them early. Now one talk with the giver is enough: if a quest you could take isn't
  among what they show, its stop goes for ten minutes, and for a day when it's missing again.
  It also counts when the NPC only takes a hand-in or opens one quest without a list. Quests you
  can't take yet (the next part of a chain, a higher level) are never judged. (Thanks,
  BIMpossible: pull request 16.)

## 0.35.147
- **Bandages, food and the campfire on the buff button** (when it's on: `/flow buffbutton on`).
  Hurt after a fight, the blue buff button offers your bandage or food; by a campfire, once the
  button has its own key (`/flow buffkey Q`), it places your camp objects and its key sits you
  down. The Flow key then keeps to the fight, loot and gathering. Your recovery order still
  holds: a heal spell on the Flow key waits while a bandage or food you put first is there.
  (Thanks, BIMpossible: pull request 13.)

## 0.35.146
- **Dungeon key: a gold key atop your quest list.** A dungeon run worth doing (or the one you
  prepared) shows as a gold key above the top-left corner of your quest list (Questie's, else the
  Flow Tracker), not as an icon above the Flow key. Hover it for why, click it to prepare the
  run. Restart WoW once: a new picture. (Thanks, BIMpossible: pull request 15.)

## 0.35.145
- **Professions: a switch of their own.** The route list is Quests only, Optimal and
  Completionist, with one "Professions" tick under them, instead of two "Optimal with / without
  professions" routes. (Thanks, BIMpossible: pull request 14.)

## 0.35.144
- Fixed three self-tests that failed at every login after 0.35.143: they expected the faint
  profession arrow on by default (it's off unless ticked now) and water not to count (the key
  drinks it since 0.35.136). The arrow-layout check now says its numbers when it fails.

## 0.35.143
- **A faint profession arrow (off unless you tick it).** Arrow menu or Flow Settings: "Faint
  profession arrow". With "Optimal with professions", profession stops (training, skill-ups,
  materials) get their own route and a long, narrow, smoked-glass arrow behind the main one,
  with the stop's name and travel time; the main arrow then only takes you to quests. Its stop has
  its own pin on the world map and dot on the minimap, with a dotted path. At that stop the
  Flow key still does the steps (open the profession, make the bars, fish, gather).
- **Profession materials from your bags, bank and smelting.** The plan counts what you carry and
  what the bank held when you last opened it (a bank stop says how sure Flow is), smelts ore into
  bars, and holds a craft back while its materials stop is off the route. A far bank is only
  worth it when it holds plenty (10 or more): otherwise Flow farms the material where you are.
- **Gear you can make that's an upgrade** for you shows on the profession window and its craft
  stop (while that profession is being raised).
- **Travel time**: the arrow, its drawer and the stop card say about how long it takes, by air when
  a flight is quicker (Flow learns flight masters and flight times as you fly), and when the next
  zone starts.
- **"Finish the area you're in first"** (Flow Settings, off by default): clear the stops around
  you before going the other way. Off, the arrow follows the shortest whole trip.
- (Thanks, BIMpossible: pull request 12's newer commits.)

## 0.35.142
- **Training waits for what it needs.** Demoralizing Roar, Maul, Growl and the other bear
  spells need Bear Form first, which a druid gets from a class quest, not the trainer (cat
  spells need Cat Form). Flow counted them as "to train" and sent you to the trainer for them.
  Now the training stop counts only what you can train now, lists the rest ("After Bear Form:
  Demoralizing Roar, Maul..."), and with the Bear Form quest on your route goes after it, so one
  trip trains everything. A spell that was red at the trainer for something other than your
  level waits too, instead of sending you back.
- **Stops in the right order, in general.** Any stop can now say what it needs first (a spell,
  a level, a quest, an item): it goes after the stop that provides it, marked "(after ...)", or
  waits with the reason when nothing on the route does. The town's errands no longer pull a
  stop ahead of what it waits for, and the planner brings in what a must-do stop waits for
  instead of dropping it.
- Restart WoW once: a new file.

## 0.35.141
- **New spells: one Flow Spells list.** Training several spells used to show a card for each,
  one at a time, every new one closing the last. Now they all go into one list: a row per spell
  with its icon (drag it to any bar slot) and Bar, Key and Skip buttons, plus **Place all on
  bar** for every one that isn't on a bar or a key yet. It stays while you use it, then closes
  by itself after half a minute.
- **`/flow keys`**: the keys that cast a spell directly rather than from a bar, and the Flow
  key's own. The game's Key Bindings window doesn't list spells bound to a key.
- `/flow help`: Ctrl moves things; what the corner of the easy button means.

## 0.35.140
- **The map and the arrow agree.**
  - "All objectives in this area" (the map and the Flow Tracker) now counts a stop when any
    place its mobs live is near you or your next stop, the way the arrow's "in the area" does.
    It went by the stop's one route spot, so wolves roaming right where you stand could be
    missing from the map while the arrow listed them under "Also here".
  - Your next stop shows every place its mobs live on the map, as the minimap does; later stops
    show the patch the route goes to.
  - The dotted trail breaks where a stop isn't shown, instead of a line from stop 2 to stop 5
    the route never walks.
  - "Point the arrow here", the stop card's distance and the cave note use the same spot as the
    arrow: the stop's route spot, or (off the route) its spawn nearest you, not the first one
    Flow happened to keep.

## 0.35.139
- **The arrow's drawer: click to open, X to close.** Click the arrow to open it; click the arrow
  again, or the X at its top right, to close it. The pin is gone (it stays open, following your
  stops and across a /reload, until you close it), and so are the pull tab, closing by clicking
  inside it, opening on hover, and the slide: it opens and closes at once.

## 0.35.138
- **Ctrl-drag moves things now, as in Questie** (it was Shift, which now shows what Shift +
  your key casts). The Flow key, the arrow and its drawer, the Flow Tracker, the buff button and
  every Flow window: hold Ctrl and drag. Ctrl + mouse wheel over the Flow key resizes it.
- **Hide Questie's tracker**: a Flow Settings tick box (and the Flow Tracker's right-click
  menu) turns Questie's own quest tracker off, using Questie's own setting, so your tracked
  quests are kept. The Flow Tracker then sits on its own.

## 0.35.137
- **The easy button shows what your key will cast.** In a fight WoW won't let the key change,
  so Flow sets it at the pull (Wrath, Maul, Claw...). The icon now shows that spell, what a
  press really does. A better spell the key can't switch to (Moonfire, War Stomp, Entangling
  Roots) shows in the bottom-right corner, marked "bar:": press it on your action bar, where it
  glows. When it's your heal, the corner says "Shift+" (Shift + key casts it). It used to be the
  other way round, which made the key look like it ignored the icon.
- **Hold Shift to see what Shift + key casts**: your heal swaps onto the icon, with a pulsing
  green "SHIFT+" beside it; let go and it swaps back.

## 0.35.136
- **The Flow key drinks too.** Out of a fight with no enemy targeted, at half your mana or
  less, it drinks your best water (also while you're eating: press again after the food).
  Right-click the Flow key: "Drink when low on mana" turns it off.
- **Well Fed food when it pays.** When you eat with fights ahead (a kill stop, or just after a
  fight) and you aren't Well Fed, food that also makes you Well Fed comes first: one meal heals
  and buffs. Otherwise plain food first, as before.

## 0.35.135
- **Druid: Entangling Roots.** On a melee mob (one without a mana pool), Flow opens with
  Entangling Roots: the key casts it before the pull, then stays on Wrath for the fight while
  Moonfire shows on the icon. When the mob comes for you again mid-fight, Roots shows on the
  icon: press it on your bar and step back. Not when several mobs come at once.
- **War Stomp stops a cast.** When your target starts casting within about 8 yards, the icon
  shows War Stomp (tauren), ahead of your damage. In a fight the key can't change, so press it
  on your bar: it glows there.

## 0.35.134
- **The smallest bandage that fills you.** After a fight the Flow key picks the smallest bandage
  you carry that heals what you're missing (a Heavy Wool Bandage on a scratch wasted most of
  it), else your biggest. The game hides your health, so "missing" is Flow's own estimate of
  how hurt you are; when it can't tell, it uses your biggest as before. "Lowest bandage first"
  (right-click the Flow key) still always takes the lowest.

## 0.35.133
- **Alt + Flow key: your healthstone, or your best healing potion**, in fights too, even when
  it's on none of your bars. It's set before the fight (WoW won't let it change during one).
  Flow Settings: "Alt + easy key: healthstone or potion".
- **One recovery order out of a fight.** Every heal goes through your order (bandage, food,
  heal spell by default): a heal spell no longer jumps ahead, and "Cast heals" off means none.
  Food that also makes you Well Fed is eaten to heal when you carry no plain food (right-click
  the Flow key to keep it for the buff). Fight healing is unchanged.
- **Worn gear**: under 20% durability an anvil shows above the Flow key (hover: the item and the
  nearest repair vendor Flow knows) and the route gets a Repair stop. No chat line. Flow Setup:
  "Warn early when gear wears out".
- **Repairing waits for your sale**: Flow sells first, repairs after, and tries again as the
  sale's gold comes in; it says once if you still can't afford it. With auto-repair off it says
  nothing.
- **Hearthstone estimate**: when a service (or the repair vendor) is far away, Flow says if your
  hearthstone then a run looks clearly quicker. An estimate, only for inns Flow knows; it never
  uses the hearthstone for you.
- **Campfires**: a camp object you placed counts for that visit to the fire, not an hour; your
  group's objects are listed as near you, elsewhere or unknown, and people who leave the group
  (or raid) drop off the list.
- **Buff button** (new, off by default: `/flow buffbutton on`): buffs and weapon stones, oils and
  buff items on their own blue button left of the Flow icon, so the Flow key is only your fight.
  Its own key: `/flow buffkey Q`. Group buffs cast from it are remembered like the key's.
- Flow Actions that error are logged for the diagnostics instead of vanishing quietly.
- (Thanks, BIMpossible: pull request 11's newer commits. Restart WoW once: new files.)

## 0.35.132
- Fixed a self-test that failed whenever your route was set to Shortest (near first rightly
  stays off there; the test now checks both ways).

## 0.35.131
- Fixed the last self-test that failed at every login (the anvil, forge or fire step's own
  test). Correction to 0.35.130: the step itself worked in the game; its test used spots
  without a map, which Flow's distance check couldn't handle. Now it can (plain yards).

## 0.35.130
- An NPC spot saved without a map no longer stops the anvil/forge/fire step looking for
  trainers (it's skipped).
- Fixed two self-tests that failed at every login (the arrow colours, camp objects from your
  group): the tests were wrong, not Flow.

## 0.35.129
- **Fixed: The Longwalkers doesn't need a fishing pole.** 0.35.128 got it wrong: when you
  reached the back of Palemane Rock, Perith Stormhoof was away, walking another player out. The
  quest is on your route again with or without a pole.
- **Escort quests say so on their stop**: "Accept: The Longwalkers (escort, deep in Palemane
  Rock)". Its details explain that if another player is escorting the giver, they're away for
  a few minutes: wait by their spot, or come back later. Flow spots every escort quest from
  Questie's data by itself. The Longwalkers also notes that you'll fight your way into the cave.
- **Restart WoW once** if you haven't since 0.35.126: those versions added files.

## 0.35.128
- **The Longwalkers waits until you have a fishing pole.** Perith Stormhoof, at the back of
  Palemane Rock, offers nothing without one, and nothing told Flow that, so it sent you through
  a cave of gnolls for a quest you couldn't take. Now the pickup stays off the route, and the Flow
  Router lists it as "needs a Fishing Pole first" with who sells one. It comes back as soon as you
  carry a pole. Its stop also reads "Accept: The Longwalkers (deep in Palemane Rock)", with a note
  to expect a fight on the way in.
- Quests like it are easy to add: one line each in `Modules\Quests\QuestNeeds.lua`, for whatever
  a giver wants you to carry first (a profession's tool or an item).
- **Restart WoW once** for this version: it adds a file (QuestNeeds.lua).

## 0.35.127
- **A new arrow: modern, glossy, coloured by distance.** It's grey while your stop is in another
  zone, turns from orange to green as you close in, and blue once you're in the area. It's the
  new default: if you had the 3D arrow, you get the modern one once; switch back from the
  arrow's right-click menu or Flow Settings (Arrow: Modern, 3D or Flat). "Arrow colour by
  distance" off gives the route's own colour, as before. The minimap dot matches the arrow.
- **The route on the world map is a faint dotted trail**, like a treasure map, instead of a solid
  line with crawling chevrons: it shows the way without covering the map. The stretch from you
  to your next stop (and that stop's dot) wears the arrow's colour; the rest of the route is
  fainter. Your waypoint's trail is dotted too. Nothing moves every frame any more; /flow perf
  shows the dots as "route dots".
- **Resize the Flow button**: hold Shift over it and turn the mouse wheel (half to double size);
  Shift-drag still moves it. Its spot and size are kept.
- **Flow Copy: copy what Flow says.** `/flow copy` opens what Flow printed in chat lately, all
  selected for Ctrl+C, with a button that picks out each web address in it. Flow Chat has a Copy
  button in its title bar for the whole conversation.
- **Restart WoW once** for this version: it adds new files (pictures and code), which a reload
  doesn't load. (Thanks, BIMpossible: pull request 12.)

## 0.35.126
- **Dungeon runs (needs Questie).** The arrow menu has a new **Dungeons** section: the runs at
  your level (one wing, the quests you can do on this trip) and how each compares to your
  questing XP per hour. **Prepare this run** puts its pickups and lead-in quests on the route,
  each once you can take it, then the entrance; inside, the route shows only that dungeon's
  quests (and your group's shared route). **Share quests** in a group gives party members the
  run quests they lack. A key icon above the Flow key suggests the best run; "Suggest dungeons"
  turns that off. Scarlet Monastery, Blackrock Spire and Stratholme are split into their wings.
  A prepared run stays on the route in "Current quests only" too.
- **The route finishes what's around you first.** Far stops (more than 300 yd away) and item
  drops whose mobs aren't near you wait until the stops next to you are done, so one far stop
  no longer splits up a cluster of nearby ones. Not on the "Shortest" route, which stays the
  shortest. `/flow nearfirst off` turns it off.
- **Route updates no longer cause a hitch**: Flow reads one kind of stop per frame.
- (Thanks, BIMpossible: pull request 10. Restart WoW once: this version adds new files.)

## 0.35.125
- **Your weapon stone goes on with one press, and food that makes you Well Fed too.** When
  you're about to kill a lot (at a kill or loot stop, or right after a fight) and your main hand
  has no sharpening stone, weightstone or oil on it, the Flow key (out of combat, not in inns or
  cities) puts the one in your bags on it, no more opening bags and clicking the weapon. Stones
  and weapon oils are now found by name too, not only when the game files them as an item
  enhancement. Never oil on a fishing pole. It shows on Flow's icon ahead of the out-of-combat
  buff the rotation suggests (a paladin's seal, say), except when an enemy is targeted or you're
  hurt (by Flow's own estimate, since the game hides your health). Same moment, if you aren't Well Fed and carry food that says it makes you
  Well Fed, the Flow key eats it, after elixirs and the stone (you sit for ten seconds). Plain
  food is left alone.
- **Campfire buffs.** Near a lit campfire (yours or another player's, "Campfire Nearby") without
  its camp buffs, Flow's key sits you down; it shows "Stay sitting" while the minute runs (a
  press does nothing, so it never stands you up), then goes once the buffs are on. Not in combat,
  mounted or fishing. The camp objects you carry or know (a tent, a mana well, a lute...) are
  placed first, then you sit again so the buffs include them. In a group, party members running
  Flow tell each other which objects they could add: a camp status icon above the key shows how
  many, and hovering it lists who has what. Flow can't see the bags of players without it.
- **Buff timer on the Flow icon.** When Flow suggests re-casting a buff that's still on (a
  blessing, a seal, Mark of the Wild on a party member...), the icon shows the seconds it has left
  once it's under 30, in aqua (the mana wait stays blue). A cooldown or mana wait takes the
  middle when there is one.
- **Healthstone, then potion, at low health in a fight.** When the game's low-health warning is
  on (or you're at a third of your health, where it's shown), Flow's icon shows your healthstone,
  else your best healing potion, ahead of any heal spell, for every class, when it's on one of
  your action bars. The key is locked in a fight, so press it on your bar: it glows there.
- **After a fight: bandage, then food, then a heal spell.** Hurt out of combat, the Flow key uses
  your best bandage (not while Recently Bandaged), then food that heals (when you're quite hurt and
  no enemy is targeted), then your heal spell. **Right-click the Flow key** for the options: the
  order of the three steps, turning any of them off, best or lowest bandage first, the in-fight
  healthstone/potion, and placing camp objects. Right-click never casts, with Shift or Ctrl
  held too. Opening the First Aid window no longer counts as using a bandage.
- **Status icons above the Flow key** (between fights, no chat spam): a small row for things to
  sort out (so far: what your group can add to the camp). Hover one for what it means; the key's
  own tooltip lists them too. Turn the row off from the key's right-click menu.
- **Auto-repair**: opening a vendor who repairs fixes everything if you have the gold, and says
  what it cost (Options: "Auto-repair at vendors", on by default). It waits until Flow has sold
  your junk, so that gold counts.
- **The diagnostics no longer stall the game after a login or reload**: Flow gathers them one
  check per frame, and reuses the self-tests it ran 8 seconds after login.
- (Thanks, BIMpossible: pull request 11.)

## 0.35.124
- **By an anvil, a forge or a cooking fire, the Flow key opens your profession** (Blacksmithing,
  Smelting when you carry ore, or Cooking), when you have something to make there: a recipe
  you've seen in that profession's window with everything for it in your bags. Flow learns
  where the game's anvils, forges and fires are each time your profession window says you're
  by one; until then it guesses from where the blacksmith and cooking trainers stand. Your own
  campfire counts too. (Thanks, BIMpossible: pull request 5.)

## 0.35.123
- **Fixed: in a group, the easy button chose nothing out of a fight.** Before suggesting a
  cleanse or a buff, Flow asks the game whether each person is in range. Forever hides that
  answer, and the hidden yes/no stopped Flow before it got to your spells, so the button sat
  empty between pulls. Now an answer the
  game hides counts as "near" (the cast still checks range), and buffing and cleansing your
  group work again.
- **Fixed: "All objectives in this area" showed nothing on the map or in the Flow Tracker.**
  Two of Flow's functions had the same name, and the second replaced the first, so every check
  for "is this stop in the area" failed. They have separate names now, and Flow's lint check
  refuses a function defined twice in one file, so this can't happen again unnoticed.

## 0.35.122
- **Flow Chat sends by a quick reload, as plain text** (the default since 0.35.114; sending by
  screenshot stays an option, `/flow chat live on`). The notes in Flow, the bridge and
  `docs\ASK-CLAUDE.md` now say why: WoW: Forever writes its chat log only when the game closes, so
  no text file can carry a message while you play. (Earlier notes said it never logged whispers.)

## 0.35.121
- **Out of mana, the easy button counts down until you have enough** (in blue), like it does for a
  cooldown. Flow works it out from the spell's cost, your mana and how fast it comes back. When
  the game hides those in a fight, the button just stays grey.

## 0.35.120
- **Fixed: Claude's answers were missing from Flow Chat.** The window put every message still
  waiting for an answer after all the answers, and showed only the last 6. Five old test messages
  that never got an answer filled it, so no answer showed. Now the conversation is in time order,
  newest at the bottom, in a box that scrolls with the mouse wheel. Long answers aren't cut off
  any more, and a message still waiting after a day leaves the list.

## 0.35.119
- Fixed two self-tests of the map that assumed the number of stops decides what it shows (since
  0.35.116 the "All objectives in this area" choice does, by default).

## 0.35.118
- **Fixed: at your trainer, training still waited as stop 8.** 0.35.115 skipped it once you'd
  opened the trainer at your level, even if you hadn't bought anything (Yang still had Blessing of
  Might to learn). Now it's skipped only when the trainer's own list shows nothing left for you.

## 0.35.117
- **Quests that have you heal NPCs: the easy key does it.** Near a stop like "Injured Deathguard
  healed: 0/5", one press targets the next one you can see, and the next press casts your heal on
  it (Holy Light for a young paladin). Then it moves on to the next, until the objective is done;
  ones you've healed are skipped.
- **They're marked.** While you're at such a stop, Flow turns friendly nameplates on (and back off
  when you leave), and Flow's marker shows over each NPC. Before, friendly nameplates were off, so
  nothing marked them and they were hard to find. The marker now also goes on friendly NPCs of
  the other stops right by your waypoint, not only enemies.

## 0.35.116
- **"All objectives in this area" is now a choice of Stops on the map,** the first one and the
  default, in place of the Flow Tracker's own "Everything here / Next stops" switch. One
  setting for the map and the Flow Tracker: everything around you and your waypoint, or your
  next 1, 3, 5, 10 or all stops. It's in the right-click menus (the arrow's, the Flow Tracker
  title's), on the Flow Settings page ("Area"), and `/flow nav stops area`. Each character keeps
  its own. If you'd switched the Flow Tracker to "Next stops", that stays.

## 0.35.115
- **Standing at your trainer, training comes first.** If your class trainer (or a profession
  trainer) is within 60 yards and you can pay for something, training is part of the town's
  business, with the turn-ins and the quests to pick up there, before you head out. It used to
  wait as stop 7. Farther away it's still fitted into the route, so it never pulls you off the
  mobs you're killing (0.35.98's 300 yards did). Not again once you've trained at this level.

## 0.35.114
- **Sending by screenshot is off unless you turn it on** (`/flow chat live on`). By default
  Send reloads again, while we look for a plain-text way out of the game.

## 0.35.113
- **Confirmed: Flow Chat sends without a reload.** Yang's `/si test7` reached Claude straight
  away by screenshot, with no reload.
- Fixed a self-test of the Flow Tracker's menu that a test edit in 0.35.111 had broken ("and back").

## 0.35.112
- **Sending without a reload now goes by screenshot.** WoW: Forever writes its chat log only when
  the game closes (it stayed empty through every reload and every attempt to force it, then
  everything appeared at once when WoW exited), so it can't carry a message live. WoW does write a
  screenshot straight away, though. So Send (or `/si <message>`) shows
  your message for a moment as a block of black and white squares in the top left of the screen,
  takes a screenshot and hides them. You see a quick flash and "Screen captured". The bridge
  decodes the squares, passes your message on at once, and deletes that screenshot; your own
  screenshots are left alone. If the screenshot doesn't work, Flow says so and Reload sends it
  (it's in Flow's saved data too).
- Flow no longer whispers to you or uses WoW's chat log, and switches the chat log back off if
  0.35.107-0.35.110 turned it on.

## 0.35.111
- **Hide a Flow window and the other menus bring it back.** While the Flow Arrow, the Flow Tracker
  or the Flow easy button is hidden, every Flow right-click menu ends with "Show <that window>".
  Flow Settings also has a "Show the ..." box for each.
- Fixed a self-test that still expected the Flow Tracker's old "next stops" list (since 0.35.108
  it shows everything here by default).

## 0.35.110
- **Tried: switching chat logging off and on after each message, to make WoW write its chat log
  at once.** It didn't help: WoW: Forever writes the chat log only when the game closes (found
  later; 0.35.112 sends by screenshot instead, 0.35.114 by reload again).
- The bridge prints an `INFO` line the first time WoW writes its chat log, so you can see that
  messages are coming through live.

## 0.35.109
- **The easy button greys out when you can't cast it,** like an action button: grey when you
  don't have the mana (or the game says it isn't usable right now), red when your target is out
  of its range.
- **Cooldowns show in fights too.** WoW: Forever hides spell cooldowns from add-ons in a fight,
  so the button showed none. Now the game draws the sweep (and its own countdown numbers) from
  the hidden values. `/flow rot why` says how the cooldown was drawn and why the button is tinted.

## 0.35.108
- **The Flow Tracker shows everything to do where you are.** It lists your waypoint (the next
  stop) and every stop within about 150 yards of you or of it, in route order, so in an area you
  see all of its objectives at once. Each one drops off as you finish it. It's on and open for
  everyone (once); the map still shows only your next stops.
- **Right-click the Flow Tracker's title for its menu:** everything here, or your next stops as
  on the map; open or folded; docked under Questie's tracker; hide it; and the route options.
  `/flow tracker here|next` does the same.
- **Every mob at your waypoint gets Flow's (o) marker,** not just the first objective's: the
  other objectives right there are marked too, with their counts.

## 0.35.107
- **Flow Chat sends without a reload.** WoW never lets an add-on read or write files while the
  game runs, but it writes its chat log (`Logs\WoWChatLog.txt`) as chat arrives. So Send (or
  `/si <message>`) turns the chat log on and whispers your message to yourself, tagged and hidden
  from your chat window. The bridge reads it from the log straight away. If it can't go that way,
  Flow says so and Reload sends it. `/flow chat live off` goes back to sending by reloading.
- **`/si` connects Claude for you.** If no Claude session was watching at your last reload, `/si`
  shows a prompt, already selected (Ctrl+C), to paste into Claude Code on your PC. It finds your
  Flow source, starts the bridge and watches. Anyone with Flow's source can connect this way.
  `/si setup` shows it again.
- **A Reload button in Flow Chat** (it was "Check now"). Answers still need a reload, the only time
  WoW reads Flow's files, so you choose when. It also loads any change Claude made to Flow.
- The bridge (`tools\claude-bridge.ps1`) watches WoW's chat log too, and writes "connected" into
  `Learned\ClaudeInbox.lua` every 10 minutes while it runs.

## 0.35.106
- **New quests are accepted for you.** Talk to a quest giver and Flow turns in your finished
  quests first, then opens their new quest and accepts it. A quest started by an item is
  accepted too. Before, Flow only accepted quests your party shared with you. Grey (low level)
  and repeatable quests are left to you, and nothing is accepted when your quest log is full.
  Hold Shift at the NPC to do it yourself; there's a box in Flow Settings, or `/flow accept off`.

## 0.35.105
- **The Flow Arrow's drawer has a pin button**, top right, where Flow's other views have their
  close button (a red square like it). A gold pin standing straight means pinned: the drawer stays
  open as the arrow moves on to the next stop, and after a /reload. A grey, tilted pin means it
  folds when the mouse leaves. Click the pin to switch.
- A drawer opened by hovering the arrow now waits a moment before folding, so you can move the
  mouse onto it (to pin it) without it folding away. The distance moved to the drawer's lower
  right to make room for the pin.

## 0.35.104
- **Fixed: the Flow key could turn your auto attack off.** When Flow had nothing new to suggest,
  the key was often still set to the Attack spell, and Attack switches your swing off if you're
  already swinging. Now the key uses the game's own "Start Attack" command, which only ever turns
  auto attack on. On a game without that command, the key holds nothing for the fight instead of
  Attack.
- **The key no longer does anything you can't see.** Out of a fight, a hidden button means the
  key does nothing. In a fight (where the key can't change), if Flow has nothing new to suggest,
  the button shows what the key still does, greyed out, instead of disappearing. `/flow key test`
  also says whether your game has Start Attack.
- Fixed a self-test for looting that passed for the wrong reason.

## 0.35.103
- **Fixed: the Flow key stopped working in 0.35.102, with "blocked" errors on every press.**
  The loot step's self-test stood in for some of the game's own functions (UnitExists and
  others) for a moment at login. That marks them as touched by an add-on, and the game then
  blocked every cast and Interact Flow's key made. The test no longer touches them; Flow's own
  checks (lint and an in-game test) now catch this.
- **Class training is back in its normal place on the route.** 0.35.98 sent you to the trainer
  first whenever it was close, even in the middle of killing mobs for a quest. Now you finish
  the quests where you are and the trainer fits in where it costs least, as before.
- **/ai and /si open Flow Chat** (short for /claude).
- **Long messages aren't cut off any more.** The game's chat box stops at 255 letters, so a
  long /ai message now opens in the Flow Chat window to finish (it takes 1000) instead of
  sending the cut-off part.
- Two self-tests fixed (the drawer can be Shift-dragged since 0.35.101; a saved position can
  come back as 99.99999).

## 0.35.102
- **After a kill, the Flow key loots the corpse.** With the dead mob still targeted, out of
  combat, the key shows "Loot <name>": walk up and press it. With Auto Loot on (Flow Setup) you
  get everything without the loot window. WoW doesn't let an add-on loot with no key press at
  all, so this is the closest it can be. Shift + key still heals. Turn it off with
  /flow action loot off.

## 0.35.101
- **The Flow Arrow's drawer opens beside the arrow again, on the side with room.** It opens below
  by default, above when the arrow is near the bottom of the screen, and to the right or left
  when the arrow is at a screen edge. (0.35.95 had moved it to the tooltip spot, away from the
  arrow.)
- **Shift-drag the drawer to give it a place of its own.** It opens there from then on, and the
  arrow's right-click menu has "Drawer next to the arrow (again)" to put it back.
- **A pinned drawer stays pinned:** click the arrow to pin it open. It follows your current stop
  as you go, and opens again after a /reload until you fold it (the ^ tab, a click on it, or the
  arrow). Shift-clicking the drawer no longer folds it.

## 0.35.100
- **Every new character starts with "Next stop only"**, so the map and the Flow Tracker look
  simple. How many stops you show is now each character's own setting; before, one character's
  choice carried over to all of them, new ones too. Your characters start back at "Next stop
  only" once; change it any time from the arrow's right-click menu or Flow Settings.

## 0.35.99
- **Death reports.** When you die, Flow says in chat what happened. For example: "died after 40 s
  fighting Bristleback Interloper (level 9, you 6); low-health warning 8 s before; heals:
  suggested 0 times, cast 0; Shift + key 0". It then lists up to 3 things that could have saved
  you:
  - the low-health warning came on but no heal was cast (Shift + your easy key heals you, even
    in a fight);
  - Flow suggested no heal, or only with the warning;
  - you were out of mana;
  - the enemy was elite or 3+ levels above you.

  Each report is saved, with what Flow suggested and what you cast. If you use Ask Claude, the
  bridge passes each death to the watching Claude session as a `DEATH` line. Claude does a
  post-mortem on how the easy button could have prevented it, makes that improvement, and tells
  you in a note (docs/ASK-CLAUDE.md).

## 0.35.98
- **Class training comes first when your trainer is close.** If spells are waiting, your class
  trainer is within about 300 yards, and you can pay for some of them, the arrow takes you there
  before anything else: new spells make every fight after it easier. Before, Flow Improvements
  said to train while the arrow went to the next fight (a new paladin in Deathknell). If the
  trainer is far away, training is still fitted into the route where it costs the least. Once
  you've been to the trainer at your level, it doesn't push to the front again.
- Fixed a self-test that still expected your own buffs to cast without `[@player]`.

## 0.35.97
- **Flow is on CurseForge:** [Flow (unfettered)](https://www.curseforge.com/wow/addons/flow-unfettered).
  From now on every release goes there automatically, the same day it's on GitHub, so the
  CurseForge app always offers the newest Flow. (The first upload there was 0.35.66; this
  brings CurseForge up to date.)

## 0.35.96
- **Flow Seller: Auto-cleanup.** After the Flow Seller sells something (auto-sell, or your
  click), your bags are tidied with the game's Clean Up Bags (the broom on your bags). It's an
  "Auto-cleanup" checkbox next to Auto-sell in the Flow Seller's header (on), and also in Flow
  Settings. If this client has no Clean Up Bags, the checkbox is greyed out and says so.
- **Every view is named "Flow ...":**
  - Ask Claude -> **Flow Chat**; New spell -> **Flow Spells**;
  - Professions / Your professions -> **Flow Professions**;
  - Key binding mode -> **Flow Key Bindings**;
  - the settings and setup pages -> **Flow Settings** and **Flow Setup**;
  - the "!" button's tooltip -> **Flow Improvements**;
  - chat messages name the **Flow Seller** (it was "vendor drawer").
  New views will follow the same rule.

## 0.35.95
- **Flow's tooltips open where WoW shows its own:** the spot you set in Edit Mode or the
  interface options, or at the cursor. Before, each opened next to whatever you hovered. That
  covers every Flow tooltip: the easy button, the arrow, the Flow Tracker and Router, map pins,
  the Improvements list, settings and the Seller.
- **The stop card and the arrow's drawer open there too.** A stop card you dragged somewhere
  stays where you put it. If your tooltips follow the cursor, the card and drawer keep their old
  places. Setting: "Tooltips where WoW shows them" (on).
- **Herbalism stops in Kalimdor.** The herbs there (Peacebloom, Silverleaf, Earthroot, Mageroyal,
  Briarthorn, Bruiseweed) have their own game object numbers, which Flow didn't have. So
  Mulgore had "no known Herbalism spot" and your "Camping 101: Herbalism" stop was stuck. The
  Flow Tracker's "herbs nearby" line sees them now too, and each herb is checked by name.
- **Heals keep coming until you're really topped up.** In your logs, after a 2-minute fight one
  Rejuvenation and one Healing Touch made Flow think you were nearly full, yet you went on
  healing. Each heal now makes up for less of the damage.

## 0.35.94
- **New spell ranks replace the old ones on your bars.** When you learn a higher rank, every
  action bar slot with an older rank of that spell gets the new one. It happens right away, or
  just after the fight if you're in one, and chat says how many slots changed. It only happens
  when you learn the rank, so a lower rank you put back on purpose (to save mana) stays.
  Setting: "Upgrade spell ranks on your bars" (on).
- **The next stops' NPCs get a smaller (o) too.** Walking into a camp, everyone you need there
  is marked. Pyall Silentstride, the cooking trainer for "Camping 101: Cooking", was stop 2 and
  had no mark. Mobs to kill keep their skull or diamond.
- **WoW: Forever's own trainers are found:**
  - from Questie by their title ("Cooking Trainer", "Druid Trainer");
  - from any trainer you've learned from, who counts as one for that profession from then on.
  Profession trainer stops and the (o) include them.

## 0.35.93
- **`/claude` opens a chat window** instead of only reloading (which looked like it did
  nothing). It shows what you asked and Claude's answers, with a box to type in, Send, and Check
  now. Sending and checking still reload for a moment: that's when WoW saves and reads the files.
  `/claude <message>` still sends straight away; `/claude check` looks for answers.
- **The new-spell card shows again.** It waited for a game event this client doesn't have (on
  newer clients it has another name), so it never appeared. Flow now compares your spellbook
  after every change, so a spell you learn gets its card. That happens even when the game
  already put it on a bar: the card says where, and offers to bind a key. New ranks of spells
  you have still don't ask. The route and the Flow key's actions now notice new spells too.
- **Your buffs go on you, even with a friend targeted.** A self-buff on the easy button (Mark
  of the Wild, Thorns...) used to land on your target. Now it's always on you.
- **Ctrl + easy key casts the shown heal or buff on your target instead.** (Shift + key is still
  your heal on yourself.) Setting: "Ctrl + easy key: on your target" (on).

## 0.35.92
- **Flow Improvements (the "!" list): click a row to hide it.** It goes under "+ Hidden (N)" at
  the bottom, collapsed. Click that to see what you hid, and click one there to bring it back.
  Hidden advice is kept per character. The count on the "!" button and the chat summary leave
  hidden ones out. A line stays hidden when only its numbers change ("Train 2 spells" ->
  "Train 3 spells").
- **A link button on each row opens what it's about:**
  - the stop on your route (its card, where you can go there next);
  - the spell (the card to put it on a bar or bind a key);
  - the item (its tooltip);
  - the profession picker, or the talent plan.
  The panel is now titled "Flow Improvements".
- **Short key names on the easy button:** "Mouse Button 5" shows as MB5 ("` / MB5"), with
  modifiers as S-, C- and A-, and Num Pad 3 as N3. The tooltip keeps the full names.
- **Quests Flow can't place are listed in `/flow nav why`** (and the diagnostics), with the
  reason: a quest Questie doesn't know, an objective with no location or of a kind Flow can't
  place, or no place to hand it in. They used to drop off the route without a word ("Dirt-stained
  Map").

## 0.35.91
Performance pass: fewer stutters while the route is planned, less work for the arrow.
- Planning the route is several times faster with exactly the same result: the nearest spot
  of each stop from each place is worked out once per plan (the polish asked it thousands of
  times), and trying a different order no longer copies the whole trip each time. Plans took
  20-50 ms each, enough to feel as a stutter every few seconds.
- Gathering the stops turns spawn spots into world positions with plain arithmetic on a flat
  zone map (checked against the game per map) instead of asking the game for each of
  thousands of spots.
- The arrow no longer sorts every stop by distance 10 times a second; that list is only made
  when there's no plan or you pinned a stop.
- Minimap areas ask the minimap's zoom, size and rotation once per drawing instead of once
  per spawn spot, and redraw when you've moved a pixel's worth (at least 2 yards).
- /flow perf: each line counts its own time only (planning inside the arrow update was
  counted twice), and stop gathering ("gather: questie", ...) and minimap areas have their
  own lines.

## 0.35.90
**Restart WoW once** for this version: it adds a file (Learned\Places.lua). Everything else works
after a /reload.
- **Share what your Flow has learned with every Flow player** (opt in). `/flow places share`, then
  `/reload`, then send it with a pull request; your Claude session can do that part if you ask it
  to "share my Flow places". Guide: [docs/SHARE-PLACES.md](docs/SHARE-PLACES.md).
  - What's shared: NPC names, NPC IDs, where they stand, what they do, and which faction used
    them, plus mailboxes. Nothing about you.
  - `/flow places share off` stops it.
  - `tools\share-places.ps1` merges a player's list into `Learned\Places.lua`, which ships with
    Flow. It checks every field and keeps the file sorted.
- **Flow uses spots other players shared** for NPCs you haven't talked to yourself, and only ones
  your faction can use. This covers your route's trainers and quest givers and "Nearest ...",
  which says when another Flow player found it. `/flow places` shows how many came with Flow.
- Each NPC Flow learns now also notes which faction used them.
- **Fixed: the riding trainer was taken for your class trainer.** Kar Stormsinger (the tauren
  kodo trainer) counted as a druid's class trainer: every trainer that wasn't a profession
  trainer did, and his riding lessons replaced your class spell list. Now a trainer counts only
  if it's one of your class's trainers, or teaches your class's spells. One saved wrongly is
  forgotten at login.

## 0.35.89
- **Flow learns who does what as you play**, for all your characters. Every NPC you talk to is
  remembered: where you stood, their NPC ID, and what they do for you. That covers vendors (and
  whether they repair), trainers, flight masters, innkeepers, bankers, auctioneers and quest
  givers. Mailboxes you open are remembered too. `/flow places` shows what it has learned (also
  in the diagnostics).
- **Fixed: Flow forgot merchants.** Talking to a merchant through their chat window overwrote
  them as a plain NPC, so Flow forgot they sell and repair. Now each visit only adds to what it
  knows.
- **Nearest flight master, innkeeper, banker, auctioneer and mailbox**, besides repair and
  vendor: in the arrow's right-click menu, or `/flow way flight | inn | bank | auction | mail`.
  It uses the ones you've used yourself plus Questie's data, and says when it's one you've been
  to.
- **Fixed: "Nearest" could pick the other faction's NPC.** A tauren could be sent to an Alliance
  vendor; now only NPCs friendly to you count.

## 0.35.88
- **The arrow is the same purple as the (o)** over the NPC you're heading to. Both always took
  the route colour (purple for "Most XP first"), but the 3D arrow shaded every edge and darkened
  its sides, so it read as a muddier purple. Its top is now the exact route colour, flat; the
  sides are only a little darker, and the white ridge along the middle is fainter. Other route
  colours (blue for Shortest path, orange for a Custom route, green for your waypoint) match
  their (o) the same way.

## 0.35.87
- **Heals come early now, long before your health is a problem.** Forever hides your health
  from add-ons all the time (Flow reads "0/0" even standing still), and its combat log is off,
  so Flow can't see damage either. It used to wait for the game's red low-health warning
  (about a third left), which was far too late. Now it keeps an estimate of how hurt you are,
  counted in seconds of being hit:
  - it goes up while an enemy is on you;
  - it goes down with your heals, with natural regen out of combat, and faster while you eat
    or drink;
  - levelling up resets it.
- **When Flow heals on that estimate:**
  - Out of a fight, a little hurt: your HoT (Rejuvenation) or a quick heal, even with an
    enemy targeted, so you top up before the pull.
  - Out of a fight, hurt more: the big heal (Healing Touch, Holy Light).
  - In a fight, after about 8 s of being hit: Rejuvenation if it isn't on you. After about
    20 s: your fastest heal. These show on the icon with a green "Shift+key", since Shift +
    key casts them mid-fight.
  - A HoT you just cast counts as on you for its duration, so it's never suggested twice.
- **Heal debug lines in the log** (`[heal]`, in the diagnostics):
  - each fight: how long an enemy was on you, and the estimate before and after;
  - each heal suggested and each heal cast, with the estimate;
  - each Shift + key press;
  - once a session, whether any real health or damage numbers are readable;
  - `/flow rot why` also shows the estimate.
- Replaces the old "15 s after a long fight" heal prompt.
- **Release zips:** `Flow.toc` no longer starts with an invisible byte-order mark, which WoW can
  misread as an out-of-date add-on (`tools\package.ps1`). Releases now also go on
  [GitHub Releases](https://github.com/Perpetuator-LLC/flow-wow/releases).

## 0.35.86
- **Profession trainers are stops on your route, not a waypoint.** The reminder card no longer
  has "Show me the way" (which set one waypoint, for the first profession only). It now says
  where each trainer is on your optimal route, however many there are. For example: "Learn
  Herbalism: stop 4 on your route (Komin Winterhoof, Thunder Bluff, 1240 yd)". To go to one
  next, click its ^ in the Flow Router, as with any stop.
  - If your route leaves trainers out (Quests only, or Optimal without professions), the card
    shows "Add to my route", which switches to Optimal with professions.
  - If Flow can't place a trainer yet, the card says so.
- **Druid out of mana:** in caster form with no mana for Wrath, the easy button now says to hit
  it with your weapon. Before, it showed nothing (52 of 131 checks in one fight).

## 0.35.85
- **Shift + your easy key heals you, even in a fight.** WoW doesn't let the easy key change
  what it casts during a fight, so a heal Flow showed mid-fight couldn't be cast until your
  enemy died. Shift + key now always casts your fastest heal on you (Rejuvenation, Flash of
  Light...). It's set before each fight. When the icon shows a heal in a fight, the key label
  turns green: "Shift+`". Clicking or shift-dragging the icon is unchanged. Setting: "Shift +
  easy key heals you" (on).
- **Curses, poisons and diseases.** Out of combat, the easy button removes them from you first,
  then your group's tank, healers and everyone else, alive and in range.
  - Druid: Remove Curse, Abolish Poison or Cure Poison.
  - Paladin: Cleanse or Purify.
  - In a fight, only a healer is shown them, and only for someone else, so a poison on you
    never pushes your attacks off the icon.
- **Breaking free:** a druid shown how to escape roots by changing form (never into the form
  you're already in). This joins the racials and Blessing of Freedom.
- **No hard quests offered:** quests to pick up stop at 2 levels above you (orange and red ones,
  3+ up, come back as you level). Quests already in your log that are 3+ levels up are planned
  after the easier ones, with a note saying why.
- **L (quest log) moves the Flow Router aside** so you see the quest log. It's back the next
  time you open the map.

## 0.35.84
**Restart WoW once** for this version: it adds a file (Bonus.lua). Everything else works after
a /reload.
- **The easy button buffs your party and raid**, the right buff for each person. Out of combat,
  with nothing else to press, it casts on whoever is missing one (alive and in range), and the
  icon says who it's for ("on Zed").
  - Druid: Mark of the Wild for everyone; Thorns for tanks and warriors.
  - Paladin: one blessing each. Kings for a tank (once you have it), Might for melee, Wisdom for
    casters, healers and hunters (Might doesn't help them).
  - Roles come from the group finder, else the class (a druid by its form).
  - Setting: "Easy button buffs your group" (on).
- **Profession reminders.** A small card says what to learn or train next and which trainer,
  with "Show me the way" to point the arrow there. It opens for 8 s (it waits while your mouse
  is on it) after you log in, when you level up, when a skill reaches its cap, and in a town
  where a trainer you need stands. Buttons: "Not now" (until your next level) and "stop
  reminding". From level 5. Setting: "Profession reminders"; `/flow prof remind` shows it now.
- **Druids level with Herbalism + Skinning** (was Herbalism + Alchemy). Two gathering skills
  earn the most gold with no time spent crafting; tauren get +15 Herbalism. At max level, swap
  Skinning for Alchemy.
- **Bonus mode** (off by default): extras just for fun, in /flow settings or `/flow bonus on`.
  The first is **Spoken**: NPCs read their words aloud with the game's text-to-speech, in a
  man's or a woman's voice to match them. `/flow bonus say` tests it.
- **Quests missing from the route:**
  - The next part of a chain now waits only for an earlier part you can actually do (in your
    log, or on offer). Optional lead-in quests you'd never get were hiding real quests.
  - A failed scan for quests to pick up is logged and tried again 30 s later; before, it stayed
    empty until your next turn-in.
  - `/flow nav why` says what the scan found and why it left quests out.
- **Horde city trainers** (Thunder Bluff, Orgrimmar, Undercity) are looked up by NPC ID too.
  `/flow nav why` explains where the lookup stops for any it still can't place.
- "Follow current quests" is now called **"Quests only"** (route menu and map panel).
- Diagnostics: the rotation check saved at logout is the last one taken while playing. At
  logout the game reports nothing as castable, which looked like a missing-buff bug.

## 0.35.83
- **/claude without installing anything.** The bridge no longer runs the `claude` command line.
  It prints each in-game message as an `ASK` line for a Claude session you already have open
  (Claude desktop or Claude Code: tell it "watch Flow's in-game chat"). That session makes the
  change and answers with `tools\claude-bridge.ps1 -Reply <id> -Text "..."`. CLAUDE.md tells any
  Claude session how. The old automatic mode is still there as `-Cli`.
- **Quest drops: one hint instead of a "!" everywhere.** Questie marks every spawn of every mob
  that drops a quest-starting item with a "!", which fills the map and minimap. Flow now:
  - shows one line in the Flow Tracker when those mobs are near you, "quest drop: Bloodstained
    Note (Bristleback Quilboar)" (hover for details);
  - puts a yellow "!" on those mobs' nameplates only;
  - offers, in its setup suggestions, to turn off Questie's "Available Quests from Items"
    markers (the same switch as in Questie's own settings).

## 0.35.82
- **Ask Claude from inside the game.** `/claude make the arrow green` (or `/flow ask ...`) saves
  your message and reloads. A small script on your PC, `tools\claude-bridge.ps1`, hands it to
  Claude Code in your Flow folder, which can answer and change Flow itself. `/claude` on its own
  reloads to show the answer ("Claude: ...") along with any change. The script is woken by
  Windows when WoW saves (no polling) and keeps one conversation going.
- **Updates by themselves.** The same script checks GitHub each time WoW saves. A clean clone on
  `main` moves to the newest Flow, and you're told in game "Flow updated: 0.35.81 -> 0.35.82.
  Type /reload to load it" (or to restart WoW when files were added). Clones with changes of
  their own, or on another branch, are never touched.
- Setup for everyone: [docs/ASK-CLAUDE.md](docs/ASK-CLAUDE.md). It covers Claude Code, starting
  the bridge, starting it with Windows, and the options (`-NoClaude` for updates only).

## 0.35.81
- **Two keys for the easy button.** /flow settings has a "Second key" row under "Your key",
  with its own Set and Clear buttons. Both keys cast Flow's suggestion, and the icon shows
  both ("` / F").
- **The arrow points straight at your stop.** It used to follow trails you'd walked whenever
  one was up to 4 times longer than the straight line, and pointed at the next trail point
  even after you'd passed it, so it wandered. Now:
  - outdoors it points straight at the stop;
  - into caves and buildings it still follows the way you walked in, or heads for the
    entrance;
  - "Arrow follows paths you've walked" (/flow settings, off by default) uses outdoor trails
    again, but only ones at most 1.5 times the straight line, and it leads to the furthest
    trail point ahead of you instead of one behind.

## 0.35.80
- **A gentle start for new players.** The first time anyone uses Flow, nothing is on screen at
  login (no intro, no arrow, no Tracker). Flow's pieces fade in one at a time as you play, each
  with one line saying what it is:
  - the **arrow** (and the minimap marks), once you walk a few steps;
  - the **Flow Tracker**, 20 s later or when you accept a quest;
  - the **easy button's icon**, when you target an enemy or get into a fight (the key works
    before that too);
  - the **"!" advice button** and the setup suggestions, at your first level up or after
    10 minutes.

  Anyone already using Flow sees everything as before. `/flow reveal all` shows it all now;
  `/flow reveal reset` replays the tour.

## 0.35.79
- Nameplates: the unit you're heading to (the mob to kill or loot for your current stop, or
  its NPC) now shows **only Flow's (o)**, with the objective's count beside it, instead of the
  (o) plus a diamond or skull. Every other unit keeps its skull, diamond or star.

## 0.35.78
- **New spell card.** When you learn a spell, a small card shows it for 10 s. It waits while
  your mouse is on it, while you drag, and while you choose a key. You can:
  - drag its icon onto any bar slot;
  - **Put it on my bar** (the first empty slot, main bar first; it says where);
  - **Bind a key...**: press the key you want. Flow shows what that key does now, warns if it
    moves you, and changes nothing until you click "Yes, bind it". The key casts the spell
    directly, no bar slot needed;
  - **Not on my bars**: Flow stops asking you to put that spell on your bars.

  New ranks of spells you already have, passive spells, and spells learned mid-fight (they
  wait until it ends) don't ask. Setting: "New spells: offer to place or bind them".
- **Hover-to-bind is easier to find.** It's in the arrow's right-click menu ("Key bindings:
  hover a button, press a key..."), on Flow's settings page under your cast key, and on the
  new spell card. Nothing changes until you click Save, as before.
- **Heals land on you with no target.** The game's Auto Self Cast is now one of Flow's setup
  suggestions. Flow's settings show the key that forces a heal onto yourself even with
  someone else targeted ("Heal yourself: hold": Alt, Ctrl, Shift or None).
- The "Put X on your action bars" advice skips spells you said no to and spells a key casts
  directly.

## 0.35.77
- **Flow's (o) over the NPC you're heading to.** The turn-in, quest giver or trainer of your
  current stop wears Flow's target marker above their nameplate, in the route colour (purple
  on Most XP), on top of any quest marks. The party member you follow gets a green one.
  Friendly nameplates need to be on (Shift+V, or /flow quest plates). This replaces the
  orange raid circle, which only showed when nothing else was marked.
- **Following a party member works from the waypoint menu.**
  - "Follow Zed" and "Waypoint at Zed" are now in the route menu's **Your waypoint** section.
  - You can also type a party member's name into "Set a waypoint...", or `/way Zed`.
  - "Clear your waypoint" also stops following.
  - Party members are found by name more reliably, and Flow players who shared progress
    count even if the game hides their name. Following no longer stops at the first roster
    update.
  - `/flow party` and the diagnostics say where the position comes from: the game, sent by
    their Flow, or unknown.

## 0.35.76
- Fixed a Lua error that broke "Stops on the map". Two Flow functions had the same name, and
  the one that opens a stop's card replaced the one that decides which stops the map and the
  Flow Tracker draw, so every redraw failed ("attempt to index local 'goal'").
- Horde characters are no longer sent to Alliance trainers. Profession trainers now include
  Thunder Bluff, Orgrimmar and Undercity, and an NPC of the other faction is never used as a
  stop.
- Quests to pick up: none 4+ levels above you (a new level-1 tauren was sent 700 yd for a
  level-8 quest; they come back as you level). The next part of a quest chain no longer
  shows before you've done the part before it.
- The menu's full-screen "click outside to close" layer can never stay up without the menu
  (if it ever did, the game couldn't be clicked). If that's ever caught, it's logged.
- Self-tests that assumed a Paladin, or the old "all stops" default, now work on any class.

## 0.35.75
- **Finish a zone before leaving it.** The route does this zone's quests before heading to
  another zone. Exceptions:
  - Quests too low (less XP) or 3+ levels above you don't hold you here.
  - A stop just over the border, or your class trainer, can come any time.
  - A turn-in here that needs the next zone first doesn't hold you either.

  Waiting stops say "(Westfall, after this zone)". The Flow Router and the Flow Tracker say
  "Finishing Elwynn Forest first". It's on by default; switch it off in /flow settings.
- **Join the party route.** The Party section of the route menu (and the line under the
  arrow) now offers Your own route, **Join the party route**, or Just Bob's quests.
  - Everyone who joins gets one route for all their quests: objectives, quest items and
    turn-ins.
  - It's **the same route and the same next stop for all of you**. One of you plans it (the
    group leader if they've joined, otherwise the first name) and sends the next 8 stops in
    one short message whenever they change. If that planner goes quiet for 90 s, everyone
    plans for themselves.
  - Flow asks when a Flow player in your group first shares progress, and again when someone
    joins the party route.
  - `/flow party join` and `/flow party leave`.
- Less party traffic: quest progress is now sent as **only what changed** (usually one short
  message after a kill), with the full list only when someone joins or asks.
- The party route is quests only, so everyone plans from the same kind of stops. A
  hand-made route shared with `/flow party share` still works and shows as "Shared stops".

## 0.35.74
- **Hover the easy button** to see the spell's (or item's) own tooltip, why Flow suggests it,
  what the key is locked to in a fight (when that's different), and the next three
  suggestions, each with its reason. Each **on deck** icon has its own tooltip too.
- **Buff items on the Flow key.** At a kill or loot stop (quest mobs, farming meat or cloth),
  or right after a fight, the key offers an elixir, flask or scroll you carry whose buff isn't
  on. If your weapon has nothing on it, it offers a sharpening stone (edged weapons),
  weightstone (blunt) or oil instead. It's out of combat only, never in inns or cities, and
  one press uses it.
- **Batch crafting bar.** Making several at once (Create All, or a count) shows a second bar
  under your cast bar for the whole batch, "Making Charred Wolf Meat 3/10". It fills as each
  one finishes and says "Stopped" if you move.
- **Auction house prices and a watch list.**
  - Opening an auction house looks up the cheapest buyout of what you'd sell there and of
    your watch list, and records anything you browse.
  - Item tooltips show "Auction house: 1g 20s each, 3 h ago". The Flow Seller uses these
    prices to choose between the auction house and a vendor.
  - `/flow ah watch <item> [gold]` tells you (with a sound) when an item is listed at or under
    your price. `/flow ah` lists the watch list; `/flow ah unwatch <item>` removes one.
- The Flow Tracker and world map now show **just the next stop** by default. Choose 3, 5, 10 or
  All in /flow settings or the route menu.

## 0.35.73
- **Whose quests your route covers**, in a group with other Flow players:
  - **Mine:** your own quests.
  - **Combined:** yours and every Flow party member's, planned as one optimal route. Each
    spot is visited once and says who it's for.
  - **Just Bob's:** only what Bob still needs, where he hands in, and your own stops only
    where you need the same thing.

  Choose it from the "Quests: ... (click: change)" line under the arrow, the route menu
  (right-click the arrow, or the Flow Router's Route menu), or
  `/flow party quests mine|combined|<name>`. When someone's progress first comes in, Flow
  asks once: Combined, Just Bob's, or Not now.
- A party member's stop that you've already done yourself (that objective, or the whole
  quest) now says **(done for you)**, so it's clear it's only for them.
- **Follow a party member:** the arrow points at them in green and keeps following as they
  move. "Following Bob (click: stop)" shows under the arrow; the route carries on underneath.
  **Waypoint at Bob** drops your waypoint where Bob is right now. Both are in the route menu's
  "Party members" section, or use `/flow follow <name>|off`. Where the game hides a party
  member's position, Flow players send it to whoever follows them.
- Paladin: a seal is suggested whenever you have none, not only once you target an enemy, so
  it's already up when a fight starts. (A fight that started without one locked the key to
  Judgement, which can't work without a seal.) Not in inns and cities.
- New, off by default: **Leave junk behind when looting** (/flow settings). Grey items stay in
  the corpse and everything else is looted for you. The game's Auto Loot can't skip junk, so
  Flow does the looting while this is on and gives Auto Loot back when you turn it off. Hold
  Shift to loot by hand.

## 0.35.72
- Quest sharing in a party. A quest you pick up is shared when a party member doesn't have
  it. When a Flow player joins (or their quest list comes in), the quests you have and they
  don't are shared one every few seconds, skipping ones they're too low a level for. Each
  quest is offered to each person once per group.
- Quests a party member shares with you are accepted for you, and so are escort quests they
  start, unless your quest log is full.
- On by default: "Share quests with your party" in /flow settings, or /flow share on|off.

## 0.35.71
- Fixed: in a group, Flow asked "Help <you>?" about yourself. The game echoes your own party
  messages back, and this client adds your realm to your name ("Name-Realm"), so Flow didn't
  recognise them as yours. Your own messages (quest progress, party route) are now always
  ignored, while someone with your name from another realm still counts as someone else.

## 0.35.70
- Profession nodes near you: soft clouds on the minimap where ore (tan) and herbs (green) your
  professions can gather spawn, so you can mine Iron while you're in a quest's area without
  it becoming a stop of its own.
- The Flow Tracker gets a line under its stops: "Nearby: Iron Deposit x3 +skill, Kingsblood
  x2", counting spawn spots within 120 yd of you and your next stop. +skill means the node
  still raises your skill; hover the line for the details.
- Only professions you've learned and nodes your skill can gather are shown (Copper to
  Rich Thorium, Peacebloom to Black Lotus). These are spots where a node can appear; the
  game's Find Minerals / Find Herbs shows which ones are up right now.
- On by default: "Profession nodes near you" in /flow settings.

## 0.35.69
- Party quest progress: Flow players in a group now share how far they are on every quest
  (each objective's count, like 3/10, and whether it's ready to hand in). It updates a couple
  of seconds after anyone's quest log changes.
- When a party member's progress arrives, Flow asks once: "Put Bob's priority list first on
  your route?" Click **Help Bob** and the objectives Bob still needs come first on your route
  (kill credit is shared in a party), plus where Bob hands in, then your own stops. Bob's
  stops say "Bob: ...". Anything your own quests already cover isn't doubled up.
- "Helping Bob (click: stop)" shows under the arrow. `/flow party help Bob` starts it,
  `/flow party help off` stops it, and it stops by itself when either of you leaves the group.
  `/flow party` lists who has shared progress.

## 0.35.68
- Each character has its own Flow data now. "Ways to improve" (and the route) showed the last
  character you played, because everything was saved once for the whole account. Fights,
  learned heals, your class trainer, recipes, reagents, profession plan, role, hidden stops,
  bought-back items and the like are now saved per character. Settings, learned trails, cave
  entrances and NPC places stay shared, since they're the same for everyone.
- Your old data is sorted out the first time each character logs in: fights and learned heals
  go to the class whose spells they used, the class trainer list to its class, and recipes to
  the characters with that profession. Plain-Attack fights can't be told apart, so they're
  dropped, and short-lived things (quests an NPC didn't offer, money-blocked stops) start fresh.
- The diagnostics snapshot says which character it's from.

## 0.35.67
- The route looks further ahead: up to 30 stops instead of 14. The nearest stops are still
  ordered carefully, and the rest follow on nearest-next, so re-planning costs no more than
  before.
- New: **Stops on the map**. Choose how many of your next stops the world map and the Flow
  Tracker show: just the next one, the next 3, 5 or 10, or all of them. It's in /flow settings,
  in the arrow's (and Tracker's) right-click menu, and `/flow nav stops 1|3|5|10|all`. The
  Flow Router still lists the whole route, and a stop you point at there always shows on the map.

## 0.35.66
- Finished quests are turned in for you: talk to the NPC and Flow opens the finished quest,
  presses Complete and takes the reward. With several rewards to choose from, you pick (the
  green arrow is Flow's pick for you). Quests that take gold are left to you, and holding
  Shift at the NPC lets you do it yourself. On by default; there's a box for it in
  /flow settings, or use /flow turnin on|off.

## 0.35.65
- Group invites from your friends (WoW friends list and Battle.net friends) are accepted for
  you. Anyone else still gets the usual popup. Turn it off in /flow settings or with
  /flow invites off.
- Quest rewards: a big green arrow (the same one as "equip this" in your bags) marks the best
  pick for your character, the biggest upgrade for the spec you're levelling. It shows when
  you're offered the quest and again when you turn it in.
- Gear advice never suggests something your class can't wear or wield, even for a class Flow
  has no class data for yet (a new Druid was told to equip mail, shields and swords).
- When you press a Flow Action such as "Equip X", what the game says back goes in the
  diagnostics ("You can't use that item"...), so a failing equip shows why.

## 0.35.64
- Druids are supported. Flow suggests Mark of the Wild and Thorns, then Moonfire and Wrath as
  a caster. In Bear Form it suggests Demoralizing Roar and Maul (Swipe on several enemies); in
  Cat Form, Rake, Claw and Ferocious Bite at 4+ combo points. The cast key stays on your form's
  main attack for the fight (Wrath, Maul or Claw). You get heal prompts (Rejuvenation, Healing
  Touch, Regrowth) in caster form, Druid gear stats (Feral, Restoration), trainer spells and
  class trainers (night elf and tauren), and Herbalism + Alchemy as the suggested professions.
- A brand-new character now gets an arrow to their first quest. Quests to pick up used to
  come only from zones where you'd already finished a quest, so with none finished there
  were none. Now the zone you're standing in counts too, as do the zones of quests in your log.
- When the game hides your target's debuffs, Flow remembers your Moonfire, Rake and
  Demoralizing Roar on that mob, so it doesn't keep suggesting them.
- Most XP: quests 3+ levels above you always wait, even at level 1 (a level-4 quest's
  bigger XP used to put it first at level 1).

## 0.35.63
- The world map costs far less while it's open. It used to draw your whole route again
  twice a second; now it does that only when something on it changes (the route, the map,
  the zoom, the stop you point at, the colours or your waypoint). In between, only the lines
  that start at you follow you.
- Mob areas on the map keep their worked-out shape, instead of grouping every spawn again on
  each redraw (that made most of the map's garbage). The moving chevrons only change what moved.
- /flow perf splits the map into "full redraw", "keeping up with you" and "moving chevrons"
  (the chevrons weren't counted before).

## 0.35.62: first public release
Flow's first release on CurseForge, for World of Warcraft: Forever. What's in it:
- **Rotation helper** (paladin): shows the spell to press next and lights up its action bar
  button; click the icon or press your Flow key to cast it. Keeps your seal, blessing and aura
  up, and still heals in time although Forever hides your health from add-ons.
- **Route planner and 3D arrow**: plans your quests and town errands by most XP, shortest path
  or your own pick, on the world map, the minimap and the Flow Tracker. Shows the quests you
  missed and which quests a mob is part of. Best with Questie + QuestieDB installed.
- **Gear and bags**: gear scores for your role, badges on quest rewards, bag icons that say why
  to keep or sell, and the Flow Seller to sell the junk in one go.
- **Professions**: skill plans that become stops on your route, and "make exactly enough" on
  the profession window.
- **Advice list**: training, talents, skill books and other things worth doing now.
- Colour-blind palette, lite mode, Shift-drag to move anything, `/flow help` for every command.
- Paladin only for now. Flow is built so other classes can be added: see CONTRIBUTING.md.
- Flow is free software under the GNU GPL v3 (see LICENSE). You can use it, change it and
  share it, as long as what you share stays under the same licence and keeps the credits.

## 0.35.61
- Your own waypoint is green now (arrow, map line and (o), and its line in the Flow Router),
  so it never looks like a Custom route. Orange means Custom route only. (Colour-blind
  palette: a bluish green.)
- The Custom route button in the Flow Router is greyed out while you're on Most XP or
  Shortest: it comes on by itself when you pick a stop's ^. Same in the right-click menus.

## 0.35.60
- Finished quests are on the route again. Flow looked for each quest's turn-in NPC under a
  name Questie no longer uses ("Finishes"; today's Questie says "Finisher"), so no turn-in
  ever had a place on the map and none made the route. Turn-ins near you now come first, with
  the quest pickups there, before heading out.
- Custom route is back, in the clear orange: pick your next stop with its ^ in the Flow Router
  (or right-click a stop: Go here next). The route goes there first and stays orange, not
  optimised, until you choose Most XP (purple) or Shortest (blue) again. The colour always
  says which you're on, and the Router and menus have all three.

## 0.35.59
- The map: the stop you're heading to has a white ring; every other stop a black one.
- Choosing stops is simpler. Click a stop: open it. Its ^ in the Flow Router: it moves to the
  top, the rest of the route is re-planned after it, and it gets the (o). The (o) is always the
  top row, and nothing else is marked: no more red "selected" stop, and no "From selected"
  order (the route keeps its colour). Click the (o) of a stop you moved, or "Usual order" in
  the menus, to go back.
- Your own waypoint (Ctrl/Alt-click the map, /way, "Point the arrow here") is no longer pushed
  into the route as stop 1. The arrow turns orange and points at it along an orange line on
  the map; the Flow Router shows it as an orange line above the route, with an X to clear it.
  The route waits underneath and the arrow goes back to it when you arrive or clear it.

## 0.35.58
- The dark oval behind FLOW in the login intro is softer: about half dark in the middle,
  fading out to nothing at its edges, so the pillars show through around the word.
- Flow Seller has the same title bar as the Flow Tracker and Flow Router (dark bar, orange
  accent, an icon, gold title). All three now come from one place, so they stay matched.
- Right-click menus: "Move on (hide this for now)" is now "Hide this stop".

## 0.35.57
- Quests could go missing from the route while you stood right where they're done (Red Linen
  Goods among the Defias). Flow keeps up to 80 spots per objective, and it took the first 80
  Questie lists: one mob with lots of spawns filled them from one corner of the zone, and the
  other eight mobs that drop the bandana got none. Spots are now spread over every spawn of
  every mob, your current zone first. Professions' gathering and vendor spots too.
- `/flow nav why` (and the diagnostics) list quest objectives that aren't on the current plan,
  with how far their nearest known spot is.
- Two self-tests failed on completionist routes (they assumed the default route): fixed.

## 0.35.56
- Flow's code is now checked before you ever /reload: a Lua checker (luacheck) reads every
  file for the kind of slip that used to reach you as a Lua error or a dead button (a name
  typo, a missing "local", using something before it's set up). The whole add-on passes with
  no warnings. No change in game: the tidy-up removed unused leftovers only.

## 0.35.55
- The Flow Router's Route dropdown didn't open: the same waypoint error as the arrow menu
  (fixed in 0.35.54). Menus now fail safely: if building a list ever errors, it's logged and
  said in chat, and the menu still opens.
- The arrow turns with your character, only. The map-style and minimap modes are gone (neither
  turned the way you look). It can't follow the camera as you swing it around: the game
  doesn't give add-ons the camera's direction.
- Catching breakage sooner: Flow runs its self-tests 8 seconds after every login and /reload,
  and if any fail you get one red line in chat naming it. New "click" tests press Flow's own
  buttons (the arrow's right-click, the Router dropdown, Tracker rows) and check a menu opens.

## 0.35.54
- Fixed: the arrow's right-click menu broke once a waypoint was set (Nearest repair / vendor,
  Point the arrow here): Forever gives the game's map pin position as a plain table, and Flow
  called a vector method on it ("Waypoint.lua:20: attempt to call a nil value").
- The arrow turns with your character again by default (everyone is switched back once). Map
  style (up = north) is still in the arrow menu, now labelled for what it does: it doesn't
  turn with you or the camera. No mode can follow the camera: the game doesn't tell add-ons
  where the camera points.

## 0.35.53
- The camera stays where you put it: the game's "Camera Following Style" swung it back behind
  you whenever you moved. Flow switches it to Never once (you asked); it's a suggested setting
  in Options > AddOns > Flow if you want it back.
- The arrow can turn three ways (right-click it, "Arrow turns"): north-up (the default, fixed
  to the screen: it only turns as the direction to the stop changes), with my character, or
  like my minimap (turns with you if your minimap rotates, north-up if it's locked).
- Flow Router: one "Route:" dropdown (current quests, optimal with or without professions,
  completionist, and the order) instead of two checkboxes and a sub-box that couldn't reach
  Completionist. The route list moved up into the space.
- Flow Seller: an "Auto-sell" switch on the drawer's header, and both auto-sell switches (all,
  and grey junk) in Options > AddOns > Flow.
- README brought up to date with everything since 0.35.

## 0.35.52
- Auto-sell: opening a vendor now also sells everything else Flow marks "sell" (gear you've
  outgrown, outgrown food and drink, unused materials...), not just grey junk. Up to 12 a visit,
  the size of the vendor's buyback tab, so anything sold by mistake can be bought back from
  Flow's vendor drawer; buying it back tells Flow never to sell that item again. More than 12:
  the rest go on the next visit. On by default; Options > AddOns > Flow: "Auto-sell everything
  Flow marks to sell".

## 0.35.51
- Fixed: a finished quest's turn-in right next to you waited behind every quest pickup in the
  hub. A hub's business now includes ready turn-ins with the pickups (like a walkthrough: hand
  in, pick up, head out), and each turn-in frees a quest log slot for the pickups.
- North-up arrow (the default): the arrow points the way on the screen like a map, up = north.
  Right-click the arrow ("North-up arrow"), Options > AddOns > Flow, or /flow nav northup to
  switch back to turning with your character. (Add-ons can't read the camera's direction.)
- "Point the arrow here (your waypoint)" on every stop's right-click menu (world map, Flow
  Router, Flow Tracker): the arrow goes there first; the planned route stays as it is. Any spot
  on the map: Alt-click it.
- Selling: food and drink you've outgrown is marked to sell once you carry 10+ of a better tier
  of the same kind for your level.
- Lite mode in dungeons, raids and boss fights: route planning pauses, the arrow and minimap
  update twice a second, the map and tracker refresh every 2 s, the minimap areas pause. The
  rotation, the Flow key and bags run as normal.
- Flow Tracker: a faint line down the left of the stops with a small down chevron at the end:
  the order runs top to bottom.

## 0.35.50
- Minimap areas are one smooth shape per group of spawns, like the world map's areas, instead
  of the outline of many circles. Only your current stop's area shows (and the one you hover
  in the Flow Tracker).
- The better / worse arrows above the spec icons are always full strength (they faded with
  the spec icons for specs you aren't levelling).
- Learning from your bags: anything you can learn right now (a recipe, a scroll or book that
  teaches you something, not already known) is offered on the Flow key: "Learn: X". When your
  bags are full it comes first: learning frees the slot.
- Nearest repair and nearest vendor: right-click the arrow ("Nearest repair", "Nearest vendor
  (sell)") or /flow way repair | vendor. Flow sets your waypoint on the closest one it knows:
  merchants you've visited (it now remembers which ones repair) and every vendor and repairer
  in Questie's data. When it's far, it reminds you where your hearthstone goes.

## 0.35.49
- Fixed a blocked action: the world map's own pins were blocked in combat ("taint from Flow:
  Button:SetPassThroughButtons()"). Flow was opening the game's quest log panel itself to make
  room for the Flow Router, which ran the map from Flow's code. It never touches the game's
  map or quest panels now: with the quest log open the Router covers it, otherwise it docks
  beside the map. The stop card's link is now "Select in quest log" (press L or M to read it),
  and "Show on map" highlights the stop on Flow's map layer.
- Map: a route on/off button sits right above Flow's drawer button.
- Map labels push each other apart: each one tries eight spots around its point and takes one
  that doesn't cover another label; with no room it drops the [level] and keeps the number.
- Bags full: the "sell at a merchant" stop is planned even with a detour (it was only planned
  when a merchant was on your way).
- Flow button: the next three spells are "on deck" to its right, shrinking, with their cooldown
  timers, moving up and down as things change. Auto attack moved to the left (the "active"
  side).

## 0.35.48
- The Flow button shows a small crossed-swords badge (top-left, gently pulsing) while auto
  attack is on.
- Heals: your health is hidden from add-ons on WoW: Forever, so Flow's heal timing never fired.
  It now uses the game's own low-health warning (the red screen flash, about a third of your
  health): when it's on, Flow suggests your fastest heal. In combat that's on the Flow icon and
  glowing on your bar (the key itself is locked for the fight). New suggested setting:
  "Low-health screen warning" (needed for this).
- Stunned, feared or rooted: Flow suggests the spell that breaks you free when you have one
  (Will to Survive or Every Man for Himself, Will of the Forsaken, Escape Artist, Blessing of
  Freedom for roots).
- `/flow api` reports whether the low-health warning and loss-of-control can be read here.

## 0.35.47
- The Flow button shows a cooldown timer: seconds left, big in the middle of the icon (tenths
  under 10 s, minutes when long). Not for the 1.5 s global cooldown. Items too (a lure...).
- In a quest's area the arrow is the ring again. Pointing at the nearest spawn spot (0.35.45)
  sent you back and forth: those are where things CAN spawn, not where they are. Standing on
  one still makes the pillars wave.

## 0.35.46
- The Flow button's "drag to move" label (hold Shift) now sits above the button, on a dark tab,
  instead of covering the action's text below it. Hovering the handle lights it up, shows the
  move cursor and a tooltip, so it's clear you can grab it.
- Right on the spot (on a spawn spot, or at the stop itself), the arrow's pillars run a sine
  wave around the ring.
- Minimap clouds: redrawn only when something changed (you moved, turned, zoomed, or the stop
  changed), without the memory churn (it was 1.3 MB a second).

## 0.35.45
- Weapons: Flow now checks the weapon skills you've actually trained, not only what your class
  may use. A sword before you've learned Swords isn't offered as an upgrade (no more "you do
  not have the required proficiency"); it's kept, its tooltip says so, and if it would be an
  upgrade the route gets a weapon master stop (Woo Ping in Stormwind, Buliwyf Stonehand in
  Ironforge...) to learn it. Guns stay "your class can't use this": paladins never can.
- In a quest's area the arrow now points at the nearest spot where the thing you need spawns
  ("Nearest Bundle of Wood: 23 yd"), from Questie's spawn data, and moves on to the next spot
  after you loot one. The ring shows only when you're right on a spot.

## 0.35.44
- Fixed: with the Fishing Pole on and no note of your weapons, "put your weapon back" picked by
  item level and chose the Rust-covered Blunderbuss (a gun paladins can't use). It now uses
  Flow's gear check: your best usable weapon for your levelling spec.
- New: upgrades on the Flow key. Out of combat with nothing to cast, the key offers "Equip X
  (upgrade +N)" for gear in your bags that's better for your levelling spec (or fills an empty
  slot). Target an enemy and it comes first: "Before the fight: equip X". Weapons wait while
  you're fishing.
- Minimap areas are one soft cloud like the game's own quest areas, instead of a pile of
  overlapping circles.

## 0.35.43
- Fixed: talking to a quest giver could hide quests they DO offer (7 at once in one talk), so
  "Accept:" stops vanished for quests you hadn't taken. Flow now only judges from a real list
  of quests on screen, never in the seconds after you accept or turn in, needs two visits a
  minute apart, and skips for a day instead of a week. The ones it wrongly hid are back.
- Fixed: a quest you just accepted stayed on the route as "Accept:" until a background scan
  finished. It now leaves at once (checked against your quest log), and the route refreshes
  when the scan ends.
- Clicking anything in Flow that opens a window (arrow drawer, stop card, menus, advice) hides
  the hover tooltip, and the arrow shows no tooltip while its drawer is open.
- Intro: FLOW is bigger and bold, on top of the spinning pillars (it was drawn under them).
- The Flow key no longer offers "Cast your line" just because the pole is on: away from a
  fishing stop or where you last fished, it offers to put your weapons back.

## 0.35.42
- Cooking: Flow plans cooking where you stand only if you can make a campfire (you need Simple
  Wood AND Flint and Tinder). Otherwise it plans it at a real fire: by the cooking trainer
  (Goldshire's inn), where the Flow key opens Cooking and makes them. No known fire: the stop
  waits, saying why.
- Bags: the old green "equip now" arrow in the top-left corner is gone. The per-spec marks say
  it (green up = better for that spec, your levelling spec brightest).
- The arrow's panel is a drawer: it slides down out of the arrow, joined to it, with a ^ tab at
  the bottom to fold it back up (or click the arrow). It no longer moves. The stop card from the
  Flow Tracker and Router is still its own window with an X.

## 0.35.41
- The arrow's pillars stay small when you arrive (only a little taller than while pointing),
  and bounce up quickly as the change happens.
- The Flow Router has a header like the Flow Tracker's (dark bar, orange accent, its own
  spyglass icon), with the "?" help on the right.
- The item your current stop wants you to use (a recipe to learn...) gets Flow's (o) marker
  in the route colour on its bag slot, top-left.
- The Flow Action border is no longer route purple (it read as "epic"): spell steps use the
  spell colour (light blue), item steps the item's own quality colour.

## 0.35.40
- Fixed: at "Learn Brilliant Smallfish: use the recipe in your bags" the Flow key offered to
  equip your Fishing Pole (the word "fish" made Flow think it was fishing). Only quest
  objectives like "catch 5 fish" are guessed from their text now.
- "Make 32 x Brilliant Smallfish" with the recipe already in your bags now says "use the recipe
  in your bags first", not "buy" it.
- Diagnostics: blocked actions carry the Flow version; `/flow api` reads UnitHealthPercent (it
  may let Flow see how hurt you are).

## 0.35.39
- Crafting where you stand ("Make 4 x Roasted Boar Meat" when you carry the meat and no fire is
  known nearby): the Flow key now does all of it: makes a campfire (Basic Campfire), opens
  Cooking, then makes exactly the right number. First Aid skips the fire. A recipe in your
  bags: the key uses it.
- No Simple Wood for the campfire: a "Buy Simple Wood" stop goes on the route.
- When you're at a stop like that, the arrow's ring shows its icon bouncing in place of the
  ball: the cooking (or other profession) icon for crafting, a bag for something to use from
  your bags.

## 0.35.38
- The 3D arrow's ring has height: its dots are now little pillars with lit caps (short while
  it points the way, tall and glowing in the route colour when you've arrived). The dot in the
  middle is now a shaded sphere floating over its shadow.
- New login intro: the pillars stand tall and spin fast around a deep gold FLOW, slowing to a
  stop, with "Flow (unfettered)", the version and status underneath; then the arrow appears
  over the still pillars.
- What the route optimises is now pluggable (for contributors): a `routeObjective` registry.
  Most XP and Shortest are the built-in ones; others (fishing only, a profession race) are a
  registration away. `/flow nav sort` lists them.

## 0.35.37
- Fixed a "blocked" error: dragging the Flow cast icon when a fight started tried to finish the
  move in combat, which the game forbids for that button. A drag still going when combat
  starts is now finished just before the fight.
- Fixed: Flow counted 0 of every item, because WoW: Forever moved GetItemCount into C_Item.
  Crafting counts, lures and "put your weapon back" all read your bags correctly now.

## 0.35.36
- The arrow's panel (click the arrow) can be dragged by its title band too, like the stop
  card; it then opens where you left it (right-click the title to put it back under the arrow).
- Gear marks are one style everywhere: the game's green bag arrow pointing up = better for
  that spec, the same arrow red and pointing down = worse, a short grey dash = about the same.
- After-fight heal: offered after any fight of 6 seconds or more, for 15 seconds (it was only
  after 15-second fights, for 10). Your health is hidden from add-ons on WoW: Forever, so Flow
  can't tell how hurt you are; `/flow api` now also checks whether the damage meter or the
  health bar could tell it.

## 0.35.35
- Fixed: after a fight away from the water, the Flow key kept offering "Cast your line" and
  the game said "didn't land in fishable water" over and over. Now that message tells Flow
  there's no water there: away from a fishing stop it offers to put your weapons back
  instead; at one, it says "Face the water, then cast".

## 0.35.34
- Target an enemy with your Fishing Pole still on, and the Flow key puts your weapon back on
  first (then your shield), before your pull, even at the fishing spot. If Flow didn't note
  what you had on, it picks the best weapon in your bags. It won't offer the pole again while
  the enemy is targeted.

## 0.35.33
- The login intro starts straight away with the spin and "Flow (unfettered)" (it used to show
  your quest first and then take the arrow over, which flashed), and lasts about a second
  longer. The status line fills in as quest data and your route load.

## 0.35.32
- The login title card is gone. Instead the arrow plays a short intro: it spins up, settles
  into its ring with FLOW in the middle, and underneath says "Flow (unfettered)", the version,
  and what Flow is working with (spells, Questie, stops planned). Then it points the way as
  usual. `/flow splash` replays it; Options > AddOns > Flow turns it off.
- "ways to improve" in chat now shows Flow's version.

## 0.35.31
- The stop you choose ("Go here first") stays marked: on the map it's red inside with a bold
  dark red ring and its area stays red (like when you hover it); in the Flow Router its row is
  tinted red with a red bar, and its marker turns red. The route itself stays in the "From
  selected" orange.
- The stop card (Flow's quest view) can be dragged by its title band. It then opens where you
  left it; right-click the title to put it back beside what you click.

## 0.35.30
- Flow key with an NPC selected (Lee Brown): Fishing and Find Minerals now cast on you, never
  on your target, so they don't fail. Reeling in and gathering use the game's Interact, which
  goes to your target when you have one, so with a friendly target selected the key first
  clears it (one press). Enemy targets are left alone (that's your pull).
- Flow Router: the title stands alone; a "?" on the right shows a small legend with the same
  ^ handle and (o) marker the rows use. The background is darker.
- Flow Router and the quest log: with the Router open, the game's quest-log button now just
  closes the Router and shows the quest log (it used to close and spring back open). Flow's
  button still opens the Router over the quest log, and closes both.

## 0.35.29
- `/flow perf` also shows how much memory each part churns through (KB/s), and how much Flow
  really keeps after a clean-up, to track down a memory reading of 96 MB.
- Fixed a self-test that still used the old fishing check.

## 0.35.28
- Smoother: Flow no longer re-plans the route every 8 seconds while you stand still (only after
  you move 30 yards, or when something changes), and the background refresh of the stop list
  runs every 30 seconds instead of 10. Each one took 20-40 ms, a small stutter you could feel.

## 0.35.27
- Crafting: Flow makes exactly what reaches your target. The profession window gets a small
  Flow panel: "make 11 x Heavy Linen Bandage", First Aid 47 -> 58, and a **Make 11** button that
  crafts exactly that many. Hover it for why that number and what's next. When the skill gets
  there, Flow says "that's enough, stop crafting" and names your next stop.
- Fixed: a crafting plan vanished once you were within 10 points of its target (halfway
  through), so nothing told you when to stop. It now holds until the target is reached.
- Route stops highlight the count in "Make 11 x ...".
- Fishing keeps up with the water you'll fish in (about 25 by level 10, 75 by 20, 150 by 30)
  instead of the crafting curve, which asked for 58 at level 8.

## 0.35.26
- Fixed: the Flow key stopped fishing after the first fishing quest. The next Fishing stop
  (the "skill behind your level" one) didn't say it was for Fishing, so the key didn't
  know. Now any fishing stop counts, including quest objectives like "catch 5 fish". Fishing
  also continues wherever you have the pole on and are casting, until you walk away (then the
  key puts your weapons back).
- New: a "Buy a Shiny Bauble (lure)" stop with the Fishing Pole, when you carry no lure
  (optional, planned when the vendor is on the way).
- Options > AddOns > Flow: turn off the login title card, and turn the key's fishing and
  gathering steps on or off.
- The title card now sits lower, below the game's zone name.

## 0.35.25
- `/flow perf`: how much CPU and memory Flow uses, per part (arrow, rotation, route planning,
  world map, tracker), and any single update slow enough to feel as a hitch. Saved with the
  diagnostics so slow spots get noticed.
- The Flow Tracker shows a spinner and "updating route..." while the route is being redone.

## 0.35.24
- Professions chain: when Fishing is on your route, the fish you'll catch count toward
  Cooking (Brilliant Smallfish levels it like wolf or boar meat), so there's less meat to
  farm. The recipe (about 40 copper) goes on the route as a stop. The farm stop says how many
  fewer kills fishing saved you.

## 0.35.23
- Progress reads as a path everywhere Flow writes it: "Loot Stringy Wolf Meat 9 -> 66",
  "Slimy Menace: 0 -> 7 Murloc slain".

## 0.35.22
- Fixed: the Flow key and the icon did nothing out of combat (Devotion Aura, blessings, seals).
  Once the button had nothing to cast it hid itself and never came back until a fight started.
- New: Flow Actions on the same key, out of combat, at your route stop. Fishing: equip your
  pole, put on your best lure, cast, then press again when the bobber splashes. Mining and
  herbs: turn on Find Minerals or Find Herbs, then gather. Leaving: your weapons go back on.
  `/flow action` says what it would do and why.
- New suggested setting: "Interact key reaches objects" (needed to reel in and gather with the key).

## 0.35.21
- Fixed a self-test that dropped the oldest diagnostics line when the log was full.

## 0.35.20
- Fixed: "Flow has been blocked from an action only available to the Blizzard UI" when using
  the game menu. Flow replaced the game's popup table (0.35.17), which taints every popup,
  including Log Out and Exit. Flow also no longer closes the Options window from its own code.
- Blocked actions are now logged (what was blocked, which add-on was blamed, what was open)
  and tools/read-diag.ps1 shows them in their own section. Developer installs turn on the
  game's taint log so the cause can be found. A self-test checks the game's global tables are
  untainted.
- Flow's settings now live in the game: Game Menu > Options > AddOns > Flow. The page has your
  cast key, Flow's options (colour-blind colours, 3D arrow, minimap areas, route on the map) and
  every **Suggested WoW setting** (auto loot, nameplates, target of target, instant quest text,
  camera zoom, timestamps, ...) with what Flow suggests, plus "Use Flow's suggestions".
  /flow settings and /flow setup open it.
- Flow's target marker (o) everywhere: a ring in the route colour (epic purple in Most XP
  order) around a dot, for the stop the arrow points at on the world map, on the minimap and in
  the Flow Router, matching the arrow's ring when you arrive.

## 0.35.19
- 3D arrow (the new default): a thick chevron lying on the ground ahead of you, tilted towards
  the horizon with perspective, a lit top, darker sides, a soft shadow and a slight float. Its
  ring lies flat on the ground too. It turns left and right like before; it can't point up or
  down (WoW: Forever gives no heights). Right-click the arrow and untick "3D arrow", or
  `/flow nav arrow flat`, for the flat line arrow.

## 0.35.18
- Fishing needs a Fishing Pole: without one, "Buy a Fishing Pole" comes first and the fishing
  stop shows "needs a Fishing Pole". Fishing stops also suggest a Shiny Bauble lure.
- Minimap areas: the stop the arrow points at shows its area on the minimap (discs and a
  border, like the world map). Hover a row in the Flow Tracker and that stop's area lights up
  in the hover colour too, so you can see whether you stand in this stop's area, the next one's,
  or both.

## 0.35.17
- Waypoints from pasted coordinates. `/way` now works too (unless TomTom has it), and so does
  a whole pasted line: `45.2 63.1`, `(45.2, 63.1)`, `/way 45.2 63.1 Hogger`,
  `/way Elwynn Forest 45.2 63.1 Hogger`, `/way #1429 45 63`.
- Arrow menu (right-click): "Set a waypoint (paste coordinates)..." opens a box to paste into,
  and "Clear your waypoint".

## 0.35.16
- Mount milestone. Five levels before riding level the advice list tells you to start saving
  (how much, and what you have). At riding level "Learn riding" goes on the route as a
  milestone, then the mount itself; each waits, with its price, until you can pay. Paladins
  and warlocks get their mount from a class quest, so they only save for riding.
- The riding level (40) and prices (about 20g riding, 80g mount) are the classic ones, shown
  as estimates until WoW: Forever confirms them; they are one line to change in
  Modules/Nav/Mounts.lua.

## 0.35.15
- Fixed: "Learn Heavy Linen Bandage" (and other recipe stops) stayed after you learned it at
  the trainer. Flow now notices the "You have learned..." line at once.
- New route: **Completionist** (arrow menu, or `/flow nav complete`): every quest you can still
  do in the zones you are questing in, grey ones included, in the shortest order. XP does not
  reorder it.
- Class training is a milestone: it always makes the route (never dropped as too far) and
  counts as half the distance of a quest stop, so you train as soon as it fits around the
  quests on the way, instead of whenever you happen to pass the trainer.
- Quests that come into range as you level are folded into the route by themselves (the
  route re-plans on level up).

## 0.35.14
- For contributors: CLAUDE.md (how to work on Flow with an AI assistant), CONTRIBUTING.md,
  and GitHub issue and pull request templates.
- Tools find your WoW: Forever folder and account by themselves (set FLOW_WOW_DIR /
  FLOW_WOW_ACCOUNT to override); combat reports go to reports/ by default.

## 0.35.13
- Flow Router: the active stop (where the arrow points now) shows a selected radio dot, a
  white ring around a dot in the route colour, instead of the ^ (replaces the 0.35.12 star).
  Hover says the arrow points here; if you chose it, a click clears your choice.
- Optional profession farming (meat for Cooking when no quest needs it) is never a stop of
  its own any more, so Flow no longer sends you off to kill wolves. It is listed under "Along
  the way" in the arrow panel: loot those mobs when your quests bring you to them.
- Fixed three icon paths with single backslashes (money-blocked stops, lock icon, quest
  reward coin).

## 0.35.12
- Flow Router: your selected stop shows a filled star instead of the ^. Hover it to see that
  the route starts there; click it to clear the selection and go back to your usual order.

## 0.35.11
- Clicking a stop (Flow Router row or point, Flow Tracker row, map area) opens Flow's own
  card for it beside what you clicked, and the Flow Router stays open. The card has links:
  "Open in quest log" (the old behaviour), "Show on map" and "Go here first". Click the stop
  again, the X, or Esc to close it.
- World map areas: only the patch the route actually goes to is drawn for each stop; point at
  a stop to see every place its mobs live.
- Fixed: the arrow panel's fallback icon path (single backslashes).

## 0.35.10
- Farm stops count like quest objectives: "Loot Stringy Wolf Meat or Chunk of Boar Meat 9/66
  (~150 kills)". The count is what you carry out of what the plan uses.
- World map: every area stop gets its own patch with a border around it (the next stop
  stronger, the one you point at in the hover colour). Hover a patch to see the stop number
  and what you need there; click opens it, right-click for the menu.

## 0.35.9
- World map: a stop that is a whole area (mobs to kill, things to loot, meat to farm) shows
  where its mobs live as soft discs in the route colour, for the next stop and the one you point
  at, instead of a single dot. Farm stops also get the ring on the arrow when you are there.
- Farming is realistic now: "Loot 66 Stringy Wolf Meat or Chunk of Boar Meat (~170 kills)".
  Each material has a rough drop rate, and Flow learns yours as you loot those mobs.
- Either meat will do: wolves and boars both count, and meat already in your bags is cooked
  first.
- Optional professions (not needed for a quest) are "loot as you quest": their farm stops only
  come up when the mobs are on your way, instead of pulling you off to grind.

## 0.35.8
- Setup: new "Target of target" row, suggested on. On clients that keep it in Edit Mode the
  row says where to find it (Target Frame > Target of Target).
- Setup: when an update adds a suggestion you have not seen and that is off, the setup table
  opens once more, 30 seconds after login, with a line in chat naming what is new.
- README: feature list brought up to date (route orders and colours, Flow Router, Flow Tracker,
  quest areas, corpse arrow, blocked stops, professions, Flow Seller, self-tests); banner uses
  the current route colours.

## 0.35.7
- Arrow: in a quest area (the ring is showing), hovering the arrow or its text opens the full
  panel and moving away closes it; click to keep it open. Elsewhere hover shows a tooltip and a
  click opens the panel, as before.

## 0.35.6
- Fixed: "Buy a Mining Pick" (and "needs a Mining Pick") stayed after you bought one: Flow only
  looked for the classic item ID. Tools now count by ID or name, in your bags or equipped.

## 0.35.5
- Flow Seller (the vendor drawer) stays on screen at every vendor. With nothing to sell it's
  collapsed to its header, "Flow Seller  0 items to sell"; click the header to open or close it.
  With items to sell it opens as before.

## 0.35.4
- Flow Seller never suggests selling a profession tool (Mining Pick, Blacksmith Hammer, Skinning
  Knife, fishing poles, Arclight Spanner) while you have or plan that profession; bags show the
  profession icon with "tool for Mining".

## 0.35.3
- Cast key check: each press of your Flow key is logged in the fight record (what it was bound
  to at that moment, whether a text box had the keyboard, and whether the button then got the
  click), to find why the key sometimes does nothing.

## 0.35.2
- Party: forming a group as leader no longer builds a party route from everyone's quests and
  switches you onto it (it flooded the tracker and map). You get a one-line hint instead; others
  still get the join prompt when someone shares one.
- Right-click menu, in a group: Your own route / Party route, Share a party route, Leave it.

## 0.35.1
- Forever blocks measuring nameplates on screen, so the arrow no longer tries to point at visible
  quest mobs (it logged an error each time); the ring stays.
- `/flow talents` reads the modern talent system (C_ClassTalents), which Forever uses.
- Checked: this client gives addons no height (always 0), so no up/down hints; caves are learned
  from your trails instead.

## 0.35.0
- Caves: Flow marks trail points you walk indoors and learns entrances (where you go from
  outdoors to indoors). A stop inside is no longer pointed at in a straight line (that led on top
  of the cave, e.g. Book Return): the arrow follows your trail in, or heads for the entrance
  ("it's inside: entrance first"). Needs one walk in to learn the cave.
- Map points work like rows in the Flow Router list: hover = details (highlighted in place),
  click = open it, right-click = menu. Only the ^ handle in the list previews or changes the route.
- Cast key: Attack uses the spell button too, so pressing the key on an enemy starts auto attack.
- Diagnostics: whether this client gives addons heights (for up/down hints).

## 0.34.1
- Gear: while you wear a two-hander, a one-hander or shield is valued as a pair with the best
  partner in your bags (a shield for a one-hander, a one-hander for a shield), shown as "as a
  pair with ...". Retribution, which uses no off-hand, keeps comparing the one-hander alone.
- `/flow talents` (and the diagnostics) list this client's talent trees, for writing the
  talent plan.

## 0.34.0
- Crafting materials no profession of yours uses (learned or planned) are offered for sale (plain)
  or the auction house (better quality). Materials for planned professions are kept, e.g. Linen
  Cloth for First Aid before you've learned it.
- Weapon speed now counts a little in the gear score (up to one point either way), per spec
  preference (Retribution: slow).
- Tests: quest availability (level, holiday events, quests a giver didn't offer), sell decisions,
  weapon speed (25 in all).

## 0.33.1
- Items kept for several reasons list them all (e.g. Linen Cloth: the Redemption class quest; for
  First Aid: Linen Bandage). Profession materials name every profession of yours that uses them,
  including from Flow's levelling guides.
- Flow Router (the map drawer, renamed): "Show route on map" switch (off = the list only).
- Route lines on the map are fully opaque and a touch thicker, so they show the exact route colour
  (epic purple for Most XP first).

## 0.33.0
- After-fight heal prompt: only after fights of 15 s or more, for 10 s, and never once you target
  an enemy (you're pulling: attacks first). It was offering Holy Light before attacks at nearly
  full health. Now tested rule by rule.
- Dead: the arrow turns red and points back to your corpse ("Release your spirit" before that),
  with the minimap dot on the corpse.
- Quest stops show a quest icon in the tracker and route list: "!" to accept, "?" to turn in, a
  grey "?" for objectives of quests you're on.
- Hovering the ring lists every quest stop you're in the area for ("Also here").
- Tests: 22.

## 0.32.2
- Moving the spell icon: hold Shift (out of combat) and a "drag to move" handle appears over it;
  drag that. Dragging the secure button itself didn't work (it takes the press as a click).

## 0.32.1
- Cast key: a fight that starts while the after-fight heal is offered no longer locks the key
  to Holy Light for the whole fight (seen in the fight records); it locks to Judgement.

## 0.32.0
- Arrow: anywhere in a quest's area counts as arrived (within 45 yd of any spawn of its mobs or
  objects, not just the point the route picked), so it shows the ring there instead of pointing
  you back to one dot. In the area, when one of the quest's mobs or NPCs has a nameplate on
  screen, the arrow points straight at it ("There: Kobold Vermin").
- Hover the arrow, ring or its text for the stop's details (quest progress...).
- Heals from the cast key always land on you, whatever you have targeted. Presses and the
  game's errors in the 15 s after a fight are recorded too.
- "Choose your professions" no longer shows once you've learned two main professions.
- Tests: quest area, professions advice (19 in all).

## 0.31.1
- Cast key: never locked to nothing for a fight. The fight records showed pulls with no
  suggestion, so the key did nothing all fight; now the class picks (Paladin: Judgement, or a
  seal if you have none).
- Order modes coloured in menus and the map list: Most XP purple, Shortest blue, From selected
  orange.
- Clickable things look clickable: hand cursor on route rows, map points and the ^ handle; tracker
  rows also show "open".
- Arrived: the arrow turns into a pulsing ring with a dot in the middle.
- Route chevrons are white on every leg.
- Fixed: the advice list's go-arrow icon path (single backslashes).

## 0.31.0
- Cast key and icon: Forever ignores macro-type secure buttons (fight records showed every press
  arriving with the right spell, and nothing cast). The button now uses the "spell" type; only
  Attack still uses /startattack. Fight records also log the game's own errors and casts.
- After a fight of 6 s or more, the icon offers Holy Light for up to 12 s (Flow can't see your
  health in Forever, so it's a prompt; it goes when you heal or fight again).
- No buff reminders while resting (inns, cities); everywhere else they keep coming.
- One spec badge everywhere items are marked (bags, quest reward choices, vendor drawer): an icon
  per spec with an arrow drawn right above it (up better, down worse, flat about the same). Quest
  rewards used to show plain coloured squares.
- Tests: spec badge, after-fight heal (15 in all).

## 0.30.1
- Route: a quest's turn-in now comes along with its objectives (it used to fall off the end of
  the 14 nearest stops, so the route stopped at the last objective).
- Quests that aren't on offer stay off the route: event quests only while Questie says the event
  is on (e.g. An Apple Treat after Hallow's End), and when you talk to a quest giver, quests Flow
  expected but they don't offer are skipped for a week.
- The text under the arrow clicks like the arrow (left: panel, right: menu).
- Vendor drawer: the button says what it sells ("Sell 16 items for 1s 20c"), and the junk line
  reads "No junk left (4 grey items sold this visit)".

## 0.30.0
- Bags: gear shows a small icon per spec along the bottom with an arrow above each: up = better
  than that spec's gear, down = worse, flat bar = about the same (your levelling spec brighter).
  The sell coin and keep icons moved to the top right.
- "From selected stop" survives /reload: the chosen stop is saved, the radio and route colour
  come back as they were.
- Cast diagnostics: each fight logs what was suggested at the pull, what the key was set to,
  whether the button received your clicks or key presses, and what Flow suggested during the
  fight ("[cast]" lines), to find why the key doesn't cast.

## 0.29.1
- Splash: 2 s.
- "Hide this stop" in the menus is now "Move on (hide this for now)".
- "From selected" is greyed as "Select a waypoint" until you pick a stop, then it reads "From
  selected" and is ticked.
- From selected stop is legendary orange (route, arrow). Hovering a stop now shows only the route
  you'd follow, all in that orange, instead of two routes in different colours.
- Route lines and points sit one layer (frame strata) above the map, so map objects can't cover them.
- "Ways to improve" no longer lists quests to accept (they're on the route, tracker and map
  list); it sticks to spells, training, gear, talents and professions.

## 0.29.0
- Fixed: the spell suggestion (icon and cast key) stopped. Forever hides your buffs from addons
  (often in combat) and reading them threw an error that stopped every suggestion. Now Flow
  remembers the seals, blessings and auras you cast and uses that when buffs are hidden, and one
  failing check only skips its own rule.
- Fixed: vendor drawer icons (wrong icon call).
- Map list rows: an up-arrow handle on the left routes from that stop (hover it to preview).
  Clicking the row opens it (quest details; the drawer folds away so they show). Hovering shows
  the details right there. Right-click for a menu.
- One readable tooltip for every stop (map pins, map list, tracker): title and level, the task
  in white, objectives with progress, a short quest text, details, XP, then a hint.
- Arrow panel: the task now has a band of its own in the route colour (icon, type, the task in
  large text, distance), then the rest.
- Self-tests: `/flow test` (12 tests: registry, skill objectives and planning, XP, route colour,
  planner order and dependencies, blocked labels, buff memory, gear rule, menu, tooltip). They
  also run on every /reload into the diagnostics.

## 0.28.1
- Flow Tracker: Shift-drag its header to move it, even when docked (dragging undocks it). Drop
  it just under Questie's tracker to dock it again.

## 0.28.0
- Route and arrow share one colour, and it shows the order mode: purple (epic) = Most XP first,
  blue (rare) = Shortest path, gold (artifact) = From selected stop. Previewed route yellow,
  yours grey meanwhile, hovered stop red. Colour-blind palette keeps the same roles.
- Map drawer: the "Flow route" bar at the top is gone (the square map button does it); hidden
  stops are always listed (greyed, click to bring back).
- Profession stops (skill plan, tools to buy) follow "Include professions": off means none.
- Buying stops carry a price (guide estimate until you've seen it at a vendor, then the real
  one) and are listed as blocked until you can pay.
- Flow Tracker docks under Questie's tracker and opens downward.
- Splash: 1 s.

## 0.27.0
- Route order has three modes (map list, arrow menu): Most XP first (default), Shortest path,
  From selected stop. Clicking a stop on the world map selects it; picking one of the other two
  clears it. When the selected stop is done, the route goes back to your usual mode.
- Flow Tracker: clicking a stop opens it (quest in the quest log, anything else on the world map,
  highlighted) instead of changing the route. Right-click for a menu. The route is changed on
  the world map only.
- Flow Tracker docks on top of Questie's tracker: one column, Flow opens upward from its
  header, Questie downward from its own, one open at a time or neither. `/flow tracker undock`.
- Right-click menu (arrow and tracker rows), in Flow's style: open or hide the stop; route
  (Follow current quests / Optimal with professions / Optimal without professions); order;
  Unhide all stops.
- Minimap: a dot in the route colour for your current stop (at the edge when it's further).
- Nameplates: the NPC your current stop is about (vendor, trainer, quest giver, turn-in) gets a
  circle mark.
- Map pins and route lines sit above the map's own art (lake, towns).

## 0.26.0
- Map: a square Flow button above the game's quest log button opens and closes the route list.
  The quest log and Flow's list share the slot: one or the other, or neither.
- Map: a line from you to your first stop, and small chevrons crawling along the route to show
  which way it runs (and when a leg goes out and back). The stop you hover (on the map or in the
  list) is drawn bigger, in the hover colour with a white ring, on top of everything.
- Map list: blocked and hidden stops always get rows (up to half the list), so a full route no
  longer pushes them out of sight. Rows show a tooltip with the stop's details.
- Most XP first (new default; "Most XP first" on the map list, `/flow nav xp on|off`): still the
  shortest path, but quest stops are weighed by XP and level. Quests 3+ levels above you wait;
  more XP is worth a longer walk; quests about to go grey come a little sooner. Quest tooltips
  show XP (real from your log where the game gives it, else an estimate) and a note.
- Splash: 0.618 s.
- Flow Tracker hangs from its top-left corner, so collapsing folds it up into the header.

## 0.25.0
- Blocked stops are shown, not hidden: a lock (or coin) and the reason, e.g. "needs 1s (you have
  40c)", "needs Mining", "needs a Blacksmith Hammer". In the map route list, the Flow Tracker
  (header counts them) and `/flow nav why`. They join the route by themselves once sorted.
- Profession skill planner. "Raise your Blacksmithing skill to 20" no longer sends you to the
  trainer: Flow works out what to make (most skill per material at your skill), what that
  needs minus what's in your bags, and how to get the rest (smelt ore you carry, mine the
  veins on this map, kill the mobs that drop it, buy it). Those become route stops mixed with
  your quests by distance, re-planned as your bags and skills change. Planned crafting
  professions behind your level get optional stops the same way.
- Data: Blacksmithing, Mining, First Aid, Cooking brackets and material sources (Guides.lua,
  from public levelling guides; approximate). Opening a profession window records your real
  recipes, colours and reagents, which win over the guide data.
- `/flow prof plan` explains the plan (also in diagnostics).

## 0.24.0
- Route colours back to green (your route) and yellow (a route you preview); your route turns blue
  while previewing and the stop under the mouse is red. "Colour-blind route colours" in
  /flow settings and /flow setup switches to orange / purple / sky blue.
- Splash is gone in about half a second.
- `/flow nav unhide` brings back every stop you hid; `/flow nav hidden` lists them.
- Stops that cost money you don't have (class training) are skipped and remembered. They
  come back on the route by themselves once you can pay, planned by distance like any other
  stop, so the trainer goes to the top when you're near it (e.g. after a hearth).
  `/flow nav why` lists what was skipped. If you can afford only some spells, the stop says so.

## 0.23.0
- Fixed: the vendor drawer didn't appear (it checked the vendor window before the game showed it).
- Auto-sell junk when you open a vendor, no confirmation (on by default; /flow setup).
- First-run setup now opens 30 seconds after login, well after the splash.
- Fixed: a shield could show as a DPS upgrade with a lower score ("better in every stat" compared
  it with a two-hander). That rule now only compares like with like, and Retribution never treats
  shields or off-hands as DPS upgrades.
- Armor counts more for DPS and Heal while levelling.
- Fixed: Kobold Candles and Gold Dust Exchange were marked [Elite]; an objective is elite only if
  every mob that drops the item is elite.
- `/flow gear why` (and the diagnostics) show each bag item's stats, scores and comparisons.

## 0.22.3
- Removed the Questie button from the Flow Tracker header; the two trackers still work as an
  accordion through their own headers. Splash fades out in 300 ms.

## 0.22.2
- Load splash: the two gold bars count down how long it stays (top empties left to right, bottom
  right to left); when they're empty the splash is gone.

## 0.22.1
- Map: thin, unbroken route lines through small round points; your route is orange (like the
  arrow), a previewed route purple. Each point shows its stop-type icon.
- New HUD-style arrow: a glowing line-drawn chevron with a ring that marks the direction.

## 0.22.0
- Stops are colour-coded by type, each with an icon too: accept (yellow !), turn in (yellow ?),
  daily (blue), kill (red skull), collect (orange diamond), use (tan), talk (green), profession
  trainer (purple), class trainer (teal), merchant (gold), hearthstone (white), skill-up (green),
  waypoint and party (sky blue). The stop the arrow points at has an orange number.
- Flow Tracker on screen, working as an accordion with Questie's tracker (blue Questie button).
- Map: the Flow route header sits just above the quest log; open it covers the quest log, rolled up
  the quest log is back.
- Merchant stop when there is enough to sell (or bags nearly full) and a merchant is on the way.
- Profession picker: offered in the advice list from level 3, `/flow professions`, setup row.
- "Accept" instead of "Pick up".
- Fixed: hovering checkpoints no longer re-plans every time (previews are cached).
- Fixed: professions are read through the newer API, so learned ones clear their trainer stops.

## 0.21.0
- Route planner: Flow checks quest availability itself (earlier quests in the chain done, race,
  class, level). It no longer sends you to pick up quests you can't take yet.
- Picks up the quests in the hub you're in before heading out (within ~250 yd), and never plans
  more pickups than your quest log has room for.
- Elite objectives are marked [Elite] and planned later.
- Hearthstone stop recognises the inn name as well as the town.
- `/flow nav why` (and the saved diagnostics) list the full planned route.

## 0.20.0
- Hearthstone: no more pop-up. While levelling, the route gets a "Set hearthstone" stop at the
  local inn when yours is set elsewhere (`/flow hearth off` to stop).
- Hide any stop: right-click it on the map or in the route list. "Show hidden stops" lists them
  greyed out; click one to bring it back.
- Setup table: tick boxes show each setting's current state; Apply turns things on or off to
  match. Quick picks: All, None, Flow suggests, WoW default, Reset. The Set button has its own column.

## 0.19.1
- Spec icons (Retribution, Holy, Protection) replace DPS / Heal / Tank words, dots and letters in
  tooltips, bag icons and quest reward badges.
- Fixed: an item at least as good in every stat (e.g. a belt with only more armor) is now an upgrade
  for every role; armor also weighs more for DPS and Heal.

## 0.19.0
- Vendor drawer: "Sell all junk" (every grey item, on by default) plus up to 12 proposed items with
  their own Sell buttons; Sell All sells junk first so the proposed ones stay in the buyback tab;
  "Sold this visit" with Buy back; buttons grey out and the drawer folds away when done.
- Hearthstone reminder when you rest at an inn that isn't your home (once per inn; stronger when
  most of your route is in that zone). `/flow hearth on|off`.
- Nicer "Flow route" bar on the map panel.

## 0.18.0
- First-run setup table (`/flow setup`): auto loot, nameplates, instant quest text, auto-placing new
  spells, max zoom, chat timestamps, combat log file, cast key, Questie. Tick and Apply.
- Key binding mode (`/flow bind`): hover a button and press a key; changes are listed and only
  saved on Save. Ctrl+Z undo, Esc cancel (asks first with more than 3 changes; Esc again returns).
- Auto-placed spells: Flow says when the game puts a new spell on your bars and marks those bars
  (hover the book icon); `/flow autoplace` lists them.

## 0.17.6
- Diagnostics Claude can read from disk: Flow logs its errors and takes a snapshot of its checks on
  every `/reload` and logout (saved with Flow's data). `/flow dump` captures one on demand;
  `tools\read-diag.ps1` prints it.

## 0.17.5
- Profession and class trainers are found by NPC ID (with a name check) as well as by name, and
  Questie zones fall back to matching the game's own map names, so trainer stops show up.
- "Include professions" on the map panel (and `/flow nav professions on|off`).
- `/flow nav why`: what the route is made of and which places Flow couldn't find.

## 0.17.4
- Seal of Righteousness is suggested again a few seconds before it runs out (Forever's Judgement no
  longer uses it up), and Blessing of Might when it has under 30s left out of combat.
- `/flow rot guide`: your rotation in plain words, using the spells you have.

## 0.17.3
- Map route panel: "Click a stop to follow that route" hint, and a choice between **Follow current
  quests** (only quests in your log) and **Follow optimal path** (also pickups, trainers, skill-ups).
  Also `/flow nav quests|optimal`.

## 0.17.2
- The advice button is now a round minimap-style spyglass with an orange count bubble, and it pulses
  briefly when something important appears.

## 0.17.1
- The map route list no longer covers the map: it takes over the quest log area (or sits just
  right of the map) as a routed quest list, with an orange "Hide / Show Flow route" bar to roll
  it up and get the game's own map and quest log back.

## 0.17.0
- Joining a group asks automatically: follow the party route or keep yours. Party and personal
  routes are separate; switch any time with the toggle under the arrow.
- Forming a group as leader makes a party route by itself: quests members share come first
  (members exchange quest lists), otherwise your current route.

## 0.16.0
- Name: Flow (unfettered).
- Shared party routes: `/flow party share`; party members join with one click and anyone can
  edit (choose stops, add waypoints, reach stops). The latest edit wins for everyone; nobody owns it.

## 0.15.1
- Max camera zoom on by default; untick it in `/flow settings` (or `/flow zoom off`) for the game default.

## 0.15.0
- Fixed: the cast key did nothing on some clients. `/flow key test` shows what your key does.
- Route adds a class-trainer stop by itself when you level into new spells.
- Trip plan is colour-coded (orange = next stop, blue = quest pickups, sky blue = your waypoint)
  and listed beside the world map; hover a row to preview, click to choose.
- README banner.

## 0.14.0
- Choose your route: click a place in the advice list or a checkpoint on the world map. Picking a
  quest pickup (`!N`) routes you through all the pickups first.
- World map route with numbered checkpoints and quest levels; hover to preview another route.
  Colour-blind safe colours.
- Your own waypoint: Ctrl- or Alt-click the map, or `/flow way`.

## 0.13.0
- Keep icons in bags: a quest "!" for items your quests need, and profession icons for crafting
  materials. Tooltips explain every decision.

## 0.12.0
- Bag icons (equip, sell, AH, DE). The vendor panel sells 12 at a time with one-click buy back
  and learns what not to sell.

## 0.11.0
- Cast button and key, with conflict-aware key binding in a new settings window.

## 0.10.0
- Whole-trip route planner, stance-bar auras, chat timestamps.

## 0.9.0 and earlier
- Rotation helper, smart self-heals, fight profiler, combat log reports, advisor, gear scores
  per role and gear sets, quest markers, missed quests, navigation arrow with learned trails,
  load splash, help.
