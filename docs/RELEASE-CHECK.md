# Release check: what to try in game before the next release

The last release on GitHub and CurseForge is **26.53.169** (31 December 2026); what changed in it is in
[RELEASE-NOTES.md](RELEASE-NOTES.md). This list goes back further, to 0.35.746: a box stays until somebody has
tried it in the game, released or not (versions are YY.WW.patch from 26.51.1, which followed 0.35.1053). Parts 00 to 0z are the latest landings, newest first. It is cut down to
what one person can do in an evening: the risky things first (the secure buttons, the route's
rules, saved data), then each new view once, then small fixes in groups. Every entry the
changelog marks "not checked in game yet" is here, marked **(unchecked)**.

Each box says what to do, then what you should see. Tick it, or write what you saw instead.
A thing that fails: `/flow feedback` (or note the box number), then `/reload` so the diagnostics
hold it, and open an issue ([the forms](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose)) with what
`/flow feedback` made. The full index of features, with versions, is [FEATURES.md](FEATURES.md); the summary for
players is [RELEASE-NOTES.md](RELEASE-NOTES.md).

**It needs:** a druid (forms) at a level with quests in the log, a second class if you have one
for part 9, a dungeon at your level for part 5, a vendor, a bank, an auction house and a flight
master. Parts 1 to 4 are the ones that must pass.

## 0. Before you start (5 minutes)

- [ ] 1. `/reload`, then `/reload` again, then outside the game:
  `powershell -ExecutionPolicy Bypass -File tools\read-diag.ps1`. **See:** this version was tested whole
  (`/flow test` first: a reload runs only a part) with 0 failed; "Blocked actions" is empty; "--- problems" has nothing new;
  "--- broken promises" has no theme that grew.
- [ ] 2. `/console scriptErrors 1` and leave it on for the evening. **See:** no error window
  naming a Flow file, all evening.
- [ ] 3. `/flow help`. **See:** topics by title, ending with "More commands"; no error.

## 00. Landed last (0.35.1041 to 26.53.317; unchecked)

- [ ] (26.53.317) Flow HUD, Unit frames, You. **See:** Width and Height: four sizes and Own; a size of yours that's none of the four is lit as Own with its number in a box, and no frame has changed size. Over the sample at the right "Whole frame ... x ..., bars ... wide, health ... high". **(unchecked)**
- [ ] (26.53.317) Click Own at Width, type 200, Enter. Type 999, Tab. Type 50, Escape. Click 120. **See:** 200 at once; 400 with "400 is the most" under it; 400 again; 120 lit and the box gone. Numbers typed never move you in the game. **(unchecked)**
- [ ] (26.53.317) Flow Edit Mode: drag the small corner at the lower right of your target's frame, then near the edge of another frame, and let go. **See:** the frame follows the mouse, its upper left corner stays, the words say "... wide, ... high" and "in line with ..."; the page has the number as Own. Drag a party frame's corner: all of them change, and stay locked. Pull a mob while you drag: no blocked action. **(unchecked)**
- [ ] (26.53.317) Target, Debuffs Above, "In a row" All, "Full of buffs and debuffs" ticked, in Flow Edit Mode. Drag the frame to the right edge of the screen, then to the left. **See:** one row past the frame's end; near the right edge it runs to the left; never off the screen. Then with its target's frame locked beside it, debuffs above on that one too: no icon over it. Debuffs Right, "How high" All: one column. **(unchecked)**
- [ ] (26.53.317) The same in a fight with real buffs and debuffs, near the right edge. **See:** the game's icons stand as the samples did, the first at the frame's end, growing the same way. **(unchecked)**
- [ ] (26.53.317) Flow HUD, Cast bar: Width, Own, 275. Right-click the bar. **See:** 275 wide; the menu says "Own: 275", and a click on it opens the page. **(unchecked)**
- [ ] (26.53.315) Hurt and low on mana after a fight, food and a drink in your bags: press the Rest button's key. **See:** the food is eaten and the key shows the drink within half a second. Press again: you eat and drink, and the key shows neither. Once more, the drink first. **See:** then the food. Once with full mana. **See:** no drink. **(unchecked)**
- [ ] (26.53.315) Right after eating like that, `/reload` and read "rest after a fight" in the diagnostics. **See:** "the game's list says" eating, with the name of the buff. **(unchecked)**
- [ ] (26.53.315) Let Thorns run out (or cancel it) with Buffs on button 4. **See:** Thorns on the key, its own small icon faint. Hold that modifier: its picture is back and the press casts it. Point at the faint one: it says which button has it. After the cast its picture is back. **(unchecked)**
- [ ] (26.53.315) Out of your forms, target a mob, then fight it, then change to Cat, Bear and Travel Form. **See:** no spell with a full picture on two of Flow's buttons' presses at any time, and nothing in button 1's corner that another button has. **(unchecked)**
- [ ] (26.53.315) Target a friendly player who is hurt and press Alt with the Heal button's key, then another heal press. **See:** both heal them, not you. The same with a cure. **(unchecked)**
- [ ] (26.53.315) Flow HUD, Buttons, Key rules: point at "The game's self-cast key: hold". **See:** it says it's for the game's action bars, not Flow's buttons. **(unchecked)**
- [ ] (26.53.315) Heal with a key, with click casting on a unit frame and from the game's bar, `/reload`, read "what the buttons are used for". **See:** each counted in its own place. In "stops", the game's text of Pounce. **(unchecked)**
- [ ] (26.53.314) Auto on, dungeons of yours ticked: open the Flow menu, Dungeons. **See:** "Let Auto manage dungeons" at the top, not ticked, and your ticks as before. Tick it. **See:** the menu stays, every dungeon is grey but one, which says "in mind"; your runs are off the route, and the folded Dungeons row says "Auto". `/reload`. **See:** the same. **(unchecked)**
- [ ] (26.53.314) Go on in your zone. **See:** a giver there with a quest for that dungeon is a step, with "(for <dungeon>)"; none in another zone, and no trip to a city for one. In Flow Quest Log its others say they are for the dungeon Auto has in mind. `/flow diag` after a `/reload`, under "auto": which dungeon, why, and what was taken for it. **(unchecked)**
- [ ] (26.53.314) When a dungeon is worth going to, outside and out of a fight. **See:** one line under the Flow Tracker with "Take me there" and "Not now", nothing in chat, and no gold key while it's up; pointing at it shows the key's tooltip without its clicks. It doesn't hide the tracker's title or the line over it. **(unchecked)**
- [ ] (26.53.314) "Not now". **See:** the line is gone and no other comes at this level; the dungeon's row says "not now, until level N". Right-click that row. **See:** the words are gone, and it may ask again. **(unchecked)**
- [ ] (26.53.314) "Take me there". **See:** the run's quests, then its entrance come before everything else; the title says "Auto: <dungeon> first, then <zone>"; the arrow keeps to it through a `/reload` and a flight. Do the run and come out. **See:** "Auto: <dungeon> is done. Back to <zone>." in chat once, and the zone's steps again. Once more with "Skip <dungeon>" in Auto's menu before you go in. **(unchecked)**
- [ ] (26.53.314) Click a grey dungeon in the menu. **See:** it's ticked and on your route, the top tick is off, no row is grey, Auto is still on. Turn Auto off. **See:** the Dungeons menu as it always was, with your ticks. **(unchecked)**

- [ ] (26.53.313) A druid in Cat Form, buttons 1 and 2 on Fight, no press of your own. `/reload`. **See:** button 1: Shift Rake, Alt Faerie Fire, Ctrl Dash, Ctrl + Shift Feral Charge (Cat); button 2: Shift Rip, Alt Shred, Ctrl Cower, Ctrl + Shift War Stomp; the small icons still Shift, Ctrl, Alt, Ctrl + Shift in that order. `/reload` again, and again after a fight. **See:** the same, never back. **(unchecked)**
- [ ] (26.53.313) Target a mob as a cat. Press Alt with button 1's key, then Ctrl. **See:** Faerie Fire on the mob, then Dash. Open from Prowl: only the key is another (Ravage). Change to Bear Form in the fight. **See:** Alt Moonfire or a debuff, Ctrl Challenging Roar (button 1); button 2's Alt Bash, Ctrl Feral Charge; back as a cat, the cat's again. **(unchecked)**
- [ ] (26.53.313) Flow Buttons, Cat Form in a fight: click button 1's Ctrl and choose Faerie Fire. **See:** it's on Ctrl, Dash on Alt, and both stay so over a fight and a `/reload`. "Flow's default" on both gives the new way back. A button with Heal, Cures, Buffs or Rest and no Fight has the presses it had. **(unchecked)**

- [ ] (26.53.316) With "Made clean (roads)" ticked and its roads made, open the world map in the Barrens, zoom out to Kalimdor, and back in. **See:** the roads come up within a second and nothing stutters. Then `/flow perf`. **See:** "world map (walked paths)" names its parts ("the roads' lines", "lines" ...), none of them long. **(unchecked)**
- [ ] (26.53.312) In a zone you've walked a lot, open the world map, right-click its Flow button and tick "Paths you've walked", then "Made clean (roads)". **See:** your paths stay; the row says "working, N%" and counts up while the menu is open; within a few minutes the paths turn into fewer, smoother roads by themselves. No stutter while it works. Afterwards `/flow paths` (and "--- paths" in the diagnostics) says when it was made, from how many trails, and how long it took. **(unchecked)**
- [ ] (26.53.312) With it ticked open the map of a zone on the other continent. **See:** your walked paths, and roads in their place a few minutes later; never an empty map. **(unchecked)**
- [ ] (26.53.312) Open the Flow menu, Map, and beside it the menu of the world map's Flow button (right-click). **See:** the same ticks in the same order and words from "Show Flow on the map" down; none twice. Untick "Quest areas" in one: it's off in the other, and the areas leave the map. **(unchecked)**

- [ ] (26.53.311) Type each: `/flow test threat bar`, `/flow test frames: the full look`, `/flow test nameplates: numbers`, `/flow test buttons: docked`, then `/reload`. **See:** 0 failed each time, at your usual UI scale and once at another. **(unchecked)**

- [ ] (26.53.310) With Auto on and no zone ticked open the Flow menu, Zones. **See:** one row at the top, "Let Auto manage zones", ticked; the zones grey without a tick, only the one you're on gold with its arrow. Point at a grey one. **See:** its tip ends with what a click does. Click it. **See:** the menu stays, that zone is ticked, the top tick is off, the rows are in their usual colours. **(unchecked)**
- [ ] (26.53.310) Tick a second zone, tick "Let Auto manage zones", close the menu, open it again. **See:** grey and no ticks, and the arrow's step is the same. Take the tick off. **See:** your two ticks are back. Untick both. **See:** "Tick a zone (<zone> goes on until you do)" in gold; the route isn't empty. Close the menu and open it a few seconds later. **See:** the top tick is on again. **(unchecked)**
- [ ] (26.53.310) `/reload` with zones ticked in Auto, and once with none. **See:** the top tick and yours as before. Finish or skip your last ticked zone. **See:** the top tick is on. "Every zone, by continent" and "Current zone only". **See:** the first is dimmed the same way; the second takes the top tick off, with that one zone ticked. **(unchecked)**
- [ ] (26.53.310) "Turn Auto off", at the end of Zones. **See:** the menu stays, the top row is "Auto: Flow plans your route", unticked, your own zones are ticked, nothing is dimmed; its tip says in a line how Auto differs from Shortest. Click it. **See:** Auto is on, "Let Auto manage zones" in its place. In Order and the Flow Router Auto switches as before. **(unchecked)**

- [ ] (26.53.309) The self-tests that failed on 26.53.304. Type each: `/flow test for now`, `/flow test cast b`, `/flow test roll window`, then `/reload`. **See:** 0 failed each time, and Flow Cast Bar, Flow Crafting Bar and the roll window where you had put them, at your size. Once more with Flow Drop for Now open (`/flow fornow`): it's still open after it, with your own quests and ticks. **(unchecked)**

- [ ] (26.53.308) Point at the gold key above the Flow Tracker, outside a dungeon and with no custom route. **See:** the dungeon and its levels big and gold, why it's there, then the clicks, the time and its quests, with a thin line between the parts; about fourteen lines. Hold Ctrl. **See:** every quest with its level in color and who gives it, and "Not for you"; let go: short again. **(unchecked)**
- [ ] (26.53.308) Click the key. **See:** the tooltip changes at once to "On the route" and "Click: take this run off my route", and the run's steps are on your route. Click again: off. Ctrl + click: Flow Dungeon Map at that dungeon. Right-click: the list of dungeons. **(unchecked)**
- [ ] (26.53.308) Tick "Dungeons button on the minimap" (the Flow button on the world map, right-click, Minimap) and do the same on it. **See:** the same words and the same clicks; dragging it with the move key still works and puts nothing on your route. Go into a dungeon and point at it. **See:** the dungeon you're in, and a click opens its map. **(unchecked)**
- [ ] (26.53.308) At a level with no run worth doing (the key isn't there), point at the minimap's Dungeons button. **See:** "No run worth doing now" and why; a click opens Flow Dungeon Map. **(unchecked)**

- [ ] (26.53.306) Auto on, the Flow menu, Route, Low-level quests unticked. Talk to somebody in the zone Auto is working who has a quest 5 or more levels under you (Innkeeper Fizzgrimble in Gadgetzan, Overseas Delivery, at 44). **See:** it isn't taken, and the line over Flow's bar says "it's low-level for you, and Low-level quests is off". Click the line. **See:** the tick is on, and Flow takes the quest. **(unchecked)**
- [ ] (26.53.306) With the tick on, look at the Flow Router and at Auto's line. **See:** the zone's low-level quests are steps, none in another zone; "N quests at your level and N low-level ones"; the zone stays the same. In Flow Quest Log the one you just took is never under "Worth dropping". The delivery's hand-in comes when your way goes past it. **(unchecked)**
- [ ] (26.53.306) With the tick on and 30 or more of 40 quests in your log, talk to somebody with a low-level quest. **See:** it's left to you, and the window says Flow leaves low-level quests to you until there's room; one at your level is still taken. **(unchecked)**
- [ ] (26.53.306) With Auto on, point at the ticks under Route in the Flow menu (Ctrl for the rest). **See:** Low-level quests, New quests, Trainers and Repair say what they do in Auto. Turn Auto off and open the menu again. **See:** the usual words. **(unchecked)**
- [ ] (26.53.305) A vendor with pages who sells what your route wants (a recipe). **See:** between the page buttons its name and price, "Recipe: Tender Wolf Steak 1.2g", nothing over the page buttons or their words. Point at it. **See:** beside the button, not in the corner of the screen, the recipe's own tooltip, then "This click buys 1 for ..." in gold and "For your Cooking." Hold Ctrl and let go. **See:** Flow's lines stay, with why it's wanted under Ctrl. `/reload`: "--- vendor buying" says where the tooltip was. **(unchecked)**
- [ ] (26.53.305) A vendor who sells two or three things your route wants. **See:** the tooltip names each with its price, "with the next click" at the second, and the total. Click once. **See:** only the first is bought; a second later the button and the tooltip under your mouse are for the next. Once with too little money: the first line says so. **(unchecked)**
- [ ] (26.53.304) Two or more steps to kill something near you. Click the eye on the Flow Tracker's title bar. **See:** it lights up, and so do the eyes of those steps; nothing in chat. Finish one, walk to the next place, skip one. **See:** a few seconds later its eye is out and the new ones are lit, and Flow Look's key targets the new mob. Your button comes up only where one is near or in sight. **(unchecked)**
- [ ] (26.53.304) Click one lit eye off. **See:** it stays off while you go on, and its tooltip says why; click it on again: lit. Then Ctrl + click another: only that one, the title bar's eye is out. Click the title bar's eye: all back. **(unchecked)**
- [ ] (26.53.304) `/flow look`, type a name of your own, Look, with Auto on. Right-click Flow Look, "What it looks for". **See:** your name with "(yours)", your steps' with "(Auto)"; a click on one of Auto's puts its eye out. In the window your name alone is in the box, Auto's are under it. Untick Auto: only yours is left. **(unchecked)**
- [ ] (26.53.304) With Auto on, fight where a step is done or comes up in the middle. **See:** no "blocked" message; the key has the new mob a second or two after the fight. Then a dungeon: Auto's names are gone in there, and your key does what it always did; outside they're back. `/reload`: as it was. "--- look" in the diagnostics names each, "Auto's" or "yours", and the last changes. **(unchecked)**

- [ ] (26.53.303) Make eight or more of something, and once thirty. **See:** at the bar's right end "24s left" ("1m 30s left"), going down evenly, the same between two, never up; the name and "3/8" whole beside it. One alone: "2.1s", no word. Then `/reload` and read "--- cast bar": "last batch" says how many, how long one took, and "time left on Flow Cast Bar: first ..., last ...". **(unchecked)**
- [ ] (26.53.303) The same in a dungeon. **See:** the time from the first one on; "--- cast bar" says by whose word ("what its spell says", or "by Flow's clock": then it came with the second). **(unchecked)**
- [ ] (26.53.303) `/flow hud castbar`: size 160 wide, 32 high, then your own again. **See:** in the sample of three, "6s left" and "0/3" whole, only the name cut. Untick "Whole batch": the second bar says "6s left", the first "1.9s". **(unchecked)**

- [ ] (26.53.302) As a cat, point at the small icon of Shift beside the button that has Rip there. **See:** the game's own tooltip for Rip (rank, energy, each combo point, "Flow: keeps you in Cat Form"), a thin rule, "Shift + " and your key, why, "Hold Ctrl for details". Hold Ctrl without moving the mouse. **See:** "Click: cast it." and how the press is found in a fight, in place of the hint; let go, and it's short again. **(unchecked)**
- [ ] (26.53.302) The same in a fight, on a small icon of each button, one with a potion or bandage and an empty one. **See:** the same order everywhere, the item's own tooltip for the item, no line twice, the empty one as before; a click still casts, no "blocked" message, and "Blocked actions" empty after a `/reload`. **(unchecked)**
- [ ] (26.53.302) `/flow hud buttons`, and point at a press. **See:** the spell's own tooltip, then whose choice it is and what a click does. **(unchecked)**

- [ ] (26.53.301) With Flow Cast Bar on, start a cast and jump; then a channel, and jump; once in a fight too. **See:** "Interrupted" on Flow's bar, and nothing of the game's: no bar, no shake, no flash. Then `/reload` and read "--- cast bar": "animation(s) of its own kept at 0, tried to show it N time(s), last HoldFadeOutAnim", N as often as you jumped. N above 0 with nothing seen is the proof; "0 animation(s)", or none named, means the cause was another. **(unchecked)**
- [ ] (26.53.301) `/flow castbar off` while you don't cast, then start a cast and jump. **See:** no bar until the cast; then the game's own, which shakes and fades away as it always did. On again in a fight, and off. **See:** no "blocked" message, and "Blocked actions" empty after a `/reload`. **(unchecked)**
- [ ] (26.53.301) Untick "Hide the game's XP and reputation bars", with Flow Top Bar's XP on, and tick it again. **See:** the game's XP bar is there, then gone. **(unchecked)**

- [ ] (26.53.300) `/flow hud nameplates`, and watch for twenty seconds. **See:** under Tanking and under Not tanking three lengths that grow smoothly, the top one longest; the third of each turns once (the words beside it say so), then they start again. No seam or jump in a band as it grows. **(unchecked)**
- [ ] (26.53.300) A dungeon as a cat, a pull of three or more. **See:** short gray bands at first, growing with the tank's threat and longer on the one the tank hits; your line inside each; the one with the most bare gray can take the most. Where your line reaches the end it turns on you. Are they still apart after half a minute, and on a boss? Say if all look full, or all look short. **(unchecked)**
- [ ] (26.53.300) The same as a bear. **See:** your green line is long on the one you hit and short on the others; Swipe moves them all; the gray in each is the closest of the others. One that gets away: red, as long as the threat of whoever has it. **(unchecked)**
- [ ] (26.53.300) After that, `/reload`, and "the scale" under "--- threat" in the diagnostics. **See:** "an empty part ends where it begins: yes" (known from the second fight on), no "one straight part", and how often the amount was hidden or nobody could say. **(unchecked)**

- [ ] (26.53.299) The character that died to a Boulderfist Shaman: `/reload`. **See:** Call to Arms is on the route again, in the Flow Tracker too, and its ogres have Flow's (o) beside the quest's sign. **(unchecked)**
- [ ] (26.53.299) Alone, die twice at the same step to an elite three levels below you or more. **See:** nothing changes after the first; after the second one chat line, "... waits until level ...: you died there twice to ...",
  with "Keep it on my route". Right-click the quest in Flow Quest Log: the same entry, and its reason in the list. Don't click it: go back and fight one of its mobs. **See:** within a second or two "... is on your route again".
  Once more with the click in chat. **(unchecked)**
- [ ] (26.53.299) In Auto, with such a quest waiting: open Auto's menu. **See:** "<zone>: 1 quest waits: too hard alone", the quest's name when you point at it, and the number in Auto's line doesn't count it. **(unchecked)**

- [ ] (26.53.298) In Auto, with the arrow's line (mouse on the arrow) saying "<zone> first", click the line. **See:** "Now: finishing <zone> (n quests)", "Next: <other zone>", and a Skip for each. Skip the first. **See:**
  one line in chat, and the route leaves for the other; "Bring back" undoes it. Skip the second. **See:** the first is still being finished, and chat names another zone to go to after it. **(unchecked)**

- [ ] (26.53.297) Right-click the arrow. **See:** pop-outs named Planner, Map, Show and Windows, in short words. Planner: "Open the planner..." first. Show: Edit mode, then Main, Buttons, Bars and frames,
  Minimap, Bags and windows, a line between, no row with "Flow"; tick and untick Tracker, Top bar, Buffs and Meters: each comes and goes at once and the menu stays. More...: the seldom used ones. Windows: no tick
  anywhere. Point at a few rows. **See:** a short tip, more with Ctrl. **(unchecked)**
- [ ] (26.53.297) In Auto, look at the arrow without touching it. **See:** no "(click: change)" line. Move the mouse onto the arrow, then slowly down onto the line that comes up, and click it. **See:** it stays until
  you're on it, nothing else moves, the arrow's tooltip doesn't lie on it, and Auto's menu opens. Again with the arrow near the bottom of the screen and near a side. The same with Shortest path. Then "Only this quest",
  professions mode and a custom route: the line is there all the time. **(unchecked)**
- [ ] (26.53.297) Auto's menu. **See:** "Now: <zone> (Auto's pick)", "Skip <zone>" with "next: <zone>" in grey within a second or so. Click it. **See:** one line in chat with that same zone, and the route goes there;
  the menu now has "Bring back <zone>", which undoes it. **(unchecked)**
- [ ] (26.53.296) Flow Look's key on button 4, your buffs on, and a step to kill something far away. **See:** button 4 is gone; its key still works. Walk there: it comes up about 150 yards from the first of them, and stays while you go to and fro there. Hold Ctrl over it: "... is ... yd away". Walk off: gone at about 200 yards. **(unchecked)**
- [ ] (26.53.296) `/flow look` and a name no step has. **See:** the button stays up wherever you are. **(unchecked)**
- [ ] (26.53.296) Take two of your buffs off and run in Travel Form (or Ghost Wolf). **See:** the first is on the key with Buffs, the second on a small icon beside it; neither comes and goes as you stop and start. The tip says "takes you out of Travel Form". Press: it's cast, then the next, then "Back into Travel Form". Food and elixirs stay away while you run. **(unchecked)**
- [ ] (26.53.296) The same on a mount: does the press cast the buff and take you off? If the game refuses, `/reload`: "presses with a buff" in the diagnostics has "from your mount" and what it said. **(unchecked)**
- [ ] (26.53.295) With Flow Cast Bar on, make three or more bandages, then one alone, then an enchantment if you have one. **See:** the bandage as its icon the whole time, between two as well; the game's own for the enchantment. "Heavy Silk Bandage 3/7" stands whole, with the time at the right. **(unchecked)**
- [ ] (26.53.294) With no route (Flow Tracker empty, or right after clearing it) `/flow edit`. **See:** the arrow, pointing up and to the right, with "A made-up step" and "120 yd"; drag it, Ctrl + wheel. Done: it's gone. With a route: your own step, as always. Nothing of the made-up one in the Flow Tracker or on the map. **(unchecked)**
- [ ] (26.53.294) In a dungeon, `/flow edit`. **See:** Flow's panel in the arrow's place, and no arrow. With "In a dungeon, a panel in the arrow's place" unticked: the made-up arrow. **(unchecked)**
- [ ] (26.53.294) `/flow look off`, then `/flow edit`. **See:** a picture of Flow Look's button under the arrow. A click on it opens its page and targets nothing. Drag it, Done, `/flow look` with a name: the button is where you put it. Click the picture again, "Back to its first place": under the arrow. **(unchecked)**
- [ ] (26.53.294) In Flow Edit Mode when a fight starts, drag Flow Look's picture. **See:** no "blocked" message, in the fight or after; the button is there after it. **(unchecked)**
- [ ] (26.53.294) Drag Flow Cooldowns away, or lock it to a frame, then `/flow hud cooldowns`, "Back to its first place" at the upper right. **See:** right of button 1 again, its size kept, and what hangs from it beside it. **(unchecked)**
- [ ] (26.53.294) Right-click the arrow, Party, alone. **See:** only "Ask about a party's route", ticked. Untick it and join somebody who has Flow: no card. Party has the joining still. Tick it, and the next time somebody shares a route the card is there; a right-click on it has the same tick. **(unchecked)**
- [ ] (26.53.293) `/flow edit`. **See:** strips named Flow Spells, Flow's zone note, Flow Dungeon Reminder, Party route, Join a party route, Profession reminder (Flow Boss Drops only when ticked), and Flow Meters though you're alone. Drag Profession reminder, Done, `/flow prof remind`: the card is there. Right-click the strip, "Back to its first place": it goes back. **(unchecked)**
- [ ] (26.53.293) In Flow Edit Mode drag the Flow Tracker by its handle, Done, `/reload`. **See:** it's where you left it. Click it in Flow Edit Mode, "Back to its first place": under Questie's tracker, or at the right. **(unchecked)**
- [ ] (26.53.292) `/flow hud castbar`. **See:** a tab "Cast bar" between Buffs and Unit frames; in the box a spell with its blue end and the next spell's icon at its end, then "Charred Wolf Meat 0/3" to 3/3 in the same bar, again and again, smooth. Untick each tick and pick a width and a height: the sample goes by it at once, and so does your real bar at the next cast. **(unchecked)**
- [ ] (26.53.292) There, untick "Whole batch". **See:** a second bar under the sample while it makes things; "Flow Crafting Bar" can be unticked now and takes it away. **(unchecked)**
- [ ] (26.53.292) "Move them" at the lower right, then click Flow Cast Bar's handle, a unit frame's, and Flow Cast Bar's again. **See:** the tab goes along. On Unit frames, You, "Cast bar" has only In the frame, Below it, On its own and Off. **(unchecked)**
- [ ] (26.53.291) With Auto on and steps to do in two zones, use your hearthstone by yourself, without the arrow asking, into the other zone. **See:** within a few seconds the route is that zone's steps, not a flight or a bank for the zone you left. In the log a line "carried: to ..., by your own choice". **(unchecked)**
- [ ] (26.53.291) With a quest's thing in your bank and "Take ... out of your bank", or the flight to it, first on the route, `/reload`. **See:** the same step at the same bank after it, and under "logout and login" in the diagnostics "kept first". **(unchecked)**
- [ ] (26.53.291) With your hearthstone ready, put a step far away on the same continent first, then walk on. **See:** the hearthstone in the arrow's place as before when it's clearly quicker, perhaps a moment later. After an hour `/reload`: under "--- problems" no new "arrow + minimap ... travel icon"; the row "arrow: the walk your hearthstone is weighed against" has the work, a few ms at a time. **(unchecked)**
- [ ] (26.53.290) With Flow Cast Bar on, make five or more of something. **See:** one bar: "Charred Wolf Meat 0/5", the time left for all five at the right, the bar filling for each, and a thin light line along its foot that runs evenly from the first to the last. No second bar, no blue end. Between two it stays up, full and quiet, no blink. After the last it goes within a second. **(unchecked)**
- [ ] (26.53.290) Make five and move after two. **See:** "Stopped at 2/5" in grey for a moment, then no bar. The same with Escape in the middle of one. **(unchecked)**
- [ ] (26.53.290) Make ten where something will attack you, outdoors, and once in a dungeon if you can. **See:** "Stopped at n/10" as the fight starts, and no bar left up after it. **(unchecked)**
- [ ] (26.53.290) Make one alone, then cast a spell. **See:** an ordinary cast with its own seconds, no count; the spell has its blue end. **(unchecked)**
- [ ] (26.53.290) Right-click Flow Cast Bar in the middle of a batch and untick "Whole batch", then tick it; then `/flow castbar off` in the middle of one, and on. **See:** the batch goes on at the same count on Flow Crafting Bar under the cast bar, and comes back into the one bar. Under the game's cast bar too it's in the middle, icon and all, and doesn't change its width. **(unchecked)**
- [ ] (26.53.290) "Whole batch" unticked, `/flow edit`. **See:** a made-up Flow Crafting Bar under Flow Cast Bar with a handle: drag it, Ctrl + wheel on it, then right-click, "Back under the cast bar". With "Whole batch" ticked there's only Flow Cast Bar. **(unchecked)**
- [ ] (26.53.289) Your own unit frame with power's numbers on, at Height 12, 20, 26 and 32, and then while you cast. **See:** power's numbers and the cast's words with a little room over and under, nothing touching the bar's edge; your target's as large as yours at the same height. **(unchecked)**
- [ ] (26.53.287) As a druid out of any form, outdoors and not in a fight, target a caster with a mana bar (a Syndicate Conjuror or Magus), then a beast or a fighter. **See:** the key opens with Entangling Roots on the second only. **(unchecked)**
- [ ] (26.53.286) With Questie in and its nameplate icon on, go where there are mobs for the step you're on, and target one. **See,** on each: the sign of what to do with your count on the name's line at the right of the bars, the (o) right under it beside the health bar, their left edges in line; the same on the one you target, and nothing moves over as you do. No second sword or bag at the left: the level is close beside the bars. Show Claude a picture (`/si`, or ask it to look). **(unchecked)**
- [ ] (26.53.286) A mob for your step that has no count, and your target in a group, with your share of threat beside its bars. **See:** the (o) in the same place without a count; the percent behind the (o), not under it. **(unchecked)**
- [ ] (26.53.286) `/flow hud nameplates`, "Signs": tick "Questie's icon too". **See:** Questie's comes back at the left at once and the level makes way; untick it and it's gone. In Questie's own options nothing has changed. After half an hour `/reload`: under "--- nameplates" the line "Questie's icon" says how often it was out of sight, and "not there at all" should be few. **(unchecked)**
- [ ] (26.53.286) With "Use these nameplates" off, or Flow's quest signs off (`/flow quest off`). **See:** Questie's icon on the nameplates again, as without Flow. **(unchecked)**
- [ ] (26.53.285) `/flow hud`, Unit frames, Target: click through Height, 12 to 40, in Flow Edit Mode, with your own frame beside it. **See:** health's numbers stay the same size, in the middle of their bar, and the same as on your own frame; the picture is as high as the name and the bars together. **(unchecked)**
- [ ] (26.53.285) Target a mob without mana, then a player, at Height 12 and 20, and let one cast. **See:** the same size of letters on both, before, during and after the cast. Say if 12 is too tight while somebody casts. **(unchecked)**
- [ ] (26.53.285) Right-click your target's frame. **See:** "Edit Flow's frames" and no "Flow's nameplates...". **(unchecked)**
- [ ] (26.53.284) Flow Unit Frames on, Flow Cast Bar off, "Cast bar" of your own frame Off in `/flow hud`. In the game's Edit Mode lock the cast bar to your frame, then cast. **See:** the game's cast bar. Switch Flow Cast Bar on and cast, then off and cast. **See:** only Flow's, then the game's again. **(unchecked)**
- [ ] (26.53.283) With friends' nameplates on, put Thorns on a player of your group and wait. **See:** nothing at first; with a minute left an icon at the right of their bars that counts down, and in the same moment your Buffs key offers Thorns on them (out of a fight, outside a town). Cast it: the icon goes. Then `/flow hud nameplates`, "Your buffs on others": Always shows the game's icons at the right, Off none. An enemy's own buffs are still at the left. After a fight with buffed people around, `/reload`: in the diagnostics the line "friends read" under "--- nameplates" says how often the game hid them.
- [ ] (26.53.282) Look for a mob that isn't near, target another live enemy, prowl, and press Flow Look's key twice. **See:** nothing cast, still in stealth, the other one your target again after each press. Then `/reload` and read "--- look": "a target let go of stays so for the rest of the macro: yes" (or NO: then the safe lines stay, say so). **(unchecked)**
- [ ] (26.53.282) Another enemy targeted, the right one in reach. **See:** the key goes to the right one and tags it: with the second press at first, with one press once that line says yes. **(unchecked)**
- [ ] (26.53.282) In a fight with another mob, the key pressed a few times. **See:** never the tag spell on it. While that line says "not known yet" or NO it stays your target; with nobody targeted the key finds and tags the right one. **(unchecked)**
- [ ] (26.53.282) Tag one and keep pressing as it comes, with another of its name nearer. **See:** you stay on the one you tagged. **(unchecked)**
- [ ] (26.53.281) In a fight, as a druid in Cat Form, heal yourself with Shift + a click on your own unit frame, twice; move the mouse over a friend's frame and over other players. Then `/reload`. **See:** no "blocked" message, and nothing new under "Blocked actions". **(unchecked)**
- [ ] (26.53.280) Before the first `/reload` with this version take a picture of your unit frames, then `/reload`. **See:** every frame as large as it was and where it was, also those locked to another. In the diagnostics "widths, the bars' of the whole frame's" has each one's. **(unchecked)**
- [ ] (26.53.280) `/flow hud`, Unit frames, You: click through Height, in Flow Edit Mode so the frame on your screen shows it. Then the same for your target. **See:** the bars stay as wide and where they are; your picture grows to the left, your target's to the right; what's locked under them stays, what's locked at the picture's side makes room. **(unchecked)**
- [ ] (26.53.280) The same for your party with a picture, and for your target in a fight. **See:** each of the party still right under the one before, nothing off the screen; in the fight nothing changes until it ends, and no message about a blocked action. **(unchecked)**
- [ ] (26.53.278) Prowling, a mob you look for in reach of your tag spell: hold Ctrl. **See:** "(mark only)" on Flow Top Bar and Flow Look's button at once, gone as you let go; with nothing held "(breaks stealth)". Press Ctrl + the key. **See:** it's your target with the mark, you're still in stealth, nothing cast. Press again, and let Ctrl go very quickly once. **See:** the same, the mark stays. **(unchecked)**
- [ ] (26.53.278) The same with one out of reach, and with one whose nameplate isn't there yet. **See:** targeted and marked; if it only targets (another of its name had a mark), the next press marks. Then the key without Ctrl. **See:** it tags as before. **(unchecked)**
- [ ] (26.53.278) In town, friendly nameplates off: click the eye beside a step to hand in, buy or train, and press Flow Look's key near them, then again. **See:** targeted, a star over their head, nothing cast, still there after the second press; no "(breaks stealth)" in stealth. Do the step. **See:** the eye goes off by itself. **(unchecked)**
- [ ] (26.53.278) Ctrl + the key in a group, and in a fight. **See:** in a group the mark comes; in a fight it only targets. No "blocked" message. **(unchecked)**
- [ ] (26.53.278) `/flow look`: bind something of yours to Ctrl + the key in the game's key bindings, open the window again. **See:** it says what has it, and that press still does your thing. Then a Look key with Ctrl in it. **See:** the lines say Shift. After a `/reload` read "--- look": mark-only presses, and "a spell went with 0". **(unchecked)**
- [ ] (26.53.277) Words: Above, thin bars, the smallest Thin lines, Casting ticked. **See:** the cast's line is as high as the threat line. **(unchecked)**
- [ ] (26.53.276) `/flow hud nameplates`. **See:** three samples under Tanking and three under Not tanking: gray bands with a thinner coloured line through the middle, each with two or three words; gray to be seen over and under the line at every size under Thin lines and every choice of Words. **(unchecked)**
- [ ] (26.53.276) A dungeon as a cat, with a tank in the group. **See:** a gray band on each enemy the tank has; your line in it grows from the left, green, yellow as it gets near the end, red just before it turns on you; on you: a red line as long as it all is, the tank's gray behind it. Is a red line seen soon enough in a big pull? Say if not. **(unchecked)**
- [ ] (26.53.276) The same as a bear. **See:** a green line and the closest player's gray behind it; yellow when somebody is close. Let one go: a gray band, your line red with the rest of it dark red; Growl: green again. **(unchecked)**
- [ ] (26.53.276) In that fight go from cat to bear and back. **See:** every bar turns round at the change of form, not a second later. **(unchecked)**
- [ ] (26.53.276) After that, `/reload`, then "--- threat" and "--- problems" in the diagnostics. **See:** "the bars fill", each kind drawn, and no "threat bar" row. **(unchecked)**
- [ ] (26.53.275) Target a Syndicate Prowler, or any mob without mana, then a caster, and fight the caster until its mana is gone. **See:** the first has health alone and no "0/0" or "0%"; the caster has its bar with words, and an empty bar without words at the end. Then `/reload`: "power, as the game told it" names both with their class and kind of power (rage, mana), and what was hidden. **(unchecked)**
- [ ] (26.53.275) With "Focus's target" on, set a focus that fights somebody with a raid mark. **See:** Flow's frame for its target stays; no message about an error. **(unchecked)**
- [ ] (26.53.274) Look at nameplates you haven't targeted: a plain mob, an elite, a rare one, a player; one for your step, one with a raid mark, one that casts. **See:** the level right before the name on its line, one sign close under it beside the bars, the raid mark outward of it, the (o) at the other end (since 26.53.286), and no sign on a bar or on another sign.
- [ ] (26.53.272) Cast a spell of 1.5 s or longer with Flow Cast Bar on (a developer's install has it on; else `/flow castbar on`). **See:** Flow's bar where the game's was, the game's nowhere, also not for a moment as the cast ends; icon, name, seconds; a blue end with a fine line, over a quarter of a 1.5 s cast. **(unchecked)**
- [ ] (26.53.272) Press the next spell as the bar turns blue. **See:** its icon at the bar's right end, and it begins at once after the first, without a blink between. Press much earlier. **See:** the icon in grey for a moment, nothing cast. **(unchecked)**
- [ ] (26.53.272) Get hit while casting, then walk off in the middle of one. **See:** "+0.5" by the seconds and the bar set back; then "Interrupted" in grey for under a second. **(unchecked)**
- [ ] (26.53.272) Channel (Tranquility, Hurricane, a bandage), and fish. **See:** the bar empties; its blue end is at the left; fishing has none. **(unchecked)**
- [ ] (26.53.272) Cast in a dungeon, in a fight. **See:** the bar fills evenly with its seconds; the blue end is there; whether the bar turns blue depends on whether the game tells the times. Then `/reload` and read "--- cast bar": how many had hidden times, and whether the game refused a blue end. **(unchecked)**
- [ ] (26.53.272) Right-click the bar while it shows, and in Flow Edit Mode: untick and tick each, pick a width and a height, drag it, `/reload`. **See:** every change at once; its place and size kept. **(unchecked)**
- [ ] (26.53.272) Flow HUD, Unit frames, You: set "Cast bar" to In the frame, then On its own. **See:** in the frame: Flow Cast Bar is off, the game's bar is back at the next cast and your frame has its own; on its own: the other way round. **(unchecked)**
- [ ] (26.53.272) Turn Flow Cast Bar off in a fight and on again, and open the game's Edit Mode after. **See:** no "blocked" message, "Blocked actions" empty after a `/reload`. **(unchecked)**
- [ ] (26.53.271) On Auto with the map open, click a ^ in the Flow Router. **See:** in that moment Auto's tick goes, and the button reads "Edit custom route" with an orange tick before its words, whole, no other click needed; the bar under the Flow Tracker says "Custom route: ..." with "x back". Click "x back": Auto is ticked again, and the button reads "Build a custom route" with no tick. The same on Shortest. **(unchecked)**
- [ ] (26.53.271) "Add to my custom route" for a quest on a route of picked quests, then tick Auto. **See:** Auto ticked, the button "Edit custom route" without a tick. Click it: Flow Planner opens, Auto stays, and it says "Your custom route waits". Press "Use my custom route" there. **See:** the button has its tick and your quests lead. **(unchecked)**
- [ ] (26.53.270) Target a Voidwalker Minion or a beast, then a caster, in a fight and out of one; as a druid in Cat Form or a rogue, hit it once. **See:** the first has health alone, as high as health and power together, and no "0/0"; the caster has its bar; the frame is the same size for both; combo points stand right under health. In the diagnostics the line "power, as the game told it" names both kinds. **(unchecked)**
- [ ] (26.53.269) Words on "Above, thin bars" or "Health in its bar", and a fight with a caster; then Cast bar on "With words in it". **See:** a thin amber or grey line, the whole spell and its seconds where the name was, and the name again after it; then a higher bar with the spell in it, and the name staying.
- [ ] (26.53.268) Put a raid mark on a mob, walk up from far away without targeting it, then target another. **See:** the mark as solid on the nameplate as it was from afar, about as large, while the rest of that nameplate is faded; gone when you take it off.
- [ ] (26.53.268) Target a player of your side and one of the other, with Picture on Still, then Moving. **See:** the crest at the picture's lower left and the level at its lower right, both mostly outside the picture, and neither on the bars. The same on your target's frame.
- [ ] (26.53.266) `/flow test tooltip width`, then `/reload`. **See:** no failure in the diagnostics' "--- tests". Then point at a step with long lines and hold Ctrl: it gets clearly wider.
- [ ] (26.53.265) On Shortest open Flow Planner, then close it. **See:** nothing changed. Open it, move a stop. **See:** "Custom route" in orange over the list, the third of the three lit in the Flow Router, its colour on the arrow, and "Back to Shortest" in the window. Press that: the route, the colour and the lit order are what they were. Undo: your custom route again. **(unchecked)**
- [ ] (26.53.265) The same on Auto, with a skip for the change, then with a quest ticked in Find. **See:** "Back to Auto"; after it Auto is lit, the skipped step is back and the quest out again; while you were on the custom route Auto's zone and quests stayed on it. **(unchecked)**
- [ ] (26.53.265) With the window open and a change made, right-click a quest in Flow Quest Log that isn't on your route: "Add to my custom route". **See:** within a second or two its stop is in the list, scrolled to and lit for three seconds, under it "You added it", and it isn't first. Then the ^ on another step in the Flow Router, "Skip this step" on a third, and drop a quest. **See:** each in the window at once. **(unchecked)**
- [ ] (26.53.265) If you had quests added in Flow Planner before this version: `/reload`. **See:** they're still ticked on the left and on the route, which is a custom route now ("Shortest with ... added"). Hand the last of them in. **See:** "Back to Shortest." once. **(unchecked)**
- [ ] (26.53.265) Tick a dungeon in Flow Planner, then untick it in the Flow menu. **See:** it's out of both, and with nothing else changed you're back on your usual route. **(unchecked)**
- [ ] (26.53.264) Target an enemy, a neutral animal, one of your town, and players of both sides, one of them flagged for PvP. **See:** the name over the bars of your target's frame in the colour WoW gives it (red, yellow, green, blue), lighter; its level in a small bubble at the picture's lower corner next to the bars, clear of the numbers. `/flow hud`, Unit frames, All, "Name's colour": Class and White change the frames and the nameplates at once. **(unchecked)**
- [ ] (26.53.263, 26.53.288) A player of the other side who isn't flagged: answered, the game gives them no nameplate. Still to see: stand near one who is flagged for PvP, target them, then `/reload`. **See:** they have Flow's nameplate, and in the diagnostics, "--- nameplates", the players' nameplates counted by side have "a player of the other side, flagged for PvP, taken for foe".
- [ ] (26.53.262) `/flow test Buffs tab's sample`, then `/reload`. **See:** no failure in the diagnostics' "--- tests", and none again at later reloads.
- [ ] (26.53.261) In a party, with Flow's unit frames: watch somebody cast, a healer best. **See:** a thin cast bar with the spell's name comes in at the foot of their frame, health and power shrink for it, nothing moves; your own frame has one only if it had. `/flow hud`, Unit frames, Party, "Cast bar": "Below it" hangs it under the frame, and the next frame of the party keeps clear of it. **(unchecked)**
- [ ] (26.53.260) `/flow hud nameplates`, Words: Health in its bar. Then a fight with somebody who casts. **See:** the whole name over the bar, the numbers inside it, easy to read on the red; while it casts the spell in the name's place, its seconds at the end, and the name again after. Letters Small, Medium, Large: the bar grows with them. **(unchecked)**
- [ ] (26.53.260) Look at names: a mob that attacks on sight, a neutral one, then hit the neutral one; a guard; a player of your side, one of the other side flagged and one not. **See:** red, yellow, then red; green; the players in the colours the game itself gives them, readable on snow and at night. `/reload`: "names' colours" under "--- nameplates" in the diagnostics says what the game gave for each kind. **(unchecked)**
- [ ] (26.53.259) Open Flow Edit Mode next to an enemy and let it attack you, then end the fight with Edit Mode still open. **See:** no hitch at the fight's start; your frames show you and your target again at once; after it every frame stands again within a moment. In the diagnostics, "--- pauses" has no fight's start or end (PLAYER_REGEN) with UnitFrames.lua or Fade.lua over 10 ms. **(unchecked)**
- [ ] (26.53.258) Point at a step of a quest with several parts, in the Flow Router. **See:** its name, number and yards; what to do; one "Why it's here" line; the quest's other steps with yards and "step 7" or "after this one"; what the clicks do. Press Ctrl. **See:** the quest's list with "this step" on the one you point at, distances at the right edge, nothing said twice, and nowhere "next, not on your route". **(unchecked)**
- [ ] (26.53.258) With Grim Message in your log and Nimboya's Pike in the bank (or any quest whose given thing is in the bank): look at the Flow Router. **See:** no step "Get Nimboya's Laden Pike"; with no bank near your way, neither the skull nor the placing, each with why under what's off the route; once the pike is in your bags, the skull, then the placing, then the hand-in. **(unchecked)**
- [ ] (26.53.257) Point at a step in the Flow Router or on the map, then press Ctrl and let go, without moving the mouse. **See:** about 55 letters a line, then about 85, and back at once; never under the mouse, never off the screen, at the left and the right edge too. Then point at an item in your bags and at a mob: as wide as before. A short tooltip (a button of Flow's) is as small as its words. `/reload`, "--- tooltip width" in the diagnostics: what it got is what it asked for; "didn't take" says how often its lines had to go in twice. **(unchecked)**
- [ ] (26.53.256) Open the map on Auto, then on Shortest. **See:** the third of the three in the Flow Router is a button, "Build a custom route", whole and not over "Shortest"; no "Plan" beside the Route list. Click it: Flow Planner opens on the same steps, and the route, the arrow and the order lit stay as they are. **(unchecked)**
- [ ] (26.53.256) With a custom route on (click a ^). **See:** the button says "Edit custom route" with an orange tick before it (a line under it until 26.53.271), and the Flow menu's Order has the same words, once. **(unchecked)**
- [ ] (26.53.256) With the map open beside Flow Planner, run the mouse down its stops, open one and go over its steps, then over quests found in its box. **See:** each time only that stop's steps and areas on the map, no flicker between rows; the route is back when you leave, scroll away or close it. With the map closed the minimap's pin follows. **(unchecked)**
- [ ] (26.53.256) The same over the rows of Flow Quest Log and Flow Quest Line, and over points on the map with Flow Planner open. **See:** the quest's step on the map; the point's row lit in the Flow Router and Flow Planner. **(unchecked)**
- [ ] (26.53.255) Play a while with Flow's unit frames. **See:** no line in chat that something of the unit frames "had an error, so that's off". If there is one, the frames still stand, and the diagnostics' "fallen back to the game" names what went off. **(unchecked)**
- [ ] (26.53.251) `/flow hud`, Unit frames, Target: "Horde or Alliance" is ticked (since 26.53.255). Target players of both sides, then one of the town and an animal. **See:** a small crest of their side at the picture's lower corner away from the bars (without a picture: at the end of the name's line); nothing on the other two. **(unchecked)**
- [ ] (26.53.254) Right-click Flow Top Bar and tick Quests. **See:** the count, the same as your quest log's ("32/40"), amber from 10 free slots down. Take a quest and hand one in: it follows at once. `/reload`: it comes up with the right number, never 0 first. Point at it, then hold Ctrl.
- [ ] (26.53.254) Click it, and again. **See:** Flow Quest Log opens and closes. Shift-click, and again: WoW's own opens and closes. In a fight, Shift-click: a line in chat with your key. Then fight with the map open: no "blocked" message.
- [ ] (26.53.254) Ctrl-click the bags item three times. **See:** bags, "Bank" and a number, both, and a click still opens the bags each time. At a bank, put something in: the bank's number follows; its tooltip says how old it is once you've left. On a character that hasn't been at a bank: "Bank ?".
- [ ] (26.53.253) Target a mob for the step you're on, put a raid mark on it, take it off; then a player. **See,** on the nameplate and on your target's frame: the (o) at the picture's upper corner next to the bars (on the nameplate at the right of the bars since 26.53.286), the raid mark at the other, a player's crest at the lower one away from the bars, the level at the lower one next to them (on the frame it's by the name); nothing moves as one comes or goes. On the frame "3/10" at the end of the name's line. **(unchecked)**
- [ ] (26.53.253) Walk up to a mob that sneaks (Syndicate Prowlers) and target it before the fight. **See:** a health bar on it. If there's only its name: `/reload`, and "your last targets without a health bar" under "--- nameplates" in the diagnostics says whether the game gives it a nameplate at all. **(unchecked)**
- [ ] (26.53.253) Two enemies side by side, one of them counted by a quest. **See:** neither lies on the other's count, (o) or level. **(unchecked)**
- [ ] (26.53.252) `/flow hud nameplates`, "Bars": open the list and move the mouse slowly down it, then out of it, then press Escape. **See:** it opens upward, off the samples; each row shows its fill in green, all nine different; the samples change with each row, your real bars don't; away from it and after Escape the samples are as they were. **(unchecked)**
- [ ] (26.53.252) Click Soft edge, with your unit frames, Flow Buffs and Flow Meters on the screen, then fight something. **See:** all of them changed at the click, each in the colour it had: flat, with a shadow along both edges. Thin nameplates and the threat line are still clearly red, yellow or green on gray, not dark. **(unchecked)**
- [ ] (26.53.252) "Unit frames" there: Rounded; then "Nameplates": Lit edge, and back to "As the rest". The same three lines on the page Unit frames, All, where the list opens downward. `/reload`. **See:** each changes only its own, both pages say the same, and it's kept. In the game's Options, Flow, "On your screen", the one for all is a dropdown too. **(unchecked)**
- [ ] (26.53.252) The "bar style" lines of the diagnostics after that. **See:** Disc64 and FillSoft "loads", Disc64Gone "doesn't load" (if that one loads too, a missing picture can't be noticed), and no "bar style" under "--- problems". **(unchecked)**
- [ ] (26.53.250) Target somebody who casts, in a fight, with buffs under the target's frame. **See:** the frame stays exactly as high; health and power shrink in a blink and the cast bar stands under them, inside; half a second after the cast they grow again. Several short casts in a row don't make it twitch. The icons right under the frame never move, and there's no empty strip between. Cast yourself: the same on your own frame. No "blocked action". **(unchecked)**
- [ ] (26.53.250) Look where your unit frames stand after the first `/reload` with this version. **See:** about where they were, a little higher each (the cast bar's room is in them now), nothing shrunk. `/flow hud`, Unit frames, Target: two samples, one casting; "Cast bar" Inside, Under the frame, Off. **(unchecked)**
- [ ] (26.53.249) Fight five enemies or more, one after another and two at once. **See:** Flow's nameplates on every one of them, to the last. `/reload`, "--- nameplates" in the diagnostics: "on", slips 0, "room said" and "clicks said" both above 0, nothing "refused". "fallen back to the game" names no nameplate extra. **(unchecked)**
- [ ] (26.53.248) `/flow hud`, Cooldowns, "Move them": drag the row from the left half of your screen to the right half. **See:** "By its place (right)" becomes "By its place (left)" as it crosses, with Grow on By its place and with Up chosen too. Then Buffs, from the top half to the bottom half: "(down)" becomes "(up)". Right-click each bar. **See:** the same word in its menu.
- [ ] (26.53.247) With Flow Buffs on, long buffs on you, cast a heal over time on yourself a few times. **See:** it fades in at the end that grows (the top, in a list growing up) and goes again, and no other row moves; cast again before it ends, it keeps its place. The same in a fight. **(unchecked)**
- [ ] (26.53.247) Right-click a buff, Debuffs, "At the right", and get a few debuffs. **See:** bigger icons beside your buffs, level with the end that's fixed, the time under each and none reaching into the next; your buffs come and go without moving them. Get one in a fight: same place, size and look, and no "blocked" message. **(unchecked)**
- [ ] (26.53.247) Flow Edit Mode: drag Flow Buffs to the right edge of the screen and back. **See:** "Buffs" and "Debuffs" each over a faint area, moved as one; at the edge the debuffs go to the left, and back when there's room. **(unchecked)**
- [ ] (26.53.247) `/flow hud`, Buffs: watch the sample for 20 seconds under each Order, then change Debuffs' size and look. **See:** a heal that comes and goes, with everything else still under the first order; no word cut off, nothing over the buttons below. **(unchecked)**
- [ ] (26.53.246) With Flow Look on a mouse button: let it look for something and look at Flow Top Bar, then point at it, then at a Flow button. **See:** "MB5" on the bar, "Key: Mouse button 5 (MB5)" in the tooltip, and in the button's tooltip the whole name once, short in the presses under Ctrl. `/flow bind`: a bar button with a mouse key says MB5 too. **(unchecked)**
- [ ] (26.53.245) With Flow's unit frames on, as a rogue or a druid in Cat Form: target an enemy and hit it. **See:** your combo points in a line inside Flow's target frame, green when a finisher is ready; WoW's own points nowhere; the frame doesn't grow or move as they come and go. Untick "Combo points" (`/flow hud`, Unit frames, Target). **See:** WoW's own are back. Tick it again. **(unchecked)**
- [ ] (26.53.245) As a druid go into Bear or Cat Form and out. **See:** a thin blue line of your mana under your rage or energy while in the form, WoW's own mana bar nowhere. Spend mana, shift again: the line is shorter. **(unchecked)**
- [ ] (26.53.245) `/flow hud`, Unit frames, All: "Health as" and "Power as" stand under each other. Tick Amount, Total and Percent for power in turn, out of a fight and in one. **See:** your mana as "1.45K/1.9K" in its bar, rage and energy the same way; your target's too; no number over another. The diagnostics' "combo points" and "druid mana" lines under the unit frames say which of WoW's own this client has. **(unchecked)**
- [ ] (26.53.243) Pull a few enemies with a caster among them, your target being another. **See:** the caster's nameplate comes forward with an amber bar (grey: it can't be interrupted), the spell's name and seconds in it, as bright as your target's; your target's own lies over it where they meet. Nothing moves when the cast begins or ends. Click the caster's: it's your target. `/reload`, "--- nameplates" in the diagnostics: "casts" is above 0. **(unchecked)**
- [ ] (26.53.243) Enemies with long names (Shadowforge Ambassador), thin bars, numbers on all. **See:** the name whole where there's room, with less of the numbers beside it or none; never fewer than four letters of it. **(unchecked)**
- [ ] (26.53.243) Stand where players of both sides are. **See:** a small crest at the left of each, red for the Horde and blue for the Alliance; in Warsong Gulch none beside the game's flag on who carries it. Flow HUD, Nameplates, untick "Faction crest": gone at once. The diagnostics' "pictures this client hasn't got" names neither horde nor alliance. **(unchecked)**
- [ ] (26.53.243, 26.53.286) With Questie's nameplate icon on and "Questie's icon too" ticked (Flow HUD, Nameplates, "Signs"), look at a quest's mob. **See:** the level and the dragon stand left of Questie's icon, not under it. **(unchecked)**
- [ ] (26.53.241) Target somebody with several buffs and debuffs, out of a fight and in one. **See:** small white times at the lower edge of each icon, none reaching into the next one, how many at the upper right; nothing on those with more than ten minutes. Then `/flow hud`, Unit frames, All, Times on icons: All, then None. **See:** the icons on the screen follow, without a reload. The diagnostics' "times on icons" line says "by Flow's rule" and "calls refused 0". **(unchecked)**
- [ ] (26.53.239) `/flow hud`, Unit frames: go through the tabs, More on and off, and the Nameplates tab. **See:** cards with a heading each in two columns, no word cut off, nothing over the buttons below, and no card changing sides when you switch debuffs on or off. Click a few choices in each. **See:** the sample changes at once. **(unchecked)**
- [ ] (26.53.238) Pull three or more enemies that stand close together. **See:** one line in chat, the first time only, that nameplates keep apart now; no nameplate lies over another, each has a thin black line round its bars, and they don't jump when one starts to cast. Click the top one's name and the lowest one's health: each becomes your target. **(unchecked)**
- [ ] (26.53.238) `/flow hud nameplates`: untick "Keep nameplates apart" with the same pull, tick it again. **See:** they slide over each other, and apart again. In a fight the change waits for its end. The game's Options, Nameplates, "Stacking Nameplates" says the same. Then untick "Use these nameplates": the game's setting is as it was before. **(unchecked)**
- [ ] (26.53.238) Look at the bars of a few enemies, your target among them. **See:** one thin black line round each, sharp and as wide on all four sides, without having chosen anything. `/reload` and read "--- nameplates" in the diagnostics: which settings and calls this client has for it, "refused" nowhere. **(unchecked)**
- [ ] (26.53.237) Look closely at your own frame and your target's. **See:** a black line one pixel wide round the health and the power and between them, as sharp as the picture's ring, equally wide on all sides. `/flow frames`, All, Line round bars: 2 pixels, then None. **See:** both at once, and no frame moves. **(unchecked)**
- [ ] (26.53.237) `/flow hud nameplates`, Line round bars: 2 pixels, and look at real enemies, one casting. **See:** round every bar, the cast's too; the name, signs and picture clear of it. Then None: no line. **(unchecked)**
- [ ] (26.53.237) Health as, on both pages: tick and untick each of the three. **See:** exactly what's ticked on the samples and the real ones (the total alone with the amount before it); what was chosen before is still chosen. Make your party 90 wide with the name in the bar. **See:** the page says what there's no room for, and it's never a percent you didn't tick. **(unchecked)**
- [ ] (26.53.240) Flow menu, Route: untick every kind. **See:** the Flow Tracker's last row and the map's title say "... steps are off: their kinds are unticked"; with a dungeon run ticked its quests stay before its entrance. Click the row. **See:** the kinds to tick; tick them and the row is gone. The same with every zone unticked. **(unchecked)**
- [ ] (26.53.240) Then `/reload` after unticking and ticking a zone, and read the diagnostics, "--- route changes", of the session before. **See:** each of those with its time, and "just before: ..." at a change of first step that came within 20 seconds. **(unchecked)**
- [ ] (26.53.236) Tick a dungeon with a quest to fetch outside (Gnomeregan: Rig Wars, in Orgrimmar) and `/reload`. Watch the arrow and the Flow Tracker for half a minute. **See:** first what Flow is reading, then the step you were on; never "Enter ..." before the quest to fetch, not for a moment. **(unchecked)**
- [ ] (26.53.236) With that run ticked, untick "New quests" under Route includes, then everything there, then tick it all again; try Auto, Shortest and a custom route, and a zone of yours far from the quest's. **See:** the quest stays on the route before the entrance (and the zeppelin to it, if it's across the sea), each time. Skip the quest's step. **See:** the entrance is free, and its step says "Left out: ... (you skipped it)". **(unchecked)**
- [ ] (26.53.236) Hover the dungeon in the Flow menu's dungeons, then hold Ctrl. **See:** "Before you go: Rig Wars (Nogg, Orgrimmar)", a quest from a thing inside under "start inside", "1 more: Flow doesn't know who gives it (The Mad King)"; with Ctrl all of them, at once. Flow Dungeon Map says the same numbers for it. **(unchecked)**
- [ ] (26.53.244) `/reload`, stand still for half a minute, `/reload` and read the diagnostics, "--- first 30 seconds". **See:** no source's steps before "... are in"; "a route may be made: its steps are gathered", not "it has waited 10 s"; the first step sooner than 15 s (it was 15.4 s on 1 January). **(unchecked)**
- [ ] (26.53.236) `/reload` and read the diagnostics. **See:** "--- first 30 seconds" has your quest log, the quests done and the quest data read, each source's steps, and what led; "--- problems" has no "dungeon entrance". **(unchecked)**
- [ ] (26.53.234) Flow Edit Mode, "Full of buffs and debuffs" ticked: drag party 1 slowly to the right edge of the screen and back, then to the left one. **See:** the pets and the debuffs at its right go to the left when there's no room, each pet level with its own, nothing on anything; back with the room, no flicker. The same with your own frame (Flow Buffs at its left, your pet at its right) at both edges. **(unchecked)**
- [ ] (26.53.234) Leave your target's frame at the right edge, its debuffs at the right, and fight. **See:** they stand at the left and nothing changes sides in the fight; no "blocked" message. `/reload`. **See:** the same. Drag it to the middle. **See:** they're at the right again. **(unchecked)**
- [ ] (26.53.233) `/reload` as usual. **See:** no line about Flow being updated, and nothing about it in the Flow menu. Then, on a developer install only: change the number in `AtEnd.lua`, `/reload`. **See:** the line in chat, "Reload now" at the top of the Flow menu, the same words under a tooltip of Flow Top Bar, and `/flow test` refusing with "toc ..., files ...". `/reload` again without mending it: the line doesn't come back. Put the number back. **(unchecked)**
- [ ] (26.53.232) Talk to somebody whose quest has you defend them (Shakes O'Breen's Death From Below in Faldir's Cove, or any "Protect ...", "Defend ...") and read the line on its page before you accept. **See:** "You keep ... alive: use the cannon, 18 yd north from here. Go straight there once you accept.", and after a first try the waves it saw. **(unchecked)**
- [ ] (26.53.232) Accept it, go to the thing and right-click it once the attackers are there. **See:** the step "Keep ... alive: use the cannon as the attackers come, and kill any that get through"; after the click the arrow is at the one you protect and the cannon is out of the words; the row ends with their health (if the game tells it) and "second wave" when that comes. **(unchecked)**
- [ ] (26.53.232) While they're attacked, target nobody and stay out of the fight for a moment. **See:** your buttons 2 to 4 come up. With three or more attackers, they're picked for "Several enemies". **(unchecked)**
- [ ] (26.53.232) Let it fail once. **See:** the step to take it again says "(... died in the second wave)" on its row and "Last try: ..." in its tooltip. `/reload` and read the diagnostics: "--- started quests" has both tries: the waves with their seconds, each use of the thing, with the cast or "clicked, no cast reported", how many died within 5 s of it, and "they fell: 3 at 22.7 s" (look whether it says the game wouldn't name some). **(unchecked)**
- [ ] (26.53.230) Flow Edit Mode with the party's pets on (right-click pets 1 to 4, "Back to its default place", if you had moved them). **See:** each pet beside its own party member. Drag pet 1 far off. **See:** all four go and stand in a stack. Drag it back beside party 1. **See:** each level with its own again. Pull out pet 2. **See:** 2, 3 and 4 go, 1 stays. **(unchecked)**
- [ ] (26.53.230) Drag pet 2 over pet 1, then down until it's level with party 2. **See:** pet 1 gets a bold white outline and keeps it, the thin lines go to party 2, and under the handle "Locks to Party pet 1". Let go, move pet 1. **See:** pet 2 goes along, at the distance you left. Then drag your target's target over your target and far off. **See:** "Free", and it is. **(unchecked)**
- [ ] (26.53.230) Put your focus close beside your target without moving over it, in the room of its icons. **See:** "Locks to ..." and it keeps that gap when you make your target wider or bigger. **(unchecked)**
- [ ] (26.53.230) While you drag anything there: **See:** very faint grey lines at the quarters, thirds and the middle of the screen, both ways, the middle a little stronger; they don't bother, and a piece settles on them. Flow HUD, Buttons: untick "Faint lines over the screen while you move". **See:** none. **(unchecked)**
- [ ] (26.53.229) Look at gear that's in two of your sets, both specs ticked. **See:** both icons side by side at the top right, in the order of the ticks, nothing on top of something else; its tooltip names both with their icons. Drag one tick before the other. **See:** the icons change places. Untick one. **See:** its icon is gone from every slot, from the row of set icons and from an open bank at once, without a `/reload`. **(unchecked)**
- [ ] (26.53.229) Tick a spec that has no set (Balance) and wait until Flow has built it, then untick it. **See:** a second later one line in chat, and the set is gone from the game's Equipment Manager and from the game's own tooltips. Tick it again. **See:** it's built anew. Then click the tick four times quickly. **See:** it ends as the last click says, with no set left over. **(unchecked)**
- [ ] (26.53.229) Do the same with a set you change in between (leave a slot alone), and with one from before this version: untick. **See:** the set stays in the Equipment Manager, without an icon on your bags. Right-click the tick, "Delete its set from the game". **See:** it asks first; after yes the set is gone, and ticking the spec brings it back from the copy. **(unchecked)**
- [ ] (26.53.229) Untick a spec whose set Flow built in a fight, and once while you wear that set. **See:** nothing happens in the fight, and it goes after it; the one you wear goes once you put other gear on. **(unchecked)**
- [ ] (26.53.228) If you had Most XP: log in. **See:** about ten seconds later one line in chat, once and never again: it's part of Auto now, your route goes by Shortest, and how to turn Auto on. Nothing is switched on. If you had Focus on: no line, and Auto is on with the same zone and the same first step. **(unchecked)**
- [ ] (26.53.228) Flow Router, the row under "Route". **See:** Auto, Shortest and Custom route (grey until you put something first), evenly spaced, one lit. Click Auto, Shortest, then the ^ of a step, then each again. **See:** purple, blue and orange at once on the Router, the Flow Tracker's title and line, the arrow's path and the map's; never two lit; with Auto one chat line names a zone and why within a minute. **(unchecked)**
- [ ] (26.53.228) Tick two zones of your own, then click "Auto: Flow plans your route", the top row of the Flow menu's Zones. **See:** "Let Auto manage zones" stands there, ticked, purple, no zone is ticked, the zone of now is gold with an arrow, every row has its counts, and the menu stays open and redraws without a flash. Click "Turn Auto off" at its end. **See:** your two zones are ticked, no more and no fewer, and "Select all zones" and "Select no zones" are back. **(unchecked)**
- [ ] (26.53.228) With Auto on tick three zones. **See:** the top tick is off. Tick "Let Auto manage zones". **See:** none of the zones is ticked. No two rows of the menu say the same. **(unchecked)**
- [ ] (26.53.228) Point at Auto in the Flow menu (Order and Zones) and in the Flow Router. **See:** two short sentences on what it does and that your zones come back. Then `/flow auto`, `/flow auto off`, `/flow focusmode on`. **See:** each works. **(unchecked)**
- [ ] (26.53.228) On Shortest, with a quest 3 or more levels above you in your log. **See:** it comes after the quests at your level, though it's nearer. **(unchecked)**
- [ ] (26.53.228) `/flow test auto`, `/flow test click: auto`, `/reload`, read the diagnostics. **See:** 0 failed, none of them over 20 ms under "slowest tests"; "--- auto" has the zones weighed. **(unchecked)**
- [ ] (26.53.227) Flow Edit Mode, right-click your target's frame: press + three times, then - once, then "Back to 100%" (130% for a slim one). The same on party 2, and with Ctrl + wheel on both. **See:** the percent changes in the menu, which stays; the target grows round its middle and doesn't move; party 2 stays right under party 1, and 3 and 4 follow. **(unchecked)**
- [ ] (26.53.227) `/flow hud unitframes`, Target: change its width, its picture and a colour or two, and its size. "Reset to default". **See:** it asks and says what goes; yes, and all of it is Flow's default, its place the same. "Undo". **See:** every bit of it is back. Close the window and open it again. **See:** no Undo. **(unchecked)**
- [ ] (26.53.227) Flow Edit Mode opened and closed a few times with the unit frames on. **See:** no stutter; the frames come and go within a moment. In the next diagnostics "unit frames: edit mode" has no run over 16 ms. **(unchecked)**
- [ ] (26.53.226) `/reload`, Options, AddOns, Flow. **See:** the keys, then "Flow HUD...", Your role, and short groups with no empty heading; no "On their windows" on the page or in the list at the left; each page listed there has something on it. Under Show, tick and untick Cooldowns, Flow's own slim nameplates and your buffs' list. **See:** each comes and goes at once. Filed by subject: the same. **(unchecked)**
- [ ] (26.53.226) In that page's search type "auto attack", "threat badge", "icon size", "tune heals", and click what it finds. **See:** "Flow HUD, ..." beside each; Flow HUD opens over the game's Options (not behind them) at that tab: Key rules, Nameplates, Buffs, and for the last a button with Heal, its options open. The same in a fight, from `/flow settings`. **(unchecked)**
- [ ] (26.53.226) Your choices from before the update (heal yourself key, a seal, key rules, buffs' size, nameplate ticks) in Flow HUD. **See:** all as you left them. Right-click a buff and the cooldown row, "Open in Flow HUD". **See:** their tabs. "Blocked actions" is empty after a `/reload`. **(unchecked)**
- [ ] (26.53.225) Swim 50 yards or more along a way you've walked before, then pick a step back on the other side of the water. **See:** the arrow's line ends in "a swim: ... yd", about what you swam, less as you go. After a `/reload` the diagnostics' "--- paths" says "water ... of ... yd" for that continent and your swimming speed. **(unchecked)**
- [ ] (26.53.225) On your mount, a step with a swim on the short way and a dry way round you've ridden whole. **See:** the arrow leads round when that's quicker; "--- paths" names both with their times. Mount, dismount, step into the water and out. **See:** it stays with the way you're on. Go the other way for 100 yards. **See:** it takes that. **(unchecked)**
- [ ] (26.53.225) Ride over a bridge, and as a druid fly over a lake, where you once swam. **See:** in "--- paths" less water after the bridge, the same after the flight. **(unchecked)**
- [ ] (26.53.223) `/reload`, look at a few enemies, then fight one that casts. **See:** if you never picked a size: the level and name above, `1.24K/2.01K (62%)` in the health bar, the spell and "1.8s" in a bar of its own, all white and easy to read on red, yellow and blue. If you had picked a thin size: the thin bars as before. **(unchecked)**
- [ ] (26.53.223) `/flow hud nameplates`: click every choice of Words, Letters (or Lines) and Health as, with Casting ticked. **See:** every sample changes at once, no number cut off, nothing over something else; the same on the nameplates around you, and the letters sharp. In Large with a health of six digits the total may go, never the percent. **(unchecked)**
- [ ] (26.53.223) In a group, not tanking, then tanking, outside and in a dungeon. **See:** "Threat 82%" on what you hit, going up to 100 as it's about to turn; "Threat 100%" while you tank and have it. No error; "--- nameplates" has nothing refused, or says why. **(unchecked)**
- [ ] (26.53.223) Words: Everything in the bars, a long name, a friend, somebody in a town. **See:** the name cut, never the number; the level in its colour before the name; your debuffs clear of the cast bar. **(unchecked)**
- [ ] (26.53.223) Flow Unit Frames, one Full and one Slim: Health as, each choice (under More; for all frames on the page All). **See:** each as named, the percent alone on a small one where the rest has no room. **(unchecked)**
- [ ] (26.53.222) Where you've walked a lot, pick a step far off, then another, then one over ground you've never walked. **See:** the arrow turns onto your path within a second and doesn't swing back and forth; no stutter. Walk 60 yards or more off the path. **See:** it goes on leading along it, then turns to the better way. After a `/reload` the diagnostics have "arrow: looking along your trails" in /flow perf with a few ms a run, and "--- broken promises" and the arrow's flips haven't grown. **(unchecked)**
- [ ] (26.53.221) After talking to a cooking trainer, `/flow test trainer`, then `/flow test on purpose`, then `/flow problems`. **See:** 0 failed, and no new row with "Modules/Tests" in it (the old one of 26.53.210 may still be there). **(unchecked)**
- [ ] (26.53.220) `/reload`, wait half a minute, open Flow Dungeon Map. **See:** no stutter; the lines at the left fill in from the top within a second or two ("counting..." before that), and a third line that comes in pushes the rows under it down. Scroll and search while it counts. **See:** every line by its own dungeon. Then `/reload` and read the diagnostics: "Flow Dungeon Map: its quests" under /flow perf takes a few ms a run at most, and "--- pauses" has none of Flow's as the window opened. **(unchecked)**
- [ ] (26.53.220) Leave it open and kill something for a quest, take a quest, hand one in. **See:** the list keeps its counts and doesn't flash; within about five seconds the dungeon's quests and its line are right. Tick and untick a dungeon. **See:** its box, its heading and the button at the right follow at once. **(unchecked)**
- [ ] (26.53.220) Point at bosses on different floors (Scarlet Monastery), leave, click one. **See:** the picture turns and goes back; on the Quests side the shown wing's quests stand first. **(unchecked)**
- [ ] (26.53.219) Type `/flow hud`, go through the five tabs, then "Move them" at the foot. **See:** one window, the same size on every tab (Buttons may be higher), nothing outside it or on top of something else; Flow Edit Mode starts on the tab you're on, and "Done", the X and Escape each end both. **(unchecked)**
- [ ] (26.53.219) In Flow Edit Mode click a button, the cooldown row, a buff, your target frame, the Flow Tracker, and drag each. **See:** its tab at once, the button's own tab for a button, a short page with its size for the tracker. Your buttons' set-up is as you know it. **(unchecked)**
- [ ] (26.53.219) Tabs Cooldowns and Buffs: change Grow, Line up, Look, Icon size, Collapse. **See:** the sample changes at once, as the real one on your screen does. **(unchecked)**
- [ ] (26.53.219) Buttons, Key rules: change "The game's self-cast key: hold" (then "Heal yourself: hold") and a few ticks, `/reload`. **See:** kept. **(unchecked)**
- [ ] (26.53.219) With Flow Unit Frames off and Flow's nameplates on, right-click the game's target frame with an enemy and with a player targeted. **See:** "Flow's nameplates..." opens Flow HUD there; target, focus and the rest of that menu still work, no "blocked" message. **(unchecked)**
- [ ] (26.53.218) In Flow Buttons set Cat Form, in a fight, to "Use Flow's choices", then `/flow test situations` and `/flow test a press's spell`. **See:** 0 failed, and the setting and your spells on every press are as they were. **(unchecked)**
- [ ] (26.53.217) With a quest whose item is in your bank (A Quick Grocery Run), stand in the zone where it's handed in, no bank near, Auto on. **See:** the hand-in isn't the first step; Flow Quest Log says "its item is in your bank: <town> is the nearest", once. Go to a town with a bank. **See:** a step to take it out, then the hand-in after it. The same with Auto off. **(unchecked)**
- [ ] (26.53.217) The same quest: right-click it, "Do this first". **See:** the route goes to a bank first, then to the hand-in, and doesn't turn round on the way. Undo it halfway. **See:** it still goes to the bank. **(unchecked)**
- [ ] (26.53.217) With a finished quest handed in across the sea, let Flow Banker put its item in the bank. **See:** no step asks for it back on this side, the crossing stays on the route, and over there a bank comes before the hand-in. **(unchecked)**
- [ ] (26.53.216) Turn Auto on in a zone where you still have quests, open the Flow menu, Zones. **See:** "Let Auto manage zones" ticked at the top, the zone of now first, gold with an arrow and not ticked, every row with its counts, and no "Select all zones". It's the zone you're in unless another is worth far more. **(unchecked)**
- [ ] (26.53.216) There tick three zones, this one among them. **See:** all three stay ticked, "Let Auto manage zones" isn't, the arrow doesn't move while the menu is open. Close it. **See:** the first step changes at most once, and the Auto line ends in "then 2 more zones". Do it again without the zone you're in. **See:** Flow starts at the one with the lowest quests. `/reload`. **See:** the same ticks. **(unchecked)**
- [ ] (26.53.216) Tick a zone far below you as well, close the menu. **See:** within half a minute one line in chat says it's done for now and ticked no longer; its row says "done for now"; the arrow stays where it was. Finish a ticked zone. **See:** Flow names the next of yours and why; after the last, "No zone of yours is left, so Flow picks". **(unchecked)**
- [ ] (26.53.216) Tick "Let Auto manage zones". **See:** no zone ticked, and you stay in the zone until it's done. Turn Auto off. **See:** the zones you had ticked before, no more and no fewer, and "Select all zones" and "Select no zones" back and working. **(unchecked)**
- [ ] (26.53.216) Flow Planner with Auto on: tick and untick a zone there. **See:** the same ticks as in the Zones menu, and Undo takes one back. **(unchecked)**
- [ ] (26.53.215) With Auto on and a zone ticked in it, `/flow test a custom route`, then `/flow test that runs another`. **See:** 0 failed, and Auto is as it was, ticked zone too; what you had put first is still first. The same with "Only this quest" on. **(unchecked)**
- [ ] (26.53.214) On Auto, right-click a quest's step in the Flow Router, "Only this quest". **See:** at once all orange: the Flow Tracker's title and bar ("Custom route: only ...   x back"), the arrow and its line, the map's path; "Custom route" is the order lit in the Flow Router and ticked in the Flow menu and Flow Planner; only that quest's steps. Press x back. **See:** Auto, purple, the same step first as before. **(unchecked)**
- [ ] (26.53.214) Right-click the same quest in the Flow Router, the Flow Tracker, on the map, on the arrow, in Flow Quest Log, Flow Quest Line and Flow Planner's search. **See:** the same entries in the same order: Open it, Only this quest, Do this first, Do its quest line first (if it has one), Show on the map, ... With a custom route on, the two in the middle read "Add ... to my custom route". A trainer's or a vendor's step: "Only go here". **(unchecked)**
- [ ] (26.53.214) In that menu rest on Open it, then press and let go of Ctrl, then hold it and click. **See:** "Open in WoW's quest log" while it's held, the row lit and its tooltip right; the click opens the game's own quest log on that quest and closes the menu. "Show on the map" opens the map on the spot. In a fight each names your key instead. After a `/reload`, "Blocked actions" is empty. **(unchecked)**
- [ ] (26.53.214) Make a custom route of two quests (Do this first isn't one: "Only this quest", then "Add to my custom route" on another). **See:** both are it, and the bar names both. With Ctrl held click the ^ of a third. **See:** only that one's quest. x back. **See:** the route from before the first. Then with lines of your own on a custom route, do the same. **See:** they're back whole. **(unchecked)**
- [ ] (26.53.214) "Only this quest" with a skipped step, a waypoint, a party's route and something you had put first. **See:** all back after x back. With Ctrl "Only this dungeon" on one that wasn't ticked, then x back. **See:** it isn't ticked. Start Auto, then professions mode, while only one quest is on. **See:** that leads, your custom route is over, and nothing of it is left when the mode ends. **(unchecked)**
- [ ] (26.53.214) If "Only this quest" was on before the update, `/reload`. **See:** it goes on as "Custom route: only ...", and x back gives back what you had. Hand it in. **See:** "... is done. Your usual route is back." **(unchecked)**
- [ ] (26.53.213) Picture on Still, target an ordinary mob: look at the ring on your target's frame and on its nameplate, standing and while it walks. **See:** the same width all the way round, smooth, no steps; the face cut as smoothly; no square corners round it (then Flow's cut doesn't work on this client: say so). Then an elite: the dragon as before. Then Moving: a line as wide round the square. Change the UI scale: still even. **(unchecked)**
- [ ] (26.53.211) `/flow frames`, All, "Default places" (and yes), then "Move them", "Full of buffs and debuffs" ticked. **See:** every frame on the screen, none on another; party 1 to 4 in one column, five bosses in another, each party pet, your pet and the targets' targets beside theirs; Flow Buffs at the left of your frame. The same at your usual UI scale and at the largest. **(unchecked)**
- [ ] (26.53.211) There, drag party 1 about. **See:** the other three and the pets move along as you drag, smoothly, and it stops when the last of them meets the edge of the screen. Point at party 2: "Locked under Party 1: drag it away to free it." Drag it far off: it's free, with party 3 and 4 under it. Drag it back under party 1. **See:** before you let go, a bold white outline round party 1 and "Locks to Party 1" under the handle. Click one without moving it: its choices, and it's still locked. **(unchecked)**
- [ ] (26.53.211) Drag your focus under your target, then Flow Cooldowns under Flow Buffs, then move your target and Flow Buffs. **See:** each pair goes together. On your target's page raise the size and number of its buffs. **See:** your focus moves down to make room, at once. `/reload`. **See:** all of it where it was. **(unchecked)**
- [ ] (26.53.211) With Flow Buffs locked to your frame, fight something and gain and lose buffs and debuffs. **See:** nothing moves, Flow Buffs goes on, and "Blocked actions" is empty after a `/reload`. Switch Flow Unit Frames off. **See:** Flow Buffs stays where it is. **(unchecked)**
- [ ] (26.53.211) If you had moved some frames before this version: **See:** those are exactly where you left them. **(unchecked)**
- [ ] (26.53.210) Options, AddOns, Flow. **See:** about half as long; "Show" near the top; a line near the top says the rest is on the thing itself; no empty heading. Switch "Settings filed" to the other way and back, and open each sub-page. **See:** no empty one, nothing twice. **(unchecked)**
- [ ] (26.53.210) In its search box type "opacity", then "junk", "escort", "hearthstone". **See:** at the foot of the page what's on Flow's own things, each with where it is ("The world map: right-click the Flow button on the world map, The path"). Click one. **See:** that menu opens with the option in sight. Do it once in a fight, in Flow's own settings window. **(unchecked)**
- [ ] (26.53.210) Right-click the title bar of Flow Banker, Flow Seller, Flow Auctions, Flow Quest Log, Flow Dungeon Map, Flow Spells, Flow Professions and Flow Click Casting, then click each one's cog. **See:** the same menu both ways, with that window's settings and nothing else's; the window still drags by its bar, folds and closes, and the buttons that stand on the bar still click. Flow Router's cog: the world map's. **(unchecked)**
- [ ] (26.53.210) Right-click the arrow. **See:** the arrow's look and its text first; the Flow menu's "Planner" has the route's rules in three parts. Right-click the Flow Tracker's title, Flow Top Bar, the Flow button on the world map and its Minimap. **See:** a few everyday rows first, the rest in named groups, nothing twice. **(unchecked)**
- [ ] (26.53.210) Talk to a quest giver and right-click Flow's bar on the quest window, or its cog. **See:** turning in, accepting, waiting before an escort, and "Pick the only line". Left-clicks on its two ticks still work, and a click beside them doesn't close the quest. **(unchecked)**
- [ ] (26.53.210) Change one thing in each of those menus, then `/reload`. **See:** it's kept; whatever you had chosen before is as it was; "Blocked actions" is empty. **(unchecked)**
- [ ] (26.53.209) Fishing on "Enough for the zone I'm in", quest over three minutes in a zone whose water asks more than you have. **See:** the line in Flow Improvements, and a step "Fish ... -> ..., any water in" the same place, taken in only when that's close to your way; its card says the zone and both numbers; no lure to buy. Go there when the arrow leads to it, fish, `/reload`. **See:** the step stays until your skill is enough. **(unchecked)**
- [ ] (26.53.209) Right-click a craft's tab and the Fishing tab, and open the button beside each in `/flow professions`. **See:** the bullets stand further in than "Aim", the ticks level with it, no row cut short. The same under "How far above you a quest may be" in Flow's menu. **(unchecked)**
- [ ] (26.53.208) Look at the right end of Flow Top Bar. **See:** the clock in the corner, the zone beside it, the coordinates next if you have them on, then the rest. Right-click the zone, untick "On the right side". **See:** it goes to the left (the coordinates with it, unless you chose a side for them); tick it again. **(unchecked)**
- [ ] (26.53.208) Click the zone. **See:** the world map. Click again, without moving the mouse, then once more after moving it away and back. **See:** it closes, and opens again. Right-click. **See:** the item's options, whole and clickable. Then fight something, and after it press the map's own buttons and the Flow key. **See:** nothing blocked; after a `/reload`, "Blocked actions" is empty and the "zone:" line of "--- top bar" has your clicks, 0 of them without the map moving. **(unchecked)**
- [ ] (26.53.208) In a fight, point at the zone and click it. **See:** its tooltip and one line in chat name your key for the map; nothing else. Stay on it until the fight ends and click. **See:** the map. **(unchecked)**
- [ ] (26.53.208) Right-click the bar, Minimap: "In the bar: click the location". **See:** a click on the zone still pops the minimap out, whole on the screen; Ctrl + click opens the world map, with the minimap out of sight too. Then "Free (drag it)" and drag the bar by the zone. **See:** it moves and stays where you let go, and no map opens. **(unchecked)**
- [ ] (26.53.208) Point at each item. **See:** no title said twice: the zone in gold, the place in it, the coordinates; "21g 80s" under "Gold". **(unchecked)**
- [ ] (26.53.207) With Flow Unit Frames and Flow Buffs on (debuffs "apart" or "with"), `/reload`. **See:** the game's buffs and debuffs at the upper right are gone, Flow Buffs has yours, your own frame has no debuffs on it. `/flow frames`, All, "Hide WoW's": five ticks, the last ("Raid strip") off. Untick Buffs, then Debuffs. **See:** each comes back at once. Switch Flow Buffs off. **See:** the game's buffs are back, and the tick is grey and says why. **(unchecked)**
- [ ] (26.53.207) Fight something that puts a debuff on you (a poison, a bleed), with Flow Buffs' debuffs on. **See:** it's in Flow Buffs during the fight, under your buffs, in the same look as the others, with its time; when the fight ends nothing jumps and it isn't there twice. Try it as a list and as icons, growing down and up. Then `/reload`: the "--- top bar" diagnostics say "Flow Buffs in a fight: debuffs filled by the game", and "Blocked actions" is empty. **(unchecked)**
- [ ] (26.53.207) Alone, open the game's own Edit Mode. **See:** no raid frames of the game's. In a party: none of its party frames, and the strip at the screen's side still there. In a raid: Flow's groups and not the game's; join one while fighting and the game's are there until the fight is over. Tick "Raid strip": the strip goes; untick it: back. **(unchecked)**
- [ ] (26.53.207) Right-click your own frame, your target's, a party member's, your pet's and your focus's. **See:** "Edit Flow's frames" at the end of each menu; a click opens Flow Edit Mode with that frame's choices. Then right-click your target and choose Set Focus, and in a party Target and Whisper. **See:** they work, and "Blocked actions" is empty after a `/reload`. In a fight the entry isn't there. **(unchecked)**
- [ ] (26.53.207) With a stone, oil or poison on your weapon and "Show weapon enchants in that list" never touched. **See:** Flow Buffs has a row for it. **(unchecked)**
- [ ] (26.53.206) `/flow professions`, the button beside Fishing. **See:** "Enough for the zone I'm in" first; its tooltip has the zone's number and yours (Arathi Highlands: 130) and says it's only for when the water asks more than you have. Choose it. **See:** the button says "Zone", the line under it "enough for the zone I'm in". **(unchecked)**
- [ ] (26.53.206) With that aim, stay three minutes in a zone whose water asks more than your Fishing. **See:** Flow Improvements has one line with both numbers and a zone to fish in first that you can reach and fish in. Ride through another zone, visit a city. **See:** the line stays. In a zone you have enough for, after three minutes: it's gone. **(unchecked)**
- [ ] (26.53.205) `/flow frames`, then "Move them" at the lower right. **See:** Flow Edit Mode opens with the very same page in its window, the other window gone, nothing below its edge. Choose Cooldowns, Buffs and Buttons at its top, then Unit Frames again. **See:** the window changes size with its right end and top where they were. Make the game's UI scale its largest and its smallest and look again. **(unchecked)**
- [ ] (26.53.205) There, look at the screen. **See:** you, your target, its target, your focus, your pet, your party and five bosses, each drawn whole with a gold name ("Your target", "Party 2"), none a grey box. With a target and a pet out, those two are the real ones. Move the mouse over one: a bold outline and a tip with its name. Click it: its choices in the window. Right-click: eight rows. **(unchecked)**
- [ ] (26.53.205) Tick "Casting", and untick "Full of buffs and debuffs". **See:** the frames on the screen cast and have a few icons, at once. Close Flow Edit Mode. **See:** nothing made up is left on any frame, your own buffs and debuffs are there, and "Blocked actions" has nothing new after a `/reload`. Then start a fight with Flow Edit Mode open. **See:** the same, at once. **(unchecked)**
- [ ] (26.53.205) `/flow frames`, Nameplates. **See:** eight samples under four headings. Say which of the ones that went you miss. **(unchecked)**
- [ ] (26.53.204) With a step like "Slagg: ask about Breakfast Omelette, ..." on your route, talk to that trainer and open the lessons. **See:** the recipes' names in the step; the step gone as the window opens, and it stays gone. After a `/reload` the log has one [trainer] line for the window: "opened Cooking trainer Slagg: ... lesson(s) listed, filed Cooking ...; a profession's: ..." with how Flow knew, or "window of Slagg: ... not filed: ..." with why. **(unchecked)**
- [ ] (26.53.204) The same with another trainer, and close the window at once. **See:** the step is gone all the same; if nothing was read, one line in chat says when it asks again. Then open your class trainer and a riding trainer. **See:** neither takes a profession's step away. **(unchecked)**
- [ ] (26.53.204) Hold one piece of meat for a yellow recipe and nothing else for it. **See:** no "Cook 1 ..." step and no spices to buy for it; with two pieces it's there. **(unchecked)**
- [ ] (26.53.204) Turn professions mode on for Cooking, `/reload`. **See:** within a few seconds "Professions mode: Cooking" in violet in the Flow Tracker's title bar with the steps after it, also folded, the bar under the tracker and the line under the arrow. Type `/flow prof focus cooking`: "Professions mode is on already". Then `/reload`: "--- professions mode" says where each of the three was and when the first was on your screen. **(unchecked)**
- [ ] (26.53.203) With Professions on Flow Top Bar, stand in Hammerfall near Doctor Gregory Victor with First Aid at 225 and Triage not done (or failed), or near any trainer who teaches your next rank. **See:** within a few seconds a small violet dot at the upper right corner of that icon, round, not over the number, no dot on the others. Point at it: "First Aid: retake Triage, Doctor Gregory Victor, 18 yd". Walk about 500 yards off: it's gone, and it doesn't come and go at the edge. **(unchecked)**
- [ ] (26.53.203) There, with professions mode on for another profession, right-click the icon and click "Take me there". **See:** that step is first, professions mode is still on, the tooltip says "It's first on your route." A left click still opens First Aid's window. Set First Aid to "Not now": the dot goes. **(unchecked)**
- [ ] (26.53.203) `/reload` there and read "--- top bar" in the diagnostics. **See:** a line "dots (within 400 yd ...)" with each profession, its dot or why it has none. **(unchecked)**
- [ ] (26.53.202) `/flow frames`, Unit frames, Target, Picture: Moving (only the game can show a model). Target a humanoid, a beast, something very large, something small. **See:** a square as high as the round picture and in its place, filled by the head and shoulders, with a thin line in the level's colour; flat, nothing heavy. If a head is cut or too small, say which mob: the camera's distance is one number (`Q.BACK`). Switch Still and Moving: the bars don't move, and Still is round as before. **(unchecked)**
- [ ] (26.53.202) Still on Moving: target an elite and a rare one. **See:** no dragon round the square; the small gold dragon, silver dragon or star at the upper corner away from the bars, not over the face. Then somebody far away or in a dungeon, where the game may keep the model. **See:** a still picture that fills the same square to its corners (a round one in the square means this game doesn't know how to leave it uncut: say so). **(unchecked)**
- [ ] (26.53.202) `/flow frames`, Nameplates, Picture: Moving, then target a mob outdoors, an elite, and one for your step with and without a raid mark. **See:** a small square beside the bars; level bubble at the lower right, the elite's sign at the left, the (o) at the upper right, the mark at the upper left (26.53.253); the face still to be seen at that size. **(unchecked)**
- [ ] (26.53.201) With a quest failed some time ago (Triage), log in or walk up beside its giver. **See:** with no mode on, or professions mode on for First Aid, "Failed: abandon Triage and take it again" is first. With the mode on for Cooking only it isn't on the route, and after a `/reload` "off the route" in the diagnostics says "professions mode (Cooking) leaves it out". **(unchecked)**
- [ ] (26.53.200) Take a quest that starts at once, with other steps nearer: First Aid's Triage (Doctor Gregory Victor in Hammerfall, Doctor Gustaf VanHowzen in Theramore), or any escort. **See:** within a second or two its own step is first and the arrow is on it, not the quest next door; it stays first until it's done. For Triage the step reads "Use Triage Bandage on the soldiers, critically injured first", and with Ctrl the order of all three. Put another step first: that one leads. **(unchecked)**
- [ ] (26.53.200) In Triage, target a wounded soldier and click the bandage on the step's row in the Flow Tracker; then target another and press your Flow key. **See:** the bandage is cast on that soldier both times, without a second click to choose who. **(unchecked)**
- [ ] (26.53.200) Let it fail, and stay near the doctor. **See:** "Failed: abandon Triage and take it again" is first, its tooltip "First, since you're still near Doctor Gregory Victor.", no bandage on its row. Abandon it: picking it up is first. Walk 200 yards off: your usual route. Flow abandons nothing. **(unchecked)**
- [ ] (26.53.200) If the giver doesn't offer it at first, talk to them again until they do, then `/reload`. **See:** "--- auto accept" in the diagnostics has "new quests: ..." for each window, and "NOT OFFERED, though your route sends you here for it: Triage" with the doctor's words while it was missing. Send it: why it's missing isn't known. **(unchecked)**
- [ ] (26.53.199) Flow Top Bar with its strips on and a reputation shown: point at the reputation strip, wait a second, then at the Reputation item. **See:** the same lines on both, four at most: "Friendly: 1,390 to Honored", your log's quests that raise it and how many more to take and where, "Sold for a standing: nothing seen yet", "Hold Ctrl for details". Press Ctrl: the lists; let go: the short lines again. No stutter, and "--- pauses" has no "reputation: what it's good for". **(unchecked)**
- [ ] (26.53.199) Open a vendor who sells for a standing (one who takes Merchant's Favor, or a faction's quartermaster), close it, `/reload`. **See:** "--- reputation" in the diagnostics names the vendor, how many things need a standing, the words the game used and the vendor's own faction. With that faction shown on the bar, the tooltip says at which standing there's something for you. If it says "not in its tooltip, so nothing kept", send the diagnostics. **(unchecked)**
- [ ] (26.53.199) Right-click the Reputation item, "Open the game's reputation window". **See:** the game's own window on its reputation page; choose another reputation there and the tooltip is about that one. "Blocked actions" has nothing new. **(unchecked)**
- [ ] (26.53.198) A profession on Buy what's missing that is short of something from the auction house, in a zone with none (Gadgetzan), other steps on the route. **See:** no step leads to a far auction house. The step is with the held ones, "it waits until your route passes an auction house", or stands where the route passes one and names it ("at the auction house in Undercity"). /flow nav why, "buy steps", lists each with its place. **(unchecked)**
- [ ] (26.53.198) The same with professions on the minimap only. **See:** the pointer doesn't go to a far auction house; the professions' tooltip says what waits. Walk up to an auctioneer: Flow Auctions lists it. **(unchecked)**
- [ ] (26.53.197) Log in, wait a minute, open the Flow Router's Zones list. **See:** zones with something for you say "3 upgrades" (or "1 recipe"); pointing at one names the best two with spec, slot and quest; with Ctrl held, while the mouse stays, all of them with "to take now" or "after 2 other quests". Look one up in the quest's own window: the reward is there, and Flow's arrow is on it. **(unchecked)**
- [ ] (26.53.197) Then `/reload` and read "--- where next". **See:** most quests known from the game, few or none "not read", "the longest" frame under 2 ms, and no line saying the game answers about another quest. **(unchecked)**
- [ ] (26.53.197) Put on other gear or untick a spec under your bags, open the Zones list, wait a few seconds and open it again. **See:** the counts follow. In a dungeon nothing is read. **(unchecked)**
- [ ] (26.53.197) As a herbalist, point at Riverglades. **See:** the herbs you gathered there, or "Herbalism: what's there isn't known yet". **(unchecked)**
- [ ] (26.53.196) With First Aid, Cooking or Fishing at 225 of 225 and its quest not done, click it on Flow Top Bar. **See:** Flow's box under the window says "Next: Artisan ..., a quest from ... in ..." with a button "Take me there", and no dead "Make 0" beside it. Click it: the step is first in the Flow Router and the arrow goes there; the button says "On your route". Try it once with professions mode on for another profession: it goes first there too. **(unchecked)**
- [ ] (26.53.196) The same profession in the Flow Router, "On your way". **See:** it has a tab; its drawer has the line and "Take me there" under it, nothing overlaps, and pointing at it lights the place on the map. Open a gathering profession's window at its cap: the same box. One below its cap, or at 300: no button. **(unchecked)**
- [ ] (26.53.195) Start professions mode on Cooking and open the Flow Router. **See:** Auto, Shortest and Custom route are all unlit, "Professions mode: Cooking" stands under them in violet, and nothing under it overlaps. Click the line: its menu. Click Shortest: one chat line says the mode ended, Shortest is lit, the steps are your usual ones. **(unchecked)**
- [ ] (26.53.195) The same with a custom route waiting behind professions mode (click Custom route: its steps are back). Then the Flow menu, Order: the mode is the one ticked. **See:** the same names and the same clicks. **(unchecked)**
- [ ] (26.53.194) With a quest to pick up on the route that asks for things you can buy (Clamlette Surprise), buy them yourself at the auction house and take them out of the mailbox. **See:** their tooltips say "for Clamlette Surprise, which you're about to take (Flow keeps 12)"; Flow Banker doesn't list them, no button offers the cheese to eat, Flow Batch doesn't count the eggs. **(unchecked)**
- [ ] (26.53.194) Four or more stacks to put away, in a town with a bank, the route about to fly off. **See:** the bank step is before the flight from the start. Fly without it: where you land, the step you came for is first and the bank after it. **(unchecked)**
- [ ] (26.53.194) Put one of those things in the bank. **See:** a step "Take 12 Giant Egg out of your bank: Clamlette Surprise" at the last bank before the cook. **(unchecked)**
- [ ] (26.53.193) `/flow test small icons linger`, pressed with Enter a second or two after letting go of Shift, a few times. **See:** it passes each time. **(unchecked)**
- [ ] (26.53.192) `/flow test nameplates`, `/flow test friendly nameplates`, `/flow test arrow's menu`, `/flow test map paths`, each once while the arrow is on a profession's training step. **See:** all pass. **(unchecked)**
- [ ] (26.53.192) A quest that has you heal a hurt NPC, the people's nameplates off in the game's options (Nameplates), nobody attacking you: walk up to it. **See:** the people's nameplates come on, one chat line says so, and Flow's button heals the NPC; away from it, or done, they're off again. Do it once more and switch them off by hand meanwhile: they stay off. "Blocked actions" has nothing new. **(unchecked)**
- [ ] (26.53.192) `/flow setup`: **See:** the row "Nameplates of friendly people (NPCs)" says what the game's options say; tick it and they're there, untick it and they're gone. At a `/reload` the page doesn't open by itself for it. **(unchecked)**
- [ ] (26.53.192) "Walked paths" on, on ground you've walked much: walk with the world map open for a minute, close and open it, tick walked paths off and on, then `/reload`. **See:** the same lines as before, no stutter, and no "world map (walked paths)" with "second ways" under "--- pauses". **(unchecked)**
- [ ] (26.53.191) "Accept Flow's route" ticked, professions mode on First Aid, Fishing or Cooking at 225 of 225 and level 35 or more, its quest not done. Go where the route leads and talk to the giver. **See:** the quest is accepted at once (an escort or a fight would wait for you). The next steps are what it asks for and then its hand-in; with the things in your bags the hand-in is next, at the same NPC, and a click on them finishes it. `/flow accept route` was enough: "--- auto accept" says "accepted". **(unchecked)**
- [ ] (26.53.191) The same with the mode off and the profession on your plan. **See:** accepted just the same. Hold Ctrl as you click the giver: it's left to you. **(unchecked)**
- [ ] (26.53.190) Below the top level, with food that gives XP in your bags (Roast Raptor, Curiously Tasty Omelet: "experience gained from kills is increased by 5%") and a food that heals more: `/reload`, point at it, then open a vendor. **See:** "gives +5% XP from kills for 15 min", no mark to sell, and the Flow Seller leaves it; your healing food is kept as before and weaker plain food goes. If you once chose to sell it, that choice stands: Flow Seller, Overrides. **(unchecked)**
- [ ] (26.53.190) With more than a stack of it, or two kinds, at a bank: open Flow Banker. **See:** one stack of the kind that suits your spec stays with you, the rest is on the put-away list, "XP food for later" or a stack being enough. Away from a bank, no step sends you there for it. **(unchecked)**
- [ ] (26.53.190) Out questing with Well Fed run out and nobody near, then hurt with a plain food in your bags. **See:** Flow's buttons offer the XP food before the next fight, once; hurt, the Eat button takes the plain food. **(unchecked)**
- [ ] (26.53.190) Read the diagnostics after a `/reload`. **See:** "XP food" under "--- bag sweep" names each kind, how many in bags and bank, and KEEP with its reason; "Well Fed food in your bags" lists it. **(unchecked)**
- [ ] (26.53.189) Professions mode on Cooking with buying on, Cooking 225 of 225, Questie on, in Thunder Bluff or another town with an auction house whose prices Flow has read. **See:** the first step is "Buy 3 things for Clamlette Surprise (about ...)", then the flight to Gadgetzan, then the cook; its tooltip lists the three things and who asks for them. Flow Auctions lists the same three with the right numbers. **(unchecked)**
- [ ] (26.53.189) Buy one of them. **See:** the step asks for the other two; with all bought it becomes "Take ... out of your mailbox", then the flight. None of it is in Flow Seller's or Flow Banker's list. **(unchecked)**
- [ ] (26.53.189) Another time, fly off without buying and come back. **See:** no buying step for it in that town again. **(unchecked)**
- [ ] (26.53.189) Flow Router's menu, Route: untick "Buy what my route needs". **See:** the step is gone, and the tick in Flow Settings is off too; tick it again and it's back. `/reload`: "--- shop ahead" says for each quest what it needs, what you have, where it's bought or why not. **(unchecked)**
- [ ] (26.53.188) In a town, Flow's nameplates on, friends' nameplates shown (Shift+V if you never changed the key; the people of a town are in the game's options, Nameplates). **See:** the people are a level and a name without a bar, a quest's sign beside it; other players have name, level and a health bar in their class's colour (or green, as you chose for the unit frames), the one you target its numbers too; no threat and no points on any. Titles and guilds: say if the game's own plate showed one that's gone now. **(unchecked)**
- [ ] (26.53.188) In a group, in a dungeon too: target a hurt friend and heal it. **See:** the heal on its way stands after the health, then the health grows. If friends keep the game's own plates inside, that's the game's rule: `/reload` and read "--- nameplates", "left to the game". **(unchecked)**
- [ ] (26.53.188) Duel somebody, or meet a player of the other side. **See:** the name turns red when you can fight and back when it's over; of the other side but not to be fought: yellow. Enemies look exactly as before all evening. **(unchecked)**
- [ ] (26.53.188) `/flow frames`, Nameplates: click "Enemies only", then "Everyone". **See:** everybody but enemies has the game's own plate at once, whole, then Flow's again. Hide friends' nameplates with the key and point at "Everyone": it says so and names the key. `/reload`, "--- nameplates": the "whose" line counts each kind; "--- problems" and "Blocked actions" have nothing new. **(unchecked)**
- [ ] (26.53.185) Any craft a few points below its training cap, with materials for more than that: press Make in Flow's box. **See:** at the cap the crafting stops after the one under way at most, and one message says so and what to train next, with who and where. Then `/reload` and read the diagnostics, "--- skills": the run is there with "Flow's stop: worked", and nothing under "Blocked actions". If the game shows that Flow was blocked, close it: Flow asks you to take a step, and from then on Make offers no more than the points left ("... at a time, so none is made past ..."). **(unchecked)**
- [ ] (26.53.185) At the cap, open the profession window. **See:** the box says more gives no points and what's next, Make is off and its tooltip says the same; no "Make now from your bags" rows. In Flow Batch tick something: the line over the list says there are no points in it, and Make still makes it. **(unchecked)**
- [ ] (26.53.184) A druid in Moonglade whose next step is far off in Kalimdor, so that "Fly from Thunder Bluff to ..." is first. Take the druids' flight (Bunthen Plainswind; for the Alliance Silva Fil'naveth, to Rut'theran Village), and `/reload` once in the air. **See:** in the air and on landing that flight is still the first step, the arrow leads to the flight master there and says "Talk to the flight master: fly to ...". Take it: the step it was for is first. In the diagnostics no "arrow: a flight step first" under "--- problems", no "isn't held first" in the log.
- [ ] (26.53.183) With two or more professions: under "On your way" in the Flow Router, right-click the professions' line or a profession's tab, then point at "My other professions" (or "My professions"). **See:** a thin line between one profession and the next, none above the first or after the last; the words and ticks stand where they did, and the whole menu is on the screen. Tick something in it: it stays open and the lines stay put. **(unchecked)**
- [ ] (26.53.182) With two or more specs ticked under "Keep set for" and an upgrade for one of them in your bags: `/reload`, open your bags, put a better piece on with them open, move an upgrade to another slot, loot, and leave the bags open for two minutes. **See:** no stutter at any of it. The marks fill in as fast as before, the arrows with them or just after; no arrow goes away and comes back, the moved one keeps its own, and after a second they agree with what pointing at each set's icon lights up. The same at the bank, a vendor and the auction house, and on Deposit in Flow Banker. **(unchecked)**
- [ ] (26.53.182) Play an hour as usual, `/reload`, read the diagnostics. **See:** "bags: marks on the slots" is not under "--- problems" or "--- pauses" and its longest run is under 10 ms; "bags: which spec each thing is for" stays under 6. "--- turns" has no "one slot in your bags took ..." line; if it has one, it names the item and what took the time: fix that next. **(unchecked)**
- [ ] (26.53.181) A druid who plays Cat, "Keep set for" as it was. `/reload`, open your bags. **See:** the ticks are as before the update and nothing new is marked to sell. Gear has a small icon for each ticked spec and no other. Untick Restoration: its icon goes everywhere at once (bags, a vendor's page, a quest's rewards if open), the ones left close up. Untick all but Cat: no icons, only a small arrow on each piece. Tick them again. **(unchecked)**
- [ ] (26.53.181) Drag Bear's tick in front of Cat's. **See:** a gold line where it will stand, then numbers before the ticked ones, Bear the first, and nothing on you changes. Point at the tick: it says Bear's upgrade is picked first. Right-click it, "The usual order": the numbers are gone. **(unchecked)**
- [ ] (26.53.181, and 180) A quest with a reward better for Cat and another better for Bear. **See:** the arrow with Cat's icon on the first, "Best for Cat: +3, the spec you play" and a second line naming Bear's. With Bear first: the arrow on the other, "(you put Bear first)". One with no upgrade: the coin, "No upgrade for your sets: this one sells for the most, ..." with the price. **(unchecked)**
- [ ] (26.53.181, and 180) In a dungeon, a roll for something better only for Bear. **See:** the arrow with Bear's icon on the item's picture, and "Need, best for Bear: +4 (nothing for Cat)" over the window, all of it readable. `/flow advice`: "Equip ... from your bags" begins with the arrow. **(unchecked)**
- [ ] (26.53.179) A druid who plays Cat, `/reload`. **See:** nothing of Balance on any item, tooltip, quest reward or vendor; the bags keep and sell what they did. Only the row under your bags has a fourth tick, "Balance", not ticked, and the row still fits on the screen. In the diagnostics "--- gear why" has three scores a thing and takes no longer than before (19 ms on 31 Dec). **(unchecked)**
- [ ] (26.53.179) Tick Balance there. **See:** Flow says it builds a set, and does; gear with spell power has a fourth small icon with a violet rim, and all four fit in a bag slot without hiding the count. A tooltip has your own spec first. Untick it: all of it is gone. **(unchecked)**
- [ ] (26.53.179) A druid with six points or more in Balance and fewer elsewhere, or "Your role": Caster. **See:** `/flow spec` says Balance and that it's not checked; gear goes by spell power; fights are still judged by damage, and the buttons suggest what they did. A shaman with Elemental talents: the same. **(unchecked)**
- [ ] (26.53.178) `/reload`, then in Booty Bay with Kingsblood in your bags open Flow Auctions, Sell. **See:** it's listed when its price pays there, never "didn't sell at auction 1 time(s)". In the diagnostics: one line "fees by house: ... letter(s) from the neutral house put right", once and not again after the next `/reload`, and "deposits lost" under your sales several silver to gold lower than before. **(unchecked)**
- [ ] (26.53.177) With Flow Unit Frames on, `/flow test unitframes broken`, out of a fight. **See:** all pass, and your own frames are as they were. Should one of Flow's frames ever have an error while you play: **See:** one chat line that names it, WoW's own frame in its old place at once (in a fight a plain bar stays where Flow's was, and a click on it targets), every other Flow frame as before. "unit frames" in the diagnostics names it. **(unchecked)**
- [ ] (26.53.176) `/flow frames`, Unit frames: change a few things on Target, then on Focus press Copy from, Your target. **See:** the sample is as your target's at once; what you changed on Target stays. "Reset to default" puts Focus back. **(unchecked)**
- [ ] (26.53.176) A boss in a dungeon with the frames on. **See:** Flow's boss frame with its name, health and casts where the game's would be, and no second one; a click targets it; gone after the fight. "Blocked actions" stays empty. **(unchecked)**
- [ ] (26.53.176) Tick "Show this frame" on Party pets, in a party with a hunter or warlock. **See:** the pet's small frame beside the party's; it goes and comes with the pet, in a fight too. **(unchecked)**
- [ ] (26.53.175) `/flow frames`, Unit frames, the pages Party and Raid. **See:** a few people side by side, small icons for the buffs your class gives, one with a red edge where it's missing, a grey one with a question mark, a big icon for what you can remove. Change Which, Their size and Groups: the sample follows. **(unchecked)**
- [ ] (26.53.175) In a party, out of a fight: look at a friend with your buff, then one without, and buff them. **See:** the red edge goes the moment the buff lands, and comes back when it runs out; far away it's a question mark, never red. In a fight the same. Somebody gets a poison, curse, disease or magic debuff you can remove: big on their frame. **(unchecked)**
- [ ] (26.53.175) In a raid: **See:** Flow's frames in groups of five in place of the game's, no hitch when they come. In a fight somebody joins, leaves or is moved to another group: their frame is right at once, a click targets the right person, and "Blocked actions" stays empty. Leave the raid: the party frames come back. **(unchecked)**
- [ ] (26.53.175) Flow Edit Mode with nobody there: **See:** a made-up party of four and a raid of twenty-five; drag them, Ctrl + wheel sizes them, and the real ones stand there. **(unchecked)**
- [ ] (26.53.174) `/reload`, `/flow frames`, the page Unit frames. Go through the tabs, All to Party, and change a few things on each. **See:** the sample changes at the click; More shows the rest and Less puts it away; "Reset to default" puts one frame back; the Nameplates page is as it was. **(unchecked)**
- [ ] (26.53.174) Tick "Use these unit frames", target an elite, a friend and yourself, set a focus. **See:** real frames in place of the game's, the dragon round the elite's picture, the amount and percent moving, a cast bar under yours and your target's while one casts, big debuffs above yours with the time left on them; a click targets, a right-click opens the menu, your click casts work. **(unchecked)**
- [ ] (26.53.174) In a fight and in a dungeon with them on: get a debuff, lose it, change target a few times, change a width in `/flow frames`. **See:** debuffs come and go at once on every frame; the width follows when the fight is over. "Blocked actions" stays empty, and the diagnostics' "buffs and debuffs filled by the game" says yes, with 0 refused. **(unchecked)**
- [ ] (26.53.174) All: try Narrow, Green and 1.24K. **See:** nameplates and unit frames change together. **(unchecked)**
- [ ] (26.53.173) Open an auctioneer in your own city, then one in Booty Bay, and go through Summary, Sell, Buy, Market and Gold. **See:** one line in the same place on each, whole and over nothing: "Horde house: keeps 5% of a sale. Deposit for the next thing you post: ..." (or Alliance), then "Neutral house: keeps 15% of a sale, 10s more on 1g. ...". Point at it: both houses in two columns, the figures right under one another; with Ctrl one single thing too. Nothing red, no "5 times". **(unchecked)**
- [ ] (26.53.173) In Booty Bay, on Sell, point at Post for a stack (leather, cloth, herbs), note your gold, post it. **See:** the tooltip's deposit is what leaves your purse, not what the game's own window says (with Ctrl: both). Something also read in your city within a day has "After fees: about ... here, ... at the Horde house". **(unchecked)**
- [ ] (26.53.173) In Booty Bay post one single thing (a bag, a piece of gear) with nothing else going on, then `/reload` and read "--- posts". **See:** "deposit ... quoted, ... paid": whether the whole quote is taken for those isn't known yet. Above it a line for each auctioneer met: name, number, house and what told it, Kresky "Neutral". **(unchecked)**
- [ ] (26.53.172) `/flow professions`, the button beside Fishing: choose "Keep pace with my level", then `/reload`. **See:** the button says "Pace" before and after; "Keep fish for Cooking" is as it was; Flow Improvements names the same number as for your crafts. With quests to do, in a zone whose water suits your skill: "Fish 130 -> 150, any water in ..." under "On your way" in the Flow Router and the Flow Tracker, and the arrow never leads to it. Choose "Not now: no steps for it": the line is gone, and the fish tick hasn't moved. **(unchecked)**
- [ ] (26.53.171) Play as ever for ten minutes with your buttons, Flow Look, looting (with "Leave junk behind when looting" on once) and Flow Top Bar if you use it; set a key in Flow Key Bindings and leave it with Escape. Then `/reload` and read the diagnostics. **See:** everything as before, no line in chat that something "had an error", and "--- fallen back" says "nothing, and no errors". If it names something: the game's own part is really there (the key, the loot, the minimap), and the error is under "--- problems".
- [ ] (26.53.170) Tick "Walked paths" in the world map's Flow button, play a minute or two out of fights, and open the map of Thousand Needles, Thunder Bluff or the Undercity, wherever you've walked bridges often. **See:** yellow everywhere, and where a bridge goes over a path the lower one pale blue, rose or sage with a gap under the bridge, back to yellow about 50 yards on. No crossroads you've really turned at is coloured. The route's line and the arrow are easy to tell from it. **(unchecked)**
- [ ] (26.53.170) Walk from the bridge down to the path under it without a flight, near the crossing, then go on walking for a few minutes and open the map. **See:** if that walk turned at the crossing itself the colour is gone; if it went round, it stays. In the diagnostics "--- trail levels" lists the crossings near you with the reasons and how long the look took; "--- pauses" and "--- turns" no worse than before. **(unchecked)**
- [ ] (26.53.169) With 10 Gorilla Fangs, point at the step at Witch Doctor Unbagwa, then hand in. **See:** the warning (uses up all 10, who comes first, group up); then "Kill Mokk the Savage" stays first while the gorillas and Konda come. If it fails: within about five minutes "Get Gorilla Fang 0/10". **(unchecked)**
- [ ] (26.53.168) With Stranglethorn Fever in your log and too few Gorilla Fangs, point at a gorilla that drops them. **See:** "Flow: Gorilla Fang (Stranglethorn Fever, 7/10): ...% from it" and the loot sign with the same count on its nameplate. With enough: neither. **(unchecked)**
- [ ] (26.53.168) Hand in, kill Mokk, loot him, `/reload`. **See** in the diagnostics, "--- hand-in first", under "what happened": the number by the page, the hand-in and what it took, Mokk in sight, dead, the objective done, each with the route's first step then and a moment later. **(unchecked)**
- [ ] (26.53.167) Open the map with the Flow Router and something under "On your way". **See:** the heading is a bar with a -, and under it a lightly tinted panel holds the profession tabs and the rows, clearly apart from your steps. Point at the bar: it lights up. Click it: only the bar with a + and the count; click again: all back. Open a profession's tab, then "and N more on the way": the panel grows with it, your steps move down under it, and nothing runs over the window's bottom. **(unchecked)**
- [ ] (26.53.167) The arrows on those rows point down; point at one, then hold Ctrl. **See:** "it goes to the top of your steps below", and with Ctrl a line under the arrow. Click it: the step is at the top of your route, whose own arrows point up. Point at the ? at the top: both arrows, each with its words on a line of its own. Then the Flow Tracker, in a fight too: the same panel, fainter, and no harder to read over snow or sand. **(unchecked)**
- [ ] (26.53.166) With Stranglethorn Fever in your log and a few Gorilla Fangs, `/reload`. **See:** a step to get the missing fangs with your count, "Witch Doctor Unbagwa: hand in ... to call up Mokk the Savage", and the kill after it, "(after it's called up)"; a sign on the gorillas that drop them; the fangs kept "for your quest". Open his page without handing in: the number in the steps is the page's. **(unchecked)**
- [ ] (26.53.166) Hand in the fangs. **See:** the kill is first at once and stays first through the fight; the two other steps are gone. If Mokk gets away, they're back within about five minutes. **(unchecked)**
- [ ] (26.53.165) Picture Still. Target a mob for the step you're on, then one for nothing, then put a raid mark on each; then an elite. **See:** the (o) at the picture's upper right, the raid mark at its upper left (26.53.253); the face still to be seen; nothing at all on the one for nothing. On an elite neither hides the dragon's head, nor lies on the level. The name, the bars, the quest sign and its count don't move as you target and untarget. **(unchecked)**
- [ ] (26.53.164) With Picture on Still, target an easy mob, one of your own level, a hard one and a skull. **See:** the thin ring round its picture has the colour of its level (red for a skull), easy to tell and still thin. Then an elite and a rare one: the small dragon or star stands right beside the bars; targeted, the dragon is round the picture, with no ring, and bars, name and quest sign stay where they were. Go up a level with a target: number and ring change together. `/flow frames`, third column: a green and a red one, and an elite both ways. **(unchecked)**
- [ ] (26.53.163) `/reload`. In the chat line type `/flow plates`, a space, and press Tab. **See:** the line stays as it is, and chat lists on, off, config and numbers, with a few words each. Type `c` and Tab: `/flow plates config`; Enter: the window with the samples opens. Then `/flow plates numbers` and a space, Tab: none, target, all; `/flow frames scale` and a space, Tab: `<0.5-2>`; `/flow bind` and Tab: nothing more to type. Press the up arrow in an empty chat line to bring one back, and Tab again: it still answers. **(unchecked)**
- [ ] (26.53.163) `/flow zones off`, a space, Tab. **See:** the zones you can choose by name; the first letters of one and Tab write it out, a name with a space in it too. In a group, `/flow follow`, a space, Tab: the others' names. **(unchecked)**
- [ ] (26.53.162) With bags nearly full of things for the bank, the last quests on this side nearly done and a boat or zeppelin on the route, stand near a town with a bank, as Booty Bay. **See:** "Bank: put ... away" is on the route before the crossing, and the order of the rest is as it was. A profession trainer far off isn't on it: `/flow nav why` says it waits for the next town you pass with a trainer, after the crossing. In the diagnostics "--- off the route" has no "nothing noted why". **(unchecked)**
- [ ] (26.53.162) `/flow test crossings`, then `/flow test tracker`, with a crossing on your route and "Only this quest" used once before. **See:** 0 failed, and the bars under your Flow Tracker are as they were. **(unchecked)**
- [ ] (26.53.161) `/reload`, `/flow frames`, Picture Still. **See,** in the third column: level, dragon or star and raid mark at the left, the quest sign with its count and the (o) at the right, and your target's picture right beside the bars with its level in a round bubble at the lower right corner, easy to read. Nothing lies on anything in 3, 2, 1, in 6, 4, 2 or in Big. **(unchecked)**
- [ ] (26.53.161) Outdoors, target a mob of a quest of yours, an elite and a rare one, in a group too. **See:** the plate doesn't move as you target it; the quest sign stays where it was, over the share of threat and not on it. Stun or sheep a quest mob: that icon stands past the quest sign. A mob with a buff of its own shows it beyond the picture. "--- nameplates" says nothing of signs under the plate. **(unchecked)**
- [ ] (26.53.161, 26.53.286) With Questie in and its nameplate icon on, `/flow setup`. **See:** no row about Questie's icon. Turn "Enable Nameplate Quest Objectives" off in Questie: the row "Questie: its quest icon on nameplates" is there, off, and ticking it turns it on again. **(unchecked)**
- [ ] (26.53.160) `/reload`, then fight five or more mobs one after another, walk away until their nameplates are gone and come back; then pull several at once, and look at a friend's or a critter's nameplate between. **See:** every enemy has Flow's bars and its name, the tenth as the first, and whoever isn't Flow's has the game's whole. `/flow plates off`: the game's health bars and names on all of them; `on`: Flow's again. In the diagnostics "--- nameplates" says "given back" with a number that grows, and "slips of Flow's 0"; "--- problems" has nothing of `PlateOwn.lua`. **(unchecked)**
- [ ] (26.53.159) `/reload`, play a minute out of a fight, `/reload`, read the diagnostics. **See:** "--- places: the quest data" says "read to the end" with over 15,000 people, hundreds of vendors and repairers, and how long it took over how many frames; nothing under "passed over"; "--- problems" has no new lua error; "--- pauses" and the memory no worse. **(unchecked)**
- [ ] (26.53.159) In a town you've never traded in: right-click the arrow, "Nearest repair", then "Nearest vendor". **See:** somebody in that town, of your own side. A step in an elite camp says "Among elites", and the steps that wait for it have a reason that fits. **(unchecked)**
- [ ] (26.53.157) With a quest first on the route and a hearthstone or travel spell ready that crosses the sea, turn professions mode on, wait until the route shows it, and turn it off. **See:** within a second or two the same quest is first again; the cast isn't. `/reload`: still. The same with Auto, and with another order. In the diagnostics, "--- route changes" says "right after you stopped professions mode", and "--- broken promises" has nothing new. **(unchecked)**
- [ ] (26.53.156) `/reload`, `/flow frames`, tick Casting. **See:** every cast bar grows evenly, without jumps, the seconds ten times a second. Then the same on a real enemy that casts, outdoors and on a boss in a dungeon; "--- nameplates" in the diagnostics says under "cast bars" which way each ran. **(unchecked)**
- [ ] (26.53.156) In the same window, nothing clicked. **See,** in the third column: a soft dark patch behind the signs on the green sample, a round picture with the dragon round it, a big one with its words in the bars, and a big boss with the amount over the bar and the percent in it. None lies over the next. **(unchecked)**
- [ ] (26.53.155) In Flow Professions choose "Keep pace with my level" for First Aid with "Buy what's missing" ticked, and another aim for Cooking. `/reload` twice, then log out and in. **See:** both aims are still there, in Flow Professions and in the box under the profession's window. In the diagnostics "--- profession choices" says "set to pace ..., there at the last load" for First Aid, and `/flow problems` has no aim that "wasn't there any more". **(unchecked)**
- [ ] (26.53.154) With quests on both continents and "Finish each zone before leaving it" on (Flow menu, Order), `/reload` and open the Flow Router, then `/flow plan`. **See:** every step you can do, on both sides of the sea, in one list: the zone you're in, then zone by zone, and a row for each trip over, "Zeppelin to Undercity" or "Hearthstone to ...", with the steps over there after it. No "47 steps wait". The hearthstone is there once at most. **(unchecked)**
- [ ] (26.53.154) Do the steps of the zone you're in. **See:** the arrow stays in the zone until nothing of yours can be done there, whatever is ready over the sea; an errand or a step you put first goes through, and the route comes back. Then the next zone is the one the Flow Router had said. **(unchecked)**
- [ ] (26.53.154) Cross by the route's zeppelin, boat or hearthstone. **See:** the route stays on that side and goes on with the zone the crossing was for; it doesn't send you straight back. "--- broken promises" has nothing new of theme "crossing" or "zone". **(unchecked)**
- [ ] (26.53.154) Point at a hand-in in another zone than its quest was in. **See:** "It's handed in in ...: after the rest of ..., one trip with 2 others there." With a flight master there you haven't got: a step to learn it beside the hand-in. **(unchecked)**
- [ ] (26.53.154) With a quest's things in your bank that are needed over the sea. **See:** the step to take them out stands after the crossing, at a bank on the way there, and before the steps that need them. **(unchecked)**
- [ ] (26.53.154) Flow menu, Order, and Flow Settings, Finding your way. **See:** one row, "Finish each zone before leaving it", ticked if "Finish the selected zones first" or "Finish the area you're in first" was; neither of those any more. Untick it: the whole way is still listed, in the route's usual order. **(unchecked)**
- [ ] (26.53.154) After a zone is done, `/reload` and the diagnostics. **See:** in "--- zones", "the whole way: ... > ... > ..." and a line with the time: "finishing B after A (nothing of yours left there): ...". "--- pauses" and "--- turns" no worse than before; in a dungeon nothing planned. `tools\route-check.ps1`: no quest "over the sea" without a step. **(unchecked)**
- [ ] (26.53.153) `/reload`, `/flow frames`. **See:** no dark square anywhere. In the third column: a yellow 40, a gold dragon over 42, a silver star over 39, a silver dragon over 43, a skull, a raid mark left of a dragon, crossed swords with 3/10 and the (o), a quiet bag with 2/6, all of them together, one casting at low health with a thin light line on its bar, and a big one with its words in the bars. You can tell elite, rare and rare elite apart at a glance, in 4, 3, 2 too. **(unchecked)**
- [ ] (26.53.153) Click each Level, Gap, Size, Picture and Numbers, then Casting. **See:** every sample changes at once, nothing cut off or over something else. Still: a round picture with the dragon round it, the head inside the ring, the dragon looking away from the bars. **(unchecked)**
- [ ] (26.53.153) Outdoors, with a quest to kill and one to loot. **See:** the sign and your count on each mob they want, the (o) only on those of the step you're on; the count goes up as you kill, and the sign goes when it's full. An enemy with a buff of its own shows it left of the signs, not under them. With "Use these nameplates" off: the (o) over the plate with the skull or diamond and the count beside it. **(unchecked)**
- [ ] (26.53.153) Fight something that casts, a warrior with Execute or a paladin with Hammer of Wrath if you have one. **See:** the spell and its seconds in a bar between the name and the health, the health number still at the right end, and the spell lighting up as the health passes the thin line. A class without one has no line. **(unchecked)**
- [ ] (26.53.153) In a dungeon, a raid mark on an elite. **See:** the words in the bars, or no number where the game won't give it; signs clear of the enemies' buffs; no error. After it "--- nameplates" has nothing refused, or says what, and "left to the game" names the kind; "Blocked actions" is empty. **(unchecked)**
- [ ] (26.53.153) With the unit frames on, Flow Edit Mode, Ctrl + wheel over yours up past 125% and back. **See:** the amount and the percent go into the bar, and come out again; it stays where you put it. Your target is the largest from the start. **(unchecked)**
- [ ] (26.53.152) `/reload`, open Flow Quest Log with quests on both continents. **See:** three ticks side by side, This zone, By zone (on) and Worth dropping, no words cut off. By zone on, a sample: "- Eastern Kingdoms: 5", under it "- Stranglethorn Vale: 3 ... being finished" and its three quests on a dark ground, "- Badlands: 2" and its two on a lighter one, "- Kalimdor: 2" with the next zone dark again, then "+ Later: 12". At the left edge a thin bracket from Eastern Kingdoms to its last quest, another for Kalimdor, none at Later. The row under the mouse, and one picked from a step card, are plain to see on both shades. **(unchecked)**
- [ ] (26.53.152) Open Later and scroll a line at a time. **See:** no shade changes as it scrolls; a continent cut off at the top has its line coming in without a foot. Fold a zone: its heading keeps its shade; fold a continent: its bracket goes. Tick This zone: the quests of this zone, no bracket for a single continent. **(unchecked)**
- [ ] (26.53.152) Untick By zone. **See:** one list from the left edge, a sample: "Hand in  ...  Undercity", "Do now  ...  Desolace", "Do now  ...  Thousand Needles", "+ Later: 12": no headings above Later, the first rows in the Flow Router's order with hand-ins among them, the Zone column filled, the two shades row by row. `/reload`: still off. Sort by level in the Quest header: still off; tick By zone: the zones are back. **(unchecked)**
- [ ] (26.53.151) `/reload` outside with quests in your log, then log out and in. **See:** no FLOW, no dark patch and nothing spinning over the arrow; "Flow" and a grey line where its text stands, then, within a few seconds, the arrow on the step you were on, without swinging round or showing another step first. "--- logout and login" says "kept first". **(unchecked)**
- [ ] (26.53.151) `/reload` inside a dungeon, and once as a ghost. **See:** the dungeon panel in the arrow's place at once; as a ghost, the red arrow to your corpse at once. **(unchecked)**
- [ ] (26.53.150) `/reload`, open Flow Quest Log. **See:** the zone being finished on top, the other zones with something to do now or to hand in, then "Later: N", folded; no heading for a zone where nothing can be done now. Click Later: its zones, and why each quest waits. **(unchecked)**
- [ ] (26.53.150) With a quest too high or in a zone you haven't ticked: press Drop for now at the bottom of Flow Quest Log. **See:** Flow Drop for Now, two lines a quest, nothing cut off or over something else; one with progress unticked, with what you'd lose; your class's quest grey, with why it stays. Tick two that you don't mind losing and press the button, out of a fight. **See:** both leave the log with the one click, no "blocked" message, and a line in chat two seconds later; they stand under Dropped for now with what they wait for. **(unchecked)**
- [ ] (26.53.150) Tick the zone of one of them. **See:** within ten seconds "time for what you dropped", and a step to pick it up where it's given; taken again, it's gone from Dropped for now. Right-click the other: Take it again now, then Forget it. **See:** the step comes, then the row goes. **(unchecked)**
- [ ] (26.53.150) Finish the last thing to do in the zone being finished, or leave a zone. **See:** one line in chat with how many quests can wait; a click on [Drop them for now] opens the window and no error comes. Press No thanks, leave and come back: nothing is said again. **(unchecked)**
- [ ] (26.53.150) Hand in a quest that led you to a zone you haven't ticked, with auto accept on. **See:** its next part isn't accepted, unless it ends right there; the note "... has N quests for you. Tick it to start here"; the route doesn't send you to them. Leave and come back: no note. Hand in another there and click Quest here: the zone is ticked and its quests come. "--- dropped for now" in the diagnostics names any quest taken there, by whom and by which rule. **(unchecked)**
- [ ] (26.53.149) Take a flight of two minutes or more and type `/flow test` in the air. **See:** 0 failed, as on the ground; the arrow still says where you land and when, and the route is the one from there. Once more riding. **(unchecked)**
- [ ] (26.53.148) `/reload`, `/flow frames`. **See:** a window named Flow Unit Frames: the nameplates' choices at the left, the unit frames' at the right, and under the first two columns of plates five samples, You, Your target, Its target, Your pet, Your party, in the plates' own thin lines, each with its level. Click a size, Shaded, each Picture, each Health, and tick Casting. **See:** plates and frames change together; nothing cut off or over something else. `/flow threat config` closes and opens the same window. **(unchecked)**
- [ ] (26.53.148) Tick "Use these unit frames", target an enemy, a friend and yourself. **See:** the game's own frames go, Flow's come, with the level, elite sign or raid mark at the left and your health at the end of your name's line; a click on one targets it, a right-click opens its menu, and a click cast on it works. Your target's buffs stand above it and its debuffs below, not over its name while it casts. In Flow Edit Mode each can be dragged, and Ctrl + wheel sizes it. **(unchecked)**
- [ ] (26.53.148) In a fight: cast something, choose another size in `/flow frames`, untick and tick "Use these unit frames". **See:** your spell and its seconds in your name's line; the drawing changes size at once; the frames go and come when the fight ends, and a line in chat says so. "Blocked actions" is empty. **(unchecked)**
- [ ] (26.53.148) In a dungeon with the unit frames on and someone marking the enemies. **See:** your party's health moving, "Dead" for one who died, a party member out of reach faded; your target's level, dragon and mark as on its nameplate; health in numbers or at least the line. No error, and "Blocked actions" is empty after it. **(unchecked)**
- [ ] (26.53.147) Outdoors among enemies of several levels, an elite or a rare among them. **See:** each level's colour as in the game's own target frame; names and bars stay in place when you target one, hit it, or put a raid mark on it. The mark shows once, and goes when you take it off. **(unchecked)**
- [ ] (26.53.147) Choose Moving for your target's picture and change target ten times in a fight. **See:** each one's own picture, no stutter; "--- nameplates" in the diagnostics says how long the longest took to start. **(unchecked)**
- [ ] (26.53.147) In a dungeon, with a raid mark on an elite: **See:** level, dragon and mark as outdoors, or the game's own mark with Flow's signs under the plate; a boss has the skull; no error. After it "--- nameplates" says how many marks were hidden and how many left to the game, "Blocked actions" is empty, and your target's picture shows, still at least. **(unchecked)**
- [ ] (26.53.147) Untick "Use these nameplates", fight something in a group, `/reload`. **See:** the game's own plates with Flow's thin threat bar and your combo points under the health, as before 26.53.99; still so after the reload. Untick "Threat line" too: no threat bar. Tick both again in a fight: both back at once. **(unchecked)**
- [ ] (26.53.146) `/flow test click: Flow Planner`, on a character with many quests done and, once more, with Flow Planner opened before it. **See:** 0 failed both times. **(unchecked)**
- [ ] (26.53.145) `/reload`, play a few minutes, open Flow Quest Log's Zones view and pick two zones, then `/reload`. **See:** the zones fill in within a second or so; in "--- perf" the rows "class quests:", "places:", "dungeons: which quests", "dungeon levels:", "zones: what's left", "spells: what they use up", "dungeon pictures:" and "quest log:" each with a worst well under 16 ms, and no "after ClassQuests.lua". `/flow classquests` and the repair step as before. **(unchecked)**
- [ ] (26.53.144) Out of a fight, `/reload`, open your spellbook, point at the tab "Flow Click Casting" and click it once. **See:** the game's Click Casting window with your clicks (Options may flash by), the spellbook beside it, and a small Flow panel at their side, over nothing: "All your clicks cast your best ranks." in green, or the clicks that don't. No "blocked" message, and no red line in the panel. **(unchecked)**
- [ ] (26.53.144) In that window change one click: click a macro's icon in Flow's panel (or Take on a line), then the empty line, and press a free click on it. Press Save. **See:** the window and Flow's panel close, no "blocked" message; hold that click's keys over your own frame: the card says the new spell. Then `/reload` and open it again the same way. **See:** the change is still there. Wait 10 seconds, `/reload` once more, and "--- clicks" in the diagnostics says "opened ... by Flow's tab: clean, its Save is the game's own; a change went through" and "the last change saved there ...: still there". If it says "marked by" or "refused", open an issue with those lines. **(unchecked)**
- [ ] (26.53.144) Click the tab again with the window open. **See:** it closes, and asks first when you changed something without Save. Escape closes it all too. **(unchecked)**
- [ ] (26.53.144) Put an old rank of a spell on a click (from the spellbook, if yours shows lower ranks), Save, and open it again. **See:** "1 click doesn't cast your best rank:", that click, "Rank 3, not 4" and Take. Take, click its line, Save. **See:** all well again. The row about it in Flow Improvements opens the same with one click. **(unchecked)**
- [ ] (26.53.144) In a fight click the tab, and type `/flow clicking`. **See:** the panel alone, its button grey, "The game lets no add-on open this in a fight. After it, Flow can."; when the fight ends the button works. In the Flow menu, Windows, Click Casting: one click opens the game's window and the menu goes. **(unchecked)**
- [ ] (26.53.144) Afterwards open Options yourself, change a setting, close it, and fight something with your bars. **See:** nothing is blocked. **(unchecked)**
- [ ] (26.53.143) `/flow test`, to the end. **See:** Flow Self-Tests has "View to Copy" and "Reload", no third button; 0 failed. Once more with a quest's text open in the game's quest log: 0 failed. **(unchecked)**
- [ ] (26.53.143) With a quest in your log for something that drops all over the world (a writ for a potion you don't have), play for ten minutes, then `/reload`. **See:** in the diagnostics nothing new in "--- pauses" or "--- problems" named "gather: questie"; if there is, its slowest part names the quest and what it was at. Its step on the route has its spots and its mobs as before. **(unchecked)**
- [ ] (26.53.143) After a `/reload`, open the map on a zone with many steps, close it, finish a step, open it again. **See:** the lines along your paths within half a second, no stutter; walking with the map open, they don't jump between straight and bent. "world map (full redraw)" has no run over 50 ms. **(unchecked)**
- [ ] (26.53.143) After an evening, read "--- problems" and the lines with "!" in "--- perf". **See:** each long frame says "a clean-up of all add-ons' memory began with it" or "the time is its own"; "walked ways" says which stage was the longest. **(unchecked)**
- [ ] (26.53.142) A quest finished but for things in your bank, with its bank step skipped: find it in Flow Quest Log and point at it in the game's own quest list. **See:** it stands under the zone it's handed in, "... you skipped taking it out of your bank"; the hover says "skipped" at the thing and "waits: you skipped the bank step" at the hand-in. Bring the step back. **See:** the thing is "next, step N" and the hand-in a later number, the same numbers as in the Flow Router. **(unchecked)**
- [ ] (26.53.141) Open Flow Planner with quests started in several zones, on both continents. **See:** within a second or two each zone says "N started, M too hard", most first, the numbers as in Flow Quest Log grouped by place; pointing at one names them; the foot has the total. With "Finish selected zones" on, that zone's stop says "Being finished first: ..." as the Flow Router does. **(unchecked)**
- [ ] (26.53.140) Open the map with its quest list and point at a quest of yours; then the same quest on the objective tracker. **See:** "Flow's steps" beside the game's tooltip (on the tracker alone, Flow's only, under the quest's name): Start, each objective, Hand in with who, zone and distance, "next" on one, the Flow Router's numbers. It goes when the mouse does. Hold Ctrl: map spots, XP. Once in a fight. Then `/reload`: "Blocked actions" is empty, and "quest text" in the diagnostics says both were heard. **(unchecked)**
- [ ] (26.53.140) Read a Craftsman's Writ, or open any quest at a giver, and don't accept. **See:** "Hand in: who, zone, how far. Point here for all its steps." over the quest window; pointing at it lists them. Close it and talk to a vendor: the line is gone. **(unchecked)**
- [ ] (26.53.140) Open Flow Quest Log and point at quests, one far above your level among them. **See:** the steps in the panel at its foot, all inside the window, and why one isn't on your route. **(unchecked)**
- [ ] (26.53.139) With "Special Deliveries" at 1/3 and writs in your bags or log, `/reload` (press x back first if "Only this quest" is on). **See:** no step to Ash'alari, Dokimi or any other customer, nothing to buy for a writ, and no crossing waits; the locked step says "left to you: ...", with each writ's cost and customer. **(unchecked)**
- [ ] (26.53.139) Right-click that locked step, "Add to my custom route". **See:** within some seconds steps to buy the cheapest writs and what they ask for, each at 1g or less, then their customers; nothing at Dokimi before all are done. Take it off again: they go. **(unchecked)**
- [ ] (26.53.139) Point at a writ. **See:** one line with its customer, what it asks for and what it sells for; more with Ctrl. Read it with auto accept on. **See:** its quest isn't taken, and the line over the action bars says why. **(unchecked)**
- [ ] (26.53.139) Open the auction house with a writ you don't want. **See:** it's among the things to post when it sells for more than a vendor pays. **(unchecked)**
- [ ] (26.53.138) With "Finish selected zones" off, steps in one far place here and many over the sea, open Flow Planner. **See:** that place stands once, before the crossing or after it, not on both sides. **(unchecked)**
- [ ] (26.53.137) A quest finished but for things in your bank, its hand-in far away and other steps near you. **See:** "Take N X out of your bank: the quest is finished, hand it in to Y in Z" stands right before you leave for it, not first; at a bank before that, Flow Banker's Withdraw leaves them in and their tooltip says "it comes out when your route goes to where it's needed". When the step is next, Withdraw takes them out. **(unchecked)**
- [ ] (26.53.137) Skip that step, then open a bank, `/flow tidy` and Flow Quest Log. **See:** none of them asks for the things; the quest reads "ready to hand in ... you skipped taking it out of your bank". "Take its things out of the bank again", in its text and on its right-click menu, brings the step back. **(unchecked)**
- [ ] (26.53.136) A minute after the first `/reload`, point at Manual: Mageweave Bandage with Ctrl held. **See:** about 48.9s for your own side, 1.95g for the neutral house; the log has "price(s) read at the neutral house by the Crossroads ... moved". **(unchecked)**
- [ ] (26.53.136) Open the auctioneer at the camp by the Crossroads. **See:** the line under the views says "Neutral house" (26.53.173); the log says "auction house: Neutral (the auctioneer's faction: not said". Then open your own city's. **See:** the line says "Horde house", and the log "Horde (the auctioneer's faction: Horde". **(unchecked)**
- [ ] (26.53.135) With a recipe in your bags that your skill can't learn yet (Manual: Mageweave Bandage, First Aid under 210), `/reload` and open an auction house. **See:** no step to buy it, and it isn't on Flow Auctions' list; the Flow Crafting Plan says "you have the recipe". **(unchecked)**
- [ ] (26.53.135) Buy a recipe or material your route asks for and walk to the mailbox. **See:** the step turns to "Take ... out of your mailbox", and is gone once it's in your bags. **(unchecked)**
- [ ] (26.53.134) Click a quest of yours with two or more objectives in Flow Quest Log. **See:** Flow Quest Text beside the list and no Flow Quest Line; after each open objective "step N", the number that step has in the Flow Router, or "waits: ..."; point at one: the step's words and the whole reason. **(unchecked)**
- [ ] (26.53.134) With the map closed click an objective that is a step. **See:** the map opens on its zone with the step lit. With the map open on another zone: it turns there. In a fight: it says to press M. **(unchecked)**
- [ ] (26.53.134) Under the objectives, click another quest of the quest line, then "Open its quest line in a window of its own". **See:** that quest in the same place; then Flow Quest Line. Scroll a long quest: no line over another, and the lit bar stays inside the panel. **(unchecked)**
- [ ] (26.53.130) After an evening with bag changes and a post at the auction house, `/reload` and read "--- problems". **See:** no new "bags: the route's keep list ... while you played"; if there is one, its slowest part is most of the time it took, "in N pieces". **(unchecked)**
- [ ] (26.53.132) `/reload`, then `/flow plan`. **See:** the Flow Router's steps on the right as before the update, the first one the arrow's; on the left Quests, Dungeons and Zones ticked as in the Flow menu. If you had ticked things there before: "From your earlier plan" with their names, and none of them on your route yet. "Tick them on your route", then Undo. **See:** on the route, then off it and offered again. **(unchecked)**
- [ ] (26.53.132) Tick and untick a dungeon, a zone, "New quests" and Auto. **See:** the list on the right, the arrow and the Flow Router follow within a second or two, no stutter; the Flow menu has the same ticks; Undo takes each back, one by one. Once in a fight. **(unchecked)**
- [ ] (26.53.132) Find a quest by name in a zone you haven't ticked, and tick it. **See:** its pick-up step on the route, "You added its quest by name" on its card; it stays with Auto on, and goes when you untick it. **(unchecked)**
- [ ] (26.53.132) With a custom route on, open Flow Planner. **See:** its lines on the left, and that quest kinds and zones wait. Take a line out, add a dungeon, clear it, then Undo three times. **See:** the custom route as it was. **(unchecked)**
- [ ] (26.53.131) After an evening with bag changes and a post at the auction house, `/reload` and read "--- problems". **See:** no new "bags: the route's keep list ... while you played"; if there is one, its slowest part is most of the time it took, "in N pieces". **(unchecked)**
- [ ] (26.53.130) "Only this quest" on one that waits for something (materials you haven't got, a level, a quest you can't take yet). **See:** the window and chat say what it waits for within a few seconds; one step with those words is on top of the arrow, Flow Router and Flow Tracker and nothing else is on the route; materials: the arrow goes to an auctioneer. Get what's missing. **See:** "... can go on now." and its own steps. **(unchecked)**
- [ ] (26.53.130) "Only this quest" on a quest across the sea. **See:** within ten seconds the zeppelin or boat is the step, never "Flow doesn't know where to go". **(unchecked)**
- [ ] (26.53.129) In Thunder Bluff, First Aid on "Push to the cap" with buying ticked and neither manual bought, look at the route and point at both steps. **See:** one step for each manual, both at the auction house, Heavy Silk first; the tooltip names the vendor in Dustwallow Marsh and about what it asks. Open the auction house: Flow Auctions lists the same two. **(unchecked)**
- [ ] (26.53.129) The same steps while you're in Dustwallow Marsh, near the vendor. **See:** "from a vendor in Dustwallow Marsh", both, with the auction house's price in the tooltip; walking about, a step doesn't change from one to the other and back. **(unchecked)**
- [ ] (26.53.129) `/reload` a minute or two after a login, and read "--- buy steps" in the diagnostics. **See:** "an hour counts as" with what your zones brought this week, and each thing's two ways with price, minutes and the choice; "--- pauses" has no long frame named "what your time brings". **(unchecked)**
- [ ] (26.53.128) Right after starting the game (not a `/reload`: the names are kept over one), look at the steps that buy something, Flow Crafting Plan (`/flow craftplan`), Flow Auctions' Market view and Flow Banker's Prices. **See:** names everywhere, at most "an item" or "a recipe" for a second, never "item" and a number. **(unchecked)**
- [ ] (26.53.127) `/flow test`, whole, then play for a quarter of an hour, open Flow Improvements a few times and `/reload`. **See:** in the diagnostics "--- problems" has no new "Flow Improvements: one run took ... while you played"; "--- perf" has it under "longer, but not while you played" with "(a self-test)"; "Flow Improvements, the longest piece of a frame each" has nothing over about 8 ms. **(unchecked)**
- [ ] (26.53.126) With "Finish selected zones" on (Flow menu, Order), several zones ticked and quests started in more than one, `/reload` and open the Flow Router. **See:** "Finishing <zone>: N quests to go, M too hard for now, then <zone>", N as Flow Quest Log has it for that zone; no quest to pick up in a zone where you have nothing started: those are under "new quests for later". **(unchecked)**
- [ ] (26.53.126) The same with that zone over the sea and new quests near you. **See:** the hearthstone, boat or zeppelin comes after what you started on this side that isn't far, and before every new quest; its card says why. **(unchecked)**
- [ ] (26.53.126) In that zone start casting your hearthstone, break it off, start again. **See:** one line in chat, "Leaving <zone> with N quests you can do now.", only the first time. Then a long flight to sell or train, the route's own next step. **See:** "on an errand", and after it the route leads back. **(unchecked)**
- [ ] (26.53.126) Do the last quest there that you can do. **See:** the next zone's name in the Flow Router, no jumping between two zones on the way; "--- zones" in the diagnostics says why that one and which new quests were held. **(unchecked)**
- [ ] (26.53.126) Untick "Finish selected zones". **See:** your route as it was before this version. **(unchecked)**
- [ ] (26.53.125) With a custom route on, right-click a quest in Flow Quest Log, "Only this quest". **See:** the panel under the list and the chat say where to go first; the Flow Tracker, Router, map and arrow have that quest's steps and no other; the bar reads "Custom route: only <quest>   x back". Press the bar. **See:** your custom route is back, with what you had put first. **(unchecked)**
- [ ] (26.53.125) The same from Flow Quest Line's button, a quest step's right-click in the Flow Router, on the map and on the arrow, and the line under a quest found in Flow Planner. **See:** the same words, and "Back to my usual route" there while it's on. **(unchecked)**
- [ ] (26.53.125) In the game's quest list right-click a quest. **See:** "Flow: Only this quest" at the bottom. Press Focus. **See:** Flow says "Custom route: only ...". Then take another quest, make progress on one, `/reload`: your route stays. If nothing happens, `/reload` and look at "--- only this quest" in the diagnostics. **(unchecked)**
- [ ] (26.53.125) Open a quest's text in the game's quest log. **See:** a tab "Only this quest" on the map window, left of "Flow Dungeon Map", over nothing. No "blocked action" after using it and the menu, in a fight too. **(unchecked)**
- [ ] (26.53.125) Hand that quest in. **See:** "... is done. Your usual route is back." once, within a few seconds. **(unchecked)**
- [ ] (26.53.124) In Flow Planner move the third stop to the top with its arrow, then drag another. **See:** the list, the arrow, the Flow Router and the map change within a second; the route says Custom route; the rest is in Flow's order. Press Undo twice. **See:** the route as it was. **(unchecked)**
- [ ] (26.53.124) Try to move a dungeon over the quest you take for it, and a step across the sea over its boat. **See:** it stops there, and the orange line says why. Skip a stop for 30 minutes, then Bring back its steps. `/reload` with an order of your own. **See:** it's still there. **(unchecked)**
- [ ] (26.53.124) With an order of your own, fill your bags near a vendor. **See:** the vendor comes first, then your order goes on. **(unchecked)**
- [ ] (26.53.123) Open the world map on Kalimdor, leave it open and type `/flow test zoomed out`. **See:** 0 failed; with "Clean trail on the world map" on, each zone's mark is a number, and pointing at one says its zone and how many steps. The same with it off: the words stand beside the marks. **(unchecked)**
- [ ] (26.53.122) With a quest that still wants a crate filled, and cloth or herbs your crafting plan counts on, `/reload`. **See:** the crate's step says "... to spare, N more are for First Aid" (or your craft), the Flow key doesn't fill it with those, and a crate herbs fill has a price in its reason, not "no price is known". **(unchecked)**
- [ ] (26.53.121) Open Flow Planner (`/flow plan`) beside the Flow Router. **See:** the same steps in the same order, gathered by place; the first is the arrow's; the words over the list say whose order it is; no Start button. Open each stop, and go through the reasons: none wrong. Close it. **See:** the route is as it was. **(unchecked)**
- [ ] (26.53.121) With Flow Planner open, finish a step, skip one from the Flow Router and turn Auto on and off. **See:** the list follows within a second or two, no stutter; "Skipped steps" has the skipped one with when it's back, and Bring back puts it on the route. The minutes at the end are about right, or not there. **(unchecked)**
- [ ] (26.53.120) `/flow test`; at the end press View to Copy, the one button for the results (26.53.143). **See:** Flow Copy with all of it selected and "Selected. Press Ctrl+C."; the first line has the version and when the run ended. Press Ctrl+C. **See:** green, "Copied: N lines". Paste it outside the game. **See:** the same text, N lines. **(unchecked)**
- [ ] (26.53.120) With Flow Copy open, click on the ground, or open the chat with Enter. **See:** "The keyboard has left the text. Click it, then press Ctrl+C." Click the text. **See:** all selected, "Selected ..." again. Press an arrow key. **See:** "Nothing is selected ..."; "Select all" puts it right. Drag over a few words, Ctrl+C. **See:** "Copied: the part you selected". **(unchecked)**
- [ ] (26.53.120) `/flow report`, "Select a web address", Ctrl+C. **See:** "Copied: the web address", and it pastes into your browser. No "blocked" message anywhere. **(unchecked)**
- [ ] (26.53.120) Leave the results open and type `/flow test` again. **See:** Flow Copy says "Old results: another run has begun." and keeps its text while the tests run. **(unchecked)**
- [ ] (26.53.119) With two sealed crates in your bags and "You're Hired!" at 1/3, `/reload`. **See:** its step says "hand in 2 sealed crates to Dokimi", nothing asks for cloth, herbs or a crate to fill, and the quest's own turn-in comes right after. Point at the step: which crates, and that each is a hand-in of its own. Point at a sealed crate in your bags: "Hand it in to Dokimi for You're Hired!". The empty crates say what they'd sell for. **(unchecked)**
- [ ] (26.53.119) At Dokimi with auto turn-in on, open "A Sealed Crate" from the list if Flow doesn't. **See:** Flow presses it through; the quest goes to 2/3; the second the same way (Flow may open that one itself), then "You're Hired!" is handed in. No third crate goes. With auto turn-in off, or Ctrl held: all of it is yours to press. **(unchecked)**
- [ ] (26.53.119) `/reload` after that, then "--- crates" in the diagnostics. **See:** both sealed crates learned as counted (or "handed in, and not counted": then open an issue), and "the game's words for hand-in ...". **(unchecked)**
- [ ] (26.53.119) Fill a crate, then `/reload`. **See:** "--- crates" says "... went from your bags ...: filled, it made Sealed ...", with the seconds between. **(unchecked)**
- [ ] (26.53.118) Alt + click an item seen many times. **See:** the prices right of the chart, whole and inside the window, the last date not under them. Hold Ctrl and scroll up over the empty chart, then with the mouse on a dot, then on a mark of yours. **See:** closer each time, the newest look staying at the right edge, the line coming in from the left edge, dates turning into hours, no label twice, nothing outside the dark plot. It stops with three looks of a house left. Down: all of it again. **(unchecked)**
- [ ] (26.53.118) Over the chart, scroll without Ctrl, before and after zooming, and once after letting Ctrl go. **See:** the camera moves (or what you bound to the wheel), the chart doesn't. Zoom in and Alt + click another item: all of its time. **(unchecked)**
- [ ] (26.53.117) Open Flow Quest Log on a zone with few quests, pick something in the What header, and type "way" (or a word of an objective of yours) in Find. **See:** every quest with it, in your log first, then "Not in your log: ..." with the others filling in within some seconds, each with where it matched; the two ticks gone, "With my filters (...)" in their place. Tick it: only what the filters let through. Escape: the list as it was. **(unchecked)**
- [ ] (26.53.117) Search for a word of a quest's text, a person's name, an item a quest gives, a zone. **See:** each finds its quest. Type fast: no stutter; `/reload`, and "--- pauses" names no "quest search". **(unchecked)**
- [ ] (26.53.117) The same words in Flow Planner's box. **See:** the same quests, with where they matched, and the tick puts one in the plan. **(unchecked)**
- [ ] (26.53.115) Put a craft on "Push to the cap" with "Buy what's missing at the auction house" ticked, then `/flow test`, whole. **See:** 0 failed; afterwards Flow Professions still has your choices, and your bags' icons and profession steps are what they were. **(unchecked)**
- [ ] (26.53.114) Type `/flow copy`, open Flow Key Bindings (its tab on the spellbook), hover a button and press a free key. Then click in Flow Copy's text: Ctrl+A, Ctrl+C, and paste it outside the game. **See:** the text is there; Flow Key Bindings says "You're typing in a text box ..." and has no change for A or C. Escape: Flow Copy closes, Flow Key Bindings stays with your change. Hover a button and press a key: it's listed. Escape again closes it. **(unchecked)**
- [ ] (26.53.114) With Flow Key Bindings open, click in the spellbook's search box (or the chat's text box), put the mouse over an action button and type a few letters, then Escape. **See:** the letters in the box, none bound; Flow Key Bindings is still there. **(unchecked)**
- [ ] (26.53.114) Set a key in Flow Buttons, Flow Look, Flow Settings and on a new spell's card, once in a fight. **See:** the first key you press is taken, as before. **(unchecked)**
- [ ] (26.53.113) Hold Shift, Ctrl, Alt, and two of them, over a party frame or your own. **See:** the card's dark ground goes past the longest spell by as much as it begins before "LMB", and is as deep under the last icon as over the first; the button and the spell are level with the icon; right the first time after a `/reload`, and when a longer spell comes. **(unchecked)**
- [ ] (26.53.112) Right-click a step on the map, in the Flow Router, in the Flow Tracker and on the arrow. **See:** one "Skip this step" with a pull-out (Until cleared, For 30 minutes, For 2 levels), its words white like the lines beside it, and no "Hide this step" or "Later: ...". Bank, trainer or repair step: "Not here: use another" right under it. **(unchecked)**
- [ ] (26.53.112) Click each of the three on a step you don't mind losing. **See:** the route moves on; the first says nothing, the others say in chat when it's back. "Show skipped steps" at the end of the Flow Router's list has all three, a click there clears one, "Clear all skips" in the route menu the rest. `/flow nav skipped` lists them. What you had hidden before the update is still on that list. **(unchecked)**
- [ ] (26.53.111) Point at something you've seen at both auction houses (Silk Cloth), away from a neutral town, then with Ctrl. **See:** "Auction (Horde): ..." (or Alliance) under the game's Sell Price and nothing of the neutral house; with Ctrl "Auction (Neutral): ..." right under it, and below, every auction line begins with its house. **(unchecked)**
- [ ] (26.53.111) The same in Booty Bay, on the dock, at the auctioneer with the window open, and again just after closing it; then in Grom'gol. If you pass there, in Gadgetzan and Everlook. **See:** both lines without Ctrl in the town, your own side's always first; one line in Grom'gol. **(unchecked)**
- [ ] (26.53.111) Alt + click an item seen at both houses, then one seen at only one. **See:** an orange and a violet line, each with its name at its end, nothing over anything else; the words above say whose they are and don't touch the chart; pointing at a dot names the house; your posts have a ring in their house's colour. With one house one line, still named. **(unchecked)**
- [ ] (26.53.111) In Booty Bay press Read prices and close the window while the bar runs, then `/reload` and the diagnostics. **See:** no stutter at the close; "--- pauses" has no long frame then; at your own side's house the prices are your own side's. **(unchecked)**
- [ ] (26.53.110) In Booty Bay open one auctioneer, then the other a few steps away. **See:** the same line with both, "Neutral house: keeps 15% of a sale, ..." (the words are 26.53.173's: the first box of this part). **(unchecked)**
- [ ] (26.53.110) With things to list and the route's auction step leading to Booty Bay, click the step. **See:** its card says "Neutral house: keeps 15% of a sale, ..."; "Horde house: keeps 5% of a sale" (or Alliance) when it leads to your own side's (26.53.173). **(unchecked)**
- [ ] (26.53.109) Buy a recipe you can learn (or the book for your next profession tier) while another step is first, bags open. **See:** the (o) on it within a second, no bank icon; its tooltip ends with "Use it now ..."; read it, and the next one, or nothing, has the mark, no reload. **(unchecked)**
- [ ] (26.53.109) Carry a recipe your skill is too low for and one you know. **See:** no (o) on either; `/reload`, and "--- use now" in the diagnostics names both with why. Raise the skill far enough: the (o) comes. **(unchecked)**
- [ ] (26.53.109) At a bank with a book or recipe you can read now. **See:** in Flow Banker, Deposit, it stays with you, and pointing at it says why; click it ("put it in the bank") and Deposit takes it. **(unchecked)**
- [ ] (26.53.108) Right after a login, with materials for a dish in your bank, put the bank step on your custom route. **See:** real item names in the step and in the custom route's line within a few seconds, no "item 3685". **(unchecked)**
- [ ] (26.53.107) With a craft's materials in your bank and none in your bags (clams or eggs for Cooking), profession steps "On the minimap only", and a quest to hand in where a bank is, look at the Flow Tracker's professions line, the Cooking tab in the Flow Router and the route. **See:** "Bank in <town>: take out ..., then cook ..." in each, never "Cook ..." alone, no campfire on a Flow button; on the route one bank step in that town, after the steps on the way there, and the arrow stays on the step you were walking to. **(unchecked)**
- [ ] (26.53.107) Open that bank. **See:** Flow Banker's Withdraw lists the same things and counts as the step; no cloth for a bandage you haven't learned. Take them out: the lines say "Cook ..." within a few seconds, where you stand if you carry wood and flint. **(unchecked)**
- [ ] (26.53.107) In Booty Bay open the banker and then an auctioneer, `/reload`, and the diagnostics, "--- craft bank" and the places with more than one service. **See:** Viznik Goldgrubber "both stand there: used"; each place that names a craft, with what it waits for. **(unchecked)**
- [ ] (26.53.106) At a vendor, sell two stacks by hand of something Flow keeps (a cloth for First Aid). **See:** within a few seconds one line in Flow Seller, under what was sold: "You sold 2 x 20 ... Just this once.", with "Always sell it"; nothing in chat. Click it: "From now on Flow always sells ..." and "Undo". Click Undo: the first line again, and Seller overrides doesn't have it. Close the vendor and open it: no line. **(unchecked)**
- [ ] (26.53.106) Sell a grey thing by hand, and something from Flow Seller's own list. **See:** no line. Fold Flow Seller and sell a stack it keeps: one line in chat. Buy it back: "From now on Flow never sells ...". **(unchecked)**
- [ ] (26.53.106) In Flow Banker, Deposit, Shift-click a thing a vendor buys. **See:** "From now on Flow always sells ..." over the grid with "Undo" at its right, no word running into the button or the first row of slots; Undo brings the usual words back. `/reload`, and "--- sell choices" in the diagnostics says the click and when. **(unchecked)**
- [ ] (26.53.105) After an evening's play, `/reload` and the diagnostics, "--- problems" and "--- perf". **See:** if "status icons (1/s)" or "arrow + minimap (2/s)" is there with a hitch, its slowest part is an icon's name (repair, camp, sleepingBag) or starts with "the way:", never "the way there". **(unchecked)**
- [ ] (26.53.104) Carry a healing potion. In Cat Form (or any class, no form) let one enemy bring you down until the game's red low-health warning comes. **See:** the potion on the icon at once, with its press, and it stays until you drink it; you're still a cat, and it isn't shown again in that fight. **(unchecked)**
- [ ] (26.53.104) Alone, pull three enemies and cast no heal. **See:** first your class's advice, and once you're badly hurt and a heal was up for 3 seconds, the potion, before the warning; not drunk, it goes for 12 seconds. With two on you it waits for the warning. **(unchecked)**
- [ ] (26.53.104) Cast War Stomp (or another spell with a long wait) in a fight with several on you. **See:** it isn't suggested again until it's back. **(unchecked)**
- [ ] (26.53.104) After a death with a potion left, "[death]" in the diagnostics (developer mode: chat). **See:** the first line names the potion, how many, and the press that drinks it. **(unchecked)**
- [ ] (26.53.104) Fight Kurzen's men in Stranglethorn (their shield hurts whoever hits it), then `/reload`. **See:** "--- emergency heals", the line "an enemy's own effects in a fight": named (Flow can warn of the shield then) or hidden. **(unchecked)**
- [ ] (26.53.102) Out of a fight with nothing targeted, take Thorns off (or another buff of yours) and watch its button for a minute without pressing. **See:** it comes up and doesn't go once. With a druid or rogue, hide: **see** it go once and stay away; `/reload`, and "buttons up" says "nothing due: Thorns waits: you're hidden", "what's missing" the same. **(unchecked)**
- [ ] (26.53.101) `/flow threat config`: click None, My target and All enemies, and tick Casting. **See:** on the brighter samples "1.24K/2.01K" at the right end of the name's line and "82%" beside the threat bar; with All, a small grey percent on the others; while casting the seconds in that place. No number cut off, none over the words beside it. **(unchecked)**
- [ ] (26.53.101) Slim nameplates on, fight alone and then in a dungeon. **See:** your target's health falls in steps you can read and matches the game's target frame, rounded down; the name doesn't move; another target has its number at once. In a dungeon the same, or no number at all. **(unchecked)**
- [ ] (26.53.101) After that dungeon, `/reload` and the diagnostics, "--- nameplates". **See:** "hidden health written" above 0 and "refused 0", "shortened by: Flow's three digits". **(unchecked)**
- [ ] (26.53.101) Flow Unit Frames and Flow Meters in a dungeon fight. **See:** your health as "1.24K / 2.01K" where there was no number before, inside the bar beside the name; the meters say "1.23K", "45.6K". **(unchecked)**
- [ ] (26.53.103) With First Aid at 201 and Silk Cloth in your bags, `/flow materials`, then a vendor. **See:** "keep 72" for Silk Cloth, for Heavy Silk Bandage, "40 more while you have only ... Mageweave Cloth"; Flow Seller leaves all your silk. "--- prof plan" and "--- materials" in the diagnostics: no material the plan takes is spare. **(unchecked)**
- [ ] (26.53.100) In Travel Form (any class: whatever form or mount you travel in) target an enemy and press button 1's key. **See:** auto attack goes on, the button stays, grey, "Leave Travel Form to cast", the badge lit beside it. Click the badge three times. **See:** off, on, off, the badge dim or lit each time, and nothing goes away or flickers. Then the same with the key after a click that stopped it: it starts again. **(unchecked)**
- [ ] (26.53.100) The same in Cat Form, Bear Form, no form and mounted, and with a second class. **See:** button 1 is up as long as the enemy is targeted, and a press casts the spell it shows. **(unchecked)**
- [ ] (26.53.100) Pull something from a distance and walk up to it. **See:** no line along the top of the buttons until you're in reach, then it fills with each swing; step away: gone. Point at the badge: it says what the line is. "swing timer:" in the diagnostics says how often the game told whether you're in reach. **(unchecked)**
- [ ] (26.53.100) In a fight, button 2 docked under button 1 and not, with the small icons on the left and on the right. **See:** the crossed swords on the top left corner, big enough to see, over none of the words or the countdown. **(unchecked)**
- [ ] (26.53.100) Out in the world, stand still, right-click Mark of the Wild (or another buff of yours) off and wait half a minute. **See:** its button comes up within two seconds and stays until you cast it. Ride off without casting it. **See:** it's still there (since 26.53.296). **(unchecked)**
- [ ] (26.53.99) `/flow threat config`: click each size, Dashes and Dots, tick Casting and Threat in numbers. **See:** all twelve samples change at once; the lines are even, none missing, at every size; the spell and its seconds fit the line; no words run into the next column. **(unchecked)**
- [ ] (26.53.99) Tick "Use these nameplates" beside a few enemies, then walk about, change target, move the mouse over them. **See:** only Flow's lines: no second name or health bar behind them, not for a moment; clicking one still targets it; raid marks, quest marks and your debuffs still show. Untick it. **See:** the game's nameplates at once, as they were. **(unchecked)**
- [ ] (26.53.99) Fight casters with them on, alone and in a dungeon. **See:** the spell's name in the name's line, seconds counting down, amber or grey, and the name back when it's over or interrupted. A boss, a player and a friend keep the game's nameplate. **(unchecked)**
- [ ] (26.53.99) After a dungeon with them on, `/reload` and the diagnostics. **See:** "Blocked actions" empty; in "--- nameplates" no "why:", few parts "showed again" (many: the game puts one back in a way Flow doesn't know), and whether hidden shares and seconds could be written. **(unchecked)**
- [ ] (26.53.98) Right-click Cooking's step or tab, or open "My other professions". **See:** under "Aim" the three from the box under Flow Cooking and "Not now: keep nothing for it", the one in use marked, and the buying tick greyed at "Use what I carry". Choose "Keep pace with my level". **See:** the buying tick can be ticked; the menu stays open. **(unchecked)**
- [ ] (26.53.98) With Flow Cooking open, choose an aim in the box under it, then look at Cooking's button in `/flow professions`; choose another there. **See:** each says what the other was told, at once; the box looks as it did before this version. **(unchecked)**
- [ ] (26.53.98) `/flow professions`. **See:** "aim" over the crafts and the secondary ones, the buttons' words fit ("Pace, buy"), and nothing says "as I go". A craft that was on "Level it fast" says "Cap, buy". **(unchecked)**
- [ ] (26.53.98) First Aid on "Keep pace with my level" with the buying tick on, behind your level. **See:** what's to buy reaches your level's skill and no further; "Push to the cap": all the way. **(unchecked)**
- [ ] (26.53.97) Tick "Finish each zone before leaving it" and walk to a step 1000 yards off, past quests to pick up. **See:** the arrow stays on that step all the way; once it's done, the quests around you come first. **(unchecked)**
- [ ] (26.53.97) After an evening's play, `/reload` and the diagnostics. **See:** each change of first step has a line "keep-first rule: ..."; no way "from" and "to" the same place; "--- broken promises" has nothing of theme "other". **(unchecked)**
- [ ] (26.53.96) Focus on Fishing (or tick it in Professions mode) and open its step's card. **See:** "Best to level", "Best catch" and "Also to level", each with how far and why; the arrow leads to the first (after the training step, if that's nearer). No Shiny Bauble step when the card says nothing should get away. **(unchecked)**
- [ ] (26.53.96) The Fishing tab at the top of the Flow Router. **See:** the same places above the zone's fish. Click another one. **See:** its name turns green and the Fishing step goes there; click it again: back. Stop professions mode. **See:** they're gone. **(unchecked)**
- [ ] (26.53.96) Fish about 25 casts in one place, let one bobber go, click one too early, then `/reload`. **See:** in the diagnostics, "professions mode", a line "casts in zone ..." with those numbers; "got away" above 0 if the game said a fish did, and few "broken off". The card then says "none of 25 fish got away there" (or how many did). **(unchecked)**
- [ ] (26.53.96) With a lure in your bags, fish where the card says nothing gets away. **See:** the fishing button doesn't offer the lure. In water above your skill it does. **(unchecked)**
- [ ] (26.53.95) `/flow profchoice` before the update if you can, then `/reload` and again. **See:** each profession does what it did: nothing newly bought, nothing newly sold at a vendor. **(unchecked)**
- [ ] (26.53.95) Right-click Herbalism's tab in the Flow Router. **See:** "Focus on Herbalism", "Keep herbs for Alchemy" ("(for later)" without Alchemy), one grey line, then "My other professions" and "How profession steps show" with the way in use beside it; nothing says "What to do with". Tick and untick the herbs. **See:** the tick stays where you put it, the menu stays open, and herbs in your bags turn kept, then for sale. **(unchecked)**
- [ ] (26.53.95) Under "My other professions", Fishing: untick "Keep fish for Cooking". **See:** the Flow Seller offers raw fish; meat is still kept. Tick it again. **(unchecked)**
- [ ] (26.53.95) There, click "Focus on Fishing". **See:** the route is fishing only and the entry is ticked; click it again. **See:** your usual route. **(unchecked)**
- [ ] (26.53.95) In "How profession steps show" choose "A small arrow of their own", then "On the minimap only". **See:** Docked, Free and the name's rows appear, then go, the menu growing and shrinking with no gap or overlap. **(unchecked)**
- [ ] (26.53.95) With a craft whose gathering profession you don't have: its button in Flow Professions. **See:** the aims, and the line that keeping pace or reaching the cap buys its materials, before you choose; nothing was bought by itself. **(unchecked)**
- [ ] (26.53.95) Left-click a row under "On your way", in the Flow Router and in the Flow Tracker, and the professions' line. **See:** a menu, "Only go here" and "Do this first" first, no "Open it"; the right click has it. A numbered step still opens its card. **(unchecked)**
- [ ] (26.53.94) Have a friend send you a piece of gear and a stack of something; leave an unsold auction in the mail too. Take all of it at once, wait two seconds, and point at each in your bags. **See:** "Sent by" and the name, "Came back from the auction house unsold, today", without Ctrl; the letter's other things right too. **(unchecked)**
- [ ] (26.53.94) Take one letter's item and shut the mailbox at once. **See:** its line is there all the same. **(unchecked)**
- [ ] (26.53.94) Loot a green that binds when equipped, some cloth and a herb. **See:** the green says whom you looted without Ctrl; the cloth and the herb only with Ctrl. The same after a dungeon, for what you looted in it. **(unchecked)**
- [ ] (26.53.94) Hand in a quest with a reward, buy something from a vendor (also 32 of it at once), trade with a friend, make something. **See:** each says so (with Ctrl, unless it binds when equipped). Something you had before this version: no line. **(unchecked)**
- [ ] (26.53.94) After that, `/reload`, then "--- how you got it" in the diagnostics. **See:** the kinds counted and no names; "said which copy they show" is well over 0 (0 means the game doesn't tell, and gear has no line). **(unchecked)**
- [ ] (26.53.93) `/flow threat config`, with Flow Unit Frames and Flow Meters on the screen: pick Shaded, then Flat, under "Bars". **See:** the samples, your unit frames, the meters and Flow Top Bar's strips all change at the click, each in the colour it had; the threat bars in front still end where they did. **(unchecked)**
- [ ] (26.53.93) The same choice in Flow Settings, On your screen, "Bar style", then `/reload`. **See:** the same one is there in both, and it's kept. **(unchecked)**
- [ ] (26.53.92) With a step such as "Buy 32 Hot Spices", open a vendor who sells it. **See:** one button under the vendor's items, "Buy 32 Hot Spices" and the price, over nothing else (try a vendor with two pages too); pointing at the item says "Flow needs 32: buy 20, then 12". Click it once. **See:** 20 come, then 12, the price was right, the button goes, and no "blocked action" message. **(unchecked)**
- [ ] (26.53.92) Shift-click another item there, type 25 in Flow's box and press the button beside it. **See:** 25 come; the game's own box opened too, and Escape closes it. Try something sold five at a time. **See:** the number it says is the number you get. **(unchecked)**
- [ ] (26.53.92) The same with one free bag slot. **See:** "Buy 20 of 32 (bags full)" before you click, and 20 come. Close the vendor right after a click for 32. **See:** it stops, and says how many came. **(unchecked)**
- [ ] (26.53.92) "--- vendor buying" in the diagnostics after that. **See:** one line: what was asked, what came, how it ended. **(unchecked)**
- [ ] (26.53.91) Flow Router open, click your profession step's tab. **See:** "Do this first"; press and let go of Ctrl: "Only go here" and back, at once. Ctrl+click it.
  **See:** "Custom route: only ..." in chat, the arrow leads to that step, and the line now reads "Take it off my custom route". Click that. **See:** your usual route again. **(unchecked)**
- [ ] (26.53.91) The same with a step to make something whose materials are in your bank or at a vendor. **See:** the arrow goes to the bank, then the vendor, then the fire or forge; all of them stand on the route, not beside it. **(unchecked)**
- [ ] (26.53.91) Go to a step to buy a recipe where several vendors stand together. **See:** the arrow's second line reads "Talk to" and the one who sells it, no longer than before and at the same height; with their window open "Buy it now". **(unchecked)**
- [ ] (26.53.91) Stand at a trainer, a flight master to learn, a banker, an auctioneer, a quest's giver, a quest's poster, a mailbox and a cooking fire. **See:** "Talk to them" where the line above has the name, else "Talk to" and the name; "Click it", "Open the mailbox", "At the fire: cook it here". In the middle of a kill quest's area it's "You're here" or "You're in the area" as before. **(unchecked)**
- [ ] (26.53.90) In Cat Form, out of a fight, standing still at a fire, with the materials for a Cooking recipe in your bags: open Cooking and click Make beside the window, once. **See:** the form goes and the cooking starts. If only the form goes, the line in the box says "You're out of Cat Form. Press Make 4." and the next click cooks. No "You are in shapeshift form", no "Flow has been blocked". Say which of the two it was. **(unchecked)**
- [ ] (26.53.90) The same in Travel Form with Flow Batch's Make, two recipes ticked; and with the Flow key ("Leave Travel Form to make ...", then the craft). **See:** the recipe not made yet stays ticked. **(unchecked)**
- [ ] (26.53.90) In Cat Form, make a bandage. **See:** it's made and you're still a cat. Away from any fire, click Make for a Cooking recipe: "This needs: ..." and you're still a cat. **(unchecked)**
- [ ] (26.53.90) Be attacked with the mouse on Make in Cat Form. **See:** no "blocked" message; after the fight Make works as before. **(unchecked)**
- [ ] (26.53.90) A step to make more than your bags hold, the rest in your bank. **See:** "4 now; 3 more ... are in your bank." under it, whole, inside the box. **(unchecked)**
- [ ] (26.53.89) In a dungeon with the arrow under Flow Top Bar, get a red message ("Out of range"). **See:** the panel stands between the bar and the red text, touching neither: the dungeon's name in its title bar, four lines, "What's next?" at the end of the last one. **(unchecked)**
- [ ] (26.53.89) Press "What's next?". **See:** the answer opens under the lines, "Put away" in the title bar, no line cut by a button; put away, it's as low as before. **(unchecked)**
- [ ] (26.53.89) In there, Ctrl + drag the panel a little and back, with Flow Look's button under the arrow if you have it there; go out. **See:** the arrow stands where the panel's place says, no further. **(unchecked)**
- [ ] (26.53.89) With a Waylaid Crate and enough to fill it, out of a dungeon. **See:** the Flow key offers to fill it a moment after your bags change; press it, and it goes on to the next thing. Open a clam with the key. **See:** the next one is offered at once. **(unchecked)**
- [ ] (26.53.89) The diagnostics after a few fights. **See:** "flow actions" without crate:use at 23 ms; "--- inside" or the panel's own lines: "from the top of the screen: ..." ending above where the red text starts. **(unchecked)**
- [ ] (26.53.88) Out of a fight with nothing targeted, wait five seconds, then target an enemy; hold Shift, Ctrl and Alt; change form; drink; loot; move an item in your bags. **See:** the buttons follow each at once, as before, never a second late. **(unchecked)**
- [ ] (26.53.88) As a healer or druid out of a fight, stand still beside a hurt friend, and wait for a cooldown of yours to end. **See:** the heal comes up within about a second and the cooldown row counts down evenly enough to read; press your key as the icon changes. **See:** it casts what the icon shows. **(unchecked)**
- [ ] (26.53.88) Several fights in cat, bear and no form, with buffs running out and your target's bleeds. **See:** the advice as quick as before; the cast bar on the icons for each cast, blue in its last stretch, also right after a `/reload` in the middle of one; the glint running smoothly. **(unchecked)**
- [ ] (26.53.88) Open and close the world map, change its zone, hover a zone on the continent, open your bags, hold Shift over a party frame. **See:** each draws as promptly as before. **(unchecked)**
- [ ] (26.53.88) A dungeon run, then `/reload` and "--- inside" in the diagnostics. **See:** about 35 to 40 ms of every second and 1.2 to 1.5 MB a second (52 and 2.6 on 30 December); out of fights much less than in them. **(unchecked)**
- [ ] (26.53.87) Several enemies together, one casting. **See:** its threat bar moves inside the health bar; the cast bar and the spell's name can be read; your combo dots are under the name while your target casts. Your target's bars are brighter than the others'. The plates
  stand no further apart than without Flow. **(unchecked)**
- [ ] (26.53.87) In Cat Form on a target, 4 combo points and enough energy. **See:** the dots turn green; with too little energy they're yellow again until it's back. **(unchecked)**
- [ ] (26.53.87) After that, `/reload`, then "--- threat" in the diagnostics. **See:** "the bars fill"; who has it "hidden 0"; how many of each kind were drawn, with the tank on its list or not; who the tank was and why; samples with the tank's and one other's answers. "--- problems" has no
  "threat bar". **(unchecked)**
- [ ] (26.53.86) With the arrow under Flow Top Bar and a custom route on, `/reload`, then get a red message ("Out of range"). **See:** the step's name where it was, right under the bar; the arrow a little smaller; the custom route's line under it and
  the red message below that, neither lying on the other. Clear the custom route. **See:** only that line goes, nothing else moves. **(unchecked)**
- [ ] (26.53.86) Turn all the way round. **See:** the arrow never touches the line above or below it. Then stand on a step, and on one your hearthstone is quicker for. **See:** the ring, the beam and the round icon are smaller in proportion. **(unchecked)**
- [ ] (26.53.86) Ctrl + drag the arrow to the top edge, then to the bottom edge. **See:** it stops with its text on the edge, and a little further with itself on it, as before; after a `/reload` it's where you left it. **(unchecked)**
- [ ] (26.53.86) The diagnostics, "--- screen". **See:** "the arrow's lines, from the top: ..." ending in "fits by" about 2. **(unchecked)**
- [ ] (26.53.85) As a druid, pull in cat, in bear and in no form, and change form in each fight. **See:** every button casts what its icon shows, before and after the change, as it did before this version. Learn or train a spell, or give one a press in Flow Buttons, and pull
  at once. **See:** the change is on the buttons in that fight. **(unchecked)**
- [ ] (26.53.85) `/flow problems` after an evening of fights. **See:** nothing named "ready for the pull" (a form's presses came out otherwise with nothing changed). **(unchecked)**
- [ ] (26.53.85) Carry a recipe or book you can learn, loot something, and wait out of a fight. **See:** your Flow key still offers "Learn: ..."; learn it. **See:** the offer goes. **(unchecked)**
- [ ] (26.53.85) `/reload` in a group inside a dungeon after some fights, then read the diagnostics. **See:** "--- inside" has the stay, with a line for fights and one for out of them, and "--- turns" names the handlers of the pull with their longest time
  (Cast.lua, FormFollow.lua), well under the 33 ms of 30 December in all. **(unchecked)**
- [ ] (26.53.84) In Cat Form in a dungeon with a tank, several enemies in the fight. **See:** Rake soon after you turn to each enemy, Faerie Fire after it and not for more than a few seconds, then Claw, Ferocious Bite at 4 points. Never Dire Bear Form or War Stomp while they're all on the tank. **(unchecked)**
- [ ] (26.53.84) There, let your target turn on you for a few seconds. **See:** Cower, "It's on you, not on your tank". Press it, or leave it. **See:** it goes after a few seconds either way. **(unchecked)**
- [ ] (26.53.84) Out of energy with no Rake on your target. **See:** Rake on the icon with "next, as soon as you have the energy", not Claw. **(unchecked)**
- [ ] (26.53.84) Alone, pull three. **See:** Dire Bear Form and the rest are advised as before. **(unchecked)**
- [ ] (26.53.84) `/flow rot why` in one of those fights. **See:** the line "Enemies:" has how many are on you, and "someone else tanks true". **(unchecked)**
- [ ] (26.53.83) In a group with someone who can cure, right-click Flow Meters and tick Dispels. **See:** one more meter, "no dispels yet"; after a fight where a poison or curse was taken off, who did it and how many. Point at the meters. **See:** under Dispels
  each person with their spells. Are they the spells cast (Purify) or what was taken off (Poisonous Stab)? The diagnostics' "meters" section has the same with spell numbers. **(unchecked)**
- [ ] (26.53.83) In a group with a shaman or a priest, take a good effect off an enemy (Purge, Dispel Magic). **See:** whether the count goes up; the tooltip only says it may. **(unchecked)**
- [ ] (26.53.83) In a dungeon, Run above the meters, with Dispels ticked. **See:** the run's dispels, and "3 dispels" in each member's line of the tooltip; an older run picked in the right-click menu says "not counted in this run". **(unchecked)**
- [ ] (26.53.82) Fill your bags to 4 free slots, out of a fight. **See:** within a few seconds a small amber x beside the coin or the auctioneer's mark on cheap stacks, one of them a big X in an amber box; both marks can be read. With something marked with the red X in your bags there's
  no box, and the red X stands alone. **(unchecked)**
- [ ] (26.53.82) Point at the boxed one, then at another. **See:** "Worth 7s in all: drop this first if you need the room", and "it can go if you need the room". Nothing you keep, no quest item and no stack worth more than 10 silver has one; your food and drink don't. **(unchecked)**
- [ ] (26.53.82) Drop or sell until 5 slots are free. **See:** every amber x goes. Loot to 4 free in a fight. **See:** they come after it, not during it. **(unchecked)**
- [ ] (26.53.82) `/flow bagroom` and Flow Improvements with 4 free or fewer. **See:** the same stacks in the same order as the marks. **(unchecked)**
- [ ] (26.53.81) Go into a dungeon. **See:** in the arrow's place, after a few seconds, five short lines: the place, "Bosses: none of 8 beaten yet", your quests here done of how many, what's still yours, the next boss; and "What's next?" beside the last. Point at it.
  **See:** everything still yours, each on a line. **(unchecked)**
- [ ] (26.53.81) Kill things for a quest there. **See:** its count changes in the panel and the Flow Tracker a second or two after each fight, never during one. Beat a boss. **See:** the same way, one more beaten and its name, and the next one. The panel's size and its button
  never move. **(unchecked)**
- [ ] (26.53.81) Finish all of yours in there. **See:** "Your quests here are all done" in green. Pick up something in the last seconds before you cast your hearthstone. **See:** Flow Dungeon Reminder doesn't name it any more. **(unchecked)**
- [ ] (26.53.81) `/reload` in there, out of a fight and in one. **See:** "in a moment", then all of it; in the fight "after this fight". **(unchecked)**
- [ ] (26.53.81) Afterwards the diagnostics, "When the dungeon is worked out". **See:** about as many as you came in, bosses beaten and quest lines finished, not hundreds. **(unchecked)**
- [ ] (26.53.80) `/flow test` in a group inside a dungeon, and again outside holding Ctrl, then the left mouse button, for part of it. **See:** 0 failed each time. **(unchecked)**
- [ ] (26.53.80) `/flow problems` with any of the game's yellow hints up on a button Flow hides. **See:** under "action buttons" the help tips line says how many were found and on what, not "can't tell". **(unchecked)**
- [ ] (26.53.80) The Flow menu with no dungeon run ticked. **See:** one "Clear all", and a grey "Clear the dungeon runs". **(unchecked)**
- [ ] (26.53.79) With "Hide them on the minimap" ticked (the add-on buttons' item on Flow Top Bar) and Questie's hint never clicked away, `/reload` and wait for Questie to load. **See:** Questie's minimap button and its
  "The Journey has been rebuilt!" hint come in sight within about five seconds; the other add-ons' buttons stay hidden. Click "Got it". **See:** both are gone within a second or two. **(unchecked)**
- [x] (26.53.79) Then `/reload` again and change form in a few fights. **See:** the stance and action bars follow, and "Blocked actions" has nothing new with Questie blamed. (Seen on 30 December: no block in an hour of dungeon fights, so the hint was the cause.)
- [ ] (26.53.79) If the bars are blocked in a fight before the hint is clicked away. **See:** after the fight, once, a chat line that names `/questie journey` and `/reload`. **(unchecked)**
- [ ] (26.53.79) `/flow problems`. **See:** under "action buttons" a line for the help tips: what they hang from, how they're drawn, and "Questie's hint about its Journey: put away" after you clicked it. **(unchecked)**
- [ ] (26.53.78) `/flow trades` after the first `/reload`. **See:** at the end "returns counted again at later visits ... taken out" with a number (42 on the character this was found on) and of what. `/reload` again. **See:** the same number, nothing more gone. Then, with
  one of those things in your bags, Flow Auctions. **See:** it can be posted again if its price is worth it, not "didn't sell at auction". **(unchecked)**
- [ ] (26.53.77) At an auction house, Flow Auctions, Sell, with a long name in the list. **See:** more of the name than before between its icon and the Ladder button, beside the total. Then Buy, Market and Gold. **See:** each fills the wider window, nothing cut off or
  lying over its neighbour. **(unchecked)**
- [ ] (26.53.77) `/flow trades` after the first `/reload`. **See:** at the end "sales counted twice before 26.53.77 and taken out" with a number (10 on the character this was found on). **(unchecked)**
- [ ] (26.53.77) Open a mailbox with sold and returned auctions in it, close it, open it again without taking them, take them, `/reload`. **See:** `/flow trades` counted each once; under it "letters known", and how many "got the buyer's name only later". **(unchecked)**
- [ ] (26.53.77) With a dungeon run ticked on another continent, `/flow test Flow Router`. **See:** 0 failed, and the run is still ticked after. **(unchecked)**
- [ ] (26.53.76) At a bank, Flow Banker, Withdraw. **See:** your bank as a grid like Deposit's, green first, and the button's number is the stacks that come out. Click a grey one, then again. **See:** it turns green, then grey, in the
  same place, and its tooltip and the button's number change while the mouse stays on it. Right-click it. **See:** the gold edge is gone. **(unchecked)**
- [ ] (26.53.76) Click a grey one to green, press Withdraw, then open Deposit. **See:** just the green ones came out, as many as the button said, and the one you picked is grey on Deposit: it isn't put back. Click it green there and press Deposit. **See:** it goes in. **(unchecked)**
- [ ] (26.53.76) At a bank with no auction house near, with something in it for the auction house. **See:** it's on Withdraw, grey, and its tooltip says none is near. **(unchecked)**
- [ ] (26.53.76) With nearly full bags and more green than fits. **See:** the line above says "room for 2 now" (or how many) and the button says that number; with no room at all it's grey, and pointing at it says why. The same on Deposit with a full bank. **(unchecked)**
- [ ] (26.53.76) The Summary at a bank. **See:** Deposit, Withdraw and Move all side by side with their numbers, no words cut off, also beside Swap bag when it's there. One with nothing to do is grey and says so. Each does its own; Move all does both. **(unchecked)**
- [ ] (26.53.76) At a vendor, click a thing in the Flow Seller's list, then its Overrides button. **See:** the thing is gone from the list and the tooltip is the next one's; the page has "What you chose to sell or keep" with it, "What Flow sells ..." under that, and no Withdraw button. A click on a line flips it, Shift-click marks it to destroy, right-click gives it back to Flow. **(unchecked)**
- [ ] (26.53.75) With Flow Top Bar on, right-click it and tick Professions. **See:** each profession you have, icon and level, the main ones first, then First Aid, Cooking, Fishing; the levels match the game's. **(unchecked)**
- [ ] (26.53.75) Click each one, then click it again. **See:** that very profession's window (Herbalism, Skinning and Fishing too; Fishing casts no line), then it's shut. Click another while one is open. **See:** it changes to that one. Click one in a fight. **See:** a chat line, no "blocked" message. **(unchecked)**
- [ ] (26.53.75) Put on and take off a fishing pole, or gloves that raise a profession; eat a meal that raises Fishing. **See:** the green +number comes and goes by itself within a second, and the tooltip names what gives it. **(unchecked)**
- [ ] (26.53.75) With one at the cap of its rank (150 of 150). **See:** the level in orange, and pointing at it says where to train the next rank. One at 300 is grey and stays. **(unchecked)**
- [ ] (26.53.75) Right-click one and untick a profession, `/reload`. **See:** it's still off for this character, and another character has its own. Read "--- top bar". **See:** a line for each profession, "behind when pointed at: 0", and "a window came: yes". **(unchecked)**

- [ ] (26.53.74) Play with some looting, then at a bank with Flow Banker open use Move all, Deposit and Withdraw. **See:** the lists and the marks on your bags follow within a moment, and Move all does all its rounds. `/reload` and read "--- turns".
  **See:** "5 or more of your things decided in one frame for" no longer names Leftovers.lua, QuestBags.lua or Banker.lua (a click on one of its tabs right after a change still may). **(unchecked)**

- [ ] (26.53.73) At an auction house, Flow Auctions, Sell: point at "Post 6" (or any number), "Post 1", "Post next" and the bar's Post button. **See:** the price each and in all, what you get after the cut, the deposit and
  whether it comes back; Ctrl adds a line or two and takes them off again. Each row has its total beside the count, and a line under the list has all asks and all deposits. No row's name is cut too short. **(unchecked)**
- [ ] (26.53.73) Post 3 stacks at Booty Bay, a few seconds apart, with nothing else going on, one of them a single bag or piece of gear. `/reload`, read "--- posts". **See:** "deposit ... quoted, ... paid" for each. This answers whether
  stacks really cost the quote there or a fifth of it. Then the same at your own side's house: paid is the quote. **(unchecked)**
- [ ] (26.53.73) At Booty Bay. **See:** on Sell, "... left for the Horde house: worth posting there, not here" (or Alliance), and none of those under Post next. Away from
  there the same things are still marked for the auction house. **(unchecked)**
- [ ] (26.53.73) With auctions up at Booty Bay, open Flow Auctions at your own side's house. **See:** the Summary says how many are up there, what they'd bring and when the last ends; and the other way round. Nothing at the other house is said to be sold or back. **(unchecked)**
- [ ] (26.53.73) Flow Auctions, Market. **See:** seven columns, the figures right under one another, a line for each heading as you point at it, "you're usually undercut in ... min" in a row's tooltip. **(unchecked)**

- [ ] (26.53.72) Open the world map with the Flow Router beside it and move the mouse slowly, then fast, over its rows. **See:** the map lights the step you point at, no stutter, and no row blinks, moves or changes its words.
  Leave the list. **See:** the map is as it was. Then `/reload` and read "--- pauses". **See:** no "world map (full redraw)" and no "minimap areas". **(unchecked)**
- [ ] (26.53.72) With the map open, finish or pick up a quest; then shut the map, do another, and open it. **See:** the list ends on the new route each time, with no row of the old one left under it; opened, the first step is right at once. Scroll
  the list, fold a heading, switch the drawer's tabs, resize the map. **See:** rows, tabs and badges sit where they should. **(unchecked)**
- [ ] (26.53.72) Skip a step from its menu, skip one for 2 levels, clear a skip, and tick a kind of step off and on. **See:** the route follows within a second or two, with no pause at the click. **(unchecked)**
- [ ] (26.53.72) When the route says to fly or take a zeppelin, walk toward it until you're within 150 yd, then wander 200 to 400 yd about town for two minutes. **See:** the step stays first (a step beside you may go in between, and it comes back).
  Then pick another step. **See:** it goes. "--- broken promises" has no new "gone". **(unchecked)**

- [ ] (26.53.71) With a spell on a click at an old rank (Escape, Options, Key Bindings, Click Casting), `/reload`, wait 10 seconds, open Flow Improvements. **See:** a row with the spell's icon,
  "Alt + Left click casts Mark of the Wild Rank 4: you know Rank 5". Click it. **See:** the game's Click Casting, and that click in Flow's panel beside it, with its two ranks and "Take". **(unchecked)**
- [ ] (26.53.71) Put an old rank of a spell on a bar from the spellbook, out of a fight. **See:** a row for that slot; a click on it puts the best rank there. In a fight. **See:** it says the game
  locks your bars, and does it as the fight ends; no "blocked" message. **(unchecked)**
- [ ] (26.53.71) With Rebirth (or another spell Flow has no macro for) on a click at an old rank, `/reload`. **See:** a macro for it after the "F ..." ones in `/macro`, and every other click casts
  what it did. Then `/reload` and read "--- clicks". **See:** "macros on your clicks, after the macro list changed": how many went along and how many stayed. **(unchecked)**
- [ ] (26.53.71) Play, `/reload`, read "--- clicks". **See:** your own clicks listed "as last read in play", and "readings of the game's click bindings": some of your own in play, 0 as you left. **(unchecked)**

- [ ] (26.53.70) Carry silk, wool or mageweave below level 60 with Quest levels as you usually have it, and point at each. **See:** no "A Donation of ..." as the reason it's kept; what your First Aid uses is kept for First Aid, and what goes to the auction house or a vendor names
  the quest as "too high for you to be sent to". What you chose to keep, or bought back, stays. **(unchecked)**
- [ ] (26.53.70) Set Quest levels to any, wait a few seconds out of a fight and point again. **See:** the quest is the reason again. Set it back. **See:** gone again; no stop of the game either time. **(unchecked)**
- [ ] (26.53.70) `/reload`, then read "--- quests coming up". **See:** how many ask for items and how many are refused, by kind, and a line for each thing you hold for one. **(unchecked)**
- [ ] (26.53.69) Hand in a quest whose giver has the next one for you, in one of your zones and near your level. **See:** the next one is accepted as its page comes up, no wait. Do it at an NPC with several quests too. **(unchecked)**
- [ ] (26.53.69) Open a quest too high for you, and one in a zone you haven't picked. **See:** "Left to you: ..." with the reason over Flow's bar on the quest window, its tooltip with what changes it, nothing in chat. Click the zone's line. **See:** the
  zone is picked and the quest is accepted within a second. Talk to an NPC with two or more you don't want. **See:** "2 quests are left to you", each with its reason in the tooltip. **(unchecked)**
- [ ] (26.53.69) `/reload`, then read "--- offered, not a step" and "auto accept". **See:** "steps of your route judged by themselves": all of them; no "Flow can't say why"; nothing "route / offers" under "--- problems". **(unchecked)**
- [ ] (26.53.68) `/flow test`, then `/reload`. **See:** 0 failed, "hitches: verdicts are decided again a few each frame" among those that passed. **(unchecked)**
- [ ] (26.53.68) Play an hour as usual, `/reload`, read "--- pauses" and "--- turns". **See:** no pause named "where next", "bags: deciding an item", "quests: what there is to pick up" or "after UpgradeNotice.lua"; the line "5 or more of your things decided in one frame for" says nobody, or names who is left to fix. **(unchecked)**
- [ ] (26.53.68) Loot or buy something better than what you wear. **See:** Flow says so once, within a few seconds. Open the bank right after looting. **See:** Flow Banker's list fills in without a stop, with the things to take out. **(unchecked)**
- [ ] (26.53.68) Open the Flow Router's Zones list, then "Every zone", soon after a login or a level. **See:** it fills in within a few seconds; the zones as before. **(unchecked)**
- [ ] (26.53.67) `/reload`, play half an hour as a druid with fights in which you change form, `/reload`, then read "--- problems". **See:** "action buttons:" with "all the game's own"; the line under it says in whose name a mark is laid on this client (three answers, none of them "?").
  If the game said "Interface action failed": a "blocked" row with what ran before. No blocked action of Flow's, no hitch when bags or bars change. **(unchecked)**
- [ ] (26.53.67) Press Flow's button 2, and within a second Alt + click yourself with an old rank bound there in Click Casting. **See:** the chat line and `/flow ranks` name "Alt + Left button in Click Casting", not Flow's button. **(unchecked)**
- [ ] (26.53.66) Play an hour as usual: quests, looting, hand-ins. Then `/reload` and read "--- turns" and "--- pauses". **See:** frames over 33 ms of Flow's are rare (a few an hour, not a few a minute), fewer pauses are Flow's than the 17 an hour before, and each of those left names what was in it. **(unchecked)**
- [ ] (26.53.66) Open a vendor with full bags, auto-sell on. **See:** no hitch; Flow Seller fills in within a second; the junk goes, then what it marks, and nothing that was marked "keep". Click "sell" on a row: it goes at once. Close and open again quickly. **See:** the same. **(unchecked)**
- [ ] (26.53.66) Open the world map just after a login, then again; change zone on it; let the route change while it's open. **See:** the map opens at once, your route and the areas are on it a moment later and whole, none missing. Click a step in the Flow Router beside it. **See:** at once. **(unchecked)**
- [ ] (26.53.66) After a login, stand still for half a minute. **See:** no stop after about 13 seconds. **(unchecked)**
- [ ] (26.53.65) With "Questie: ! at every mob that drops a quest item" off (Flow Settings, Suggested WoW settings), about half a minute after a `/reload` point at a Bloodscalp troll in Stranglethorn. **See:** no "[35] Crystal in the Mountains"; with Ctrl, Flow's grey
  line about the pendant, last. Point at a mob of a quest in your log, and at a quest giver. **See:** their lines as before. Turn the setting on and point at the troll. **See:** Questie's line is back; off again, wait a few seconds: gone.
  Hand in a quest or gain a level, point again. **See:** still gone. **(unchecked)**
- [ ] (26.53.65) `/reload`, then read the diagnostics. **See:** the "quest drop: Pendant of Myzrael" line ends "Questie's line: hidden on all 287"; "Questie's lines for rare drops: hidden ..., listening" with a longest of a few ms; no "SHOWS on"; no blocked action. **(unchecked)**
- [ ] (26.53.63) In Stranglethorn Vale with the step for Bloody Bone Necklaces, click its eye (or leave it on from before) and point at it. **See:** eleven kinds named or counted, and one line on what the key finds. Stand near Bloodscalp trolls that aren't
  among the first two names of the macro, nameplates off (V), and press the key. **See:** one is targeted and nothing is cast; the next press casts your tag spell. Then `/reload`: "--- look" says how often "/target Bloodscalp" found one. **(unchecked)**
- [ ] (26.53.63) Press the key with a Bloodscalp Tiger the nearest. **See:** at most it's targeted, "Bloodscalp Tiger: not one you need", never a spell on it. With nameplates on and the Tiger's in sight: the key doesn't take it. **(unchecked)**
- [ ] (26.53.63) Look at the step's words while you kill a few of them. **See:** the same two names the tooltip's "quickest first" starts with, and they don't change back and forth. **(unchecked)**
- [ ] (26.53.62) At a training dummy or a slow mob, cast Wrath again and again (any spell with a cast time) and press the next one once in the middle of the cast and once near its end. **See:** the thin cast bar on the button turns blue near the end; a press there
  puts the spell's small icon at the bar's right end until it goes off (press another spell than the one being cast to see it best); a press in the middle shows it in grey for a moment and nothing follows. After an instant spell the end of the global cooldown shows in blue. **(unchecked)**
- [ ] (26.53.62) In a group, press a heal for someone else near the end of a cast. **See:** its icon with "Regrowth: <their name>". Do the same from your own bars: the icon, if the game tells Flow. **(unchecked)**
- [ ] (26.53.62) Flow Settings, Suggested WoW settings, "Queue a spell this early (seconds)" (there only if the game has the setting): pick 0.8 and fight for a while; pick 0.4 again. Then hold the key of a spell for three seconds on a dummy. `/reload`.
  **See:** the blue stretch is longer at 0.8; "--- spell queue" in the diagnostics says what the game made of 800, how long before the end presses were kept with each, and how often the held key cast. **(unchecked)**
- [ ] (26.53.61) In a zone whose water asks a little more than your Fishing (Stranglethorn Vale asks 130), with a Bristle Whisker Catfish in your bags, open the world map and point at Fishing at the top of the Flow Router. **See:** the route is gone
  from the map and the minimap, one line says why; the drawer's first line says to eat it; Ctrl adds the other ways. Move off. **See:** all of it is back at once. Point at the Fishing step in the Flow Tracker. **See:** the same "7 points short: eat ..." without Ctrl. **(unchecked)**
- [ ] (26.53.61) There, pole on and at the water, press your fishing button. **See:** "Eat: Bristle Whisker Catfish", then "Stay sitting", then the cast. Catch something, or note the game's words if it refuses, then `/reload`: the diagnostics' fishing
  lines say whether a bonus counts. **(unchecked)**
- [ ] (26.53.60) With something in your bags that Flow Trader bought for a quest you've since done (pages of the Green Hills of Stranglethorn), point at it, then `/reload` and read "--- auctions" in the diagnostics. **See:** marked for a vendor with why, nothing about "bought to resell", in Flow Seller at a vendor; no "TO FIX" under "marked for the auction house, not listed".
- [ ] (26.53.60) With Flow Top Bar and its Gold item on and things to sell in your bags, look at your gold. **See:** a small grey "+2.4g" beside it, a second or two after login. Point at it. **See:** about how much for the auction house and a vendor, together,
  this session; hold Ctrl. **See:** the dearest things and how old the prices are. Loot something and sell something at a vendor. **See:** the number follows; in a fight it waits. Click the gold, twice. **See:** Flow Auctions on Sell, then closed.
  Right-click it and untick "What your bags would bring". **See:** the gold alone. The route's auction house step names the same amount as "auction house" in the tooltip. **(unchecked)**
- [ ] (26.53.59) With two or more steps to kill or loot in your Flow Tracker click the eye on its title bar (Auto since 26.53.304). **See:** the eye of every such row near you is lit; the tooltip says which ones are found only by nameplate. Click again: all off. **(unchecked)**
- [ ] (26.53.59) With Flow Look's key press at a mob you see but can't reach with your tag spell. **See:** "Panther: too far" above the middle of the screen, once, with a ping. Press again. **See:** an orange circle over its head, and a third press leaves it there. Then `/reload`:
  "--- look" says how many marks were asked for and how many mobs had it. **(unchecked)**
- [ ] (26.53.59) Run into reach and press. **See:** the spell goes off, nothing about too far. In a group, press at one too far. **See:** the words, no mark. **(unchecked)**
- [ ] (26.53.59) Right-click Flow Look's button, "Mark one that's too far away", another mark. **See:** a row of eight pictures and None, the one in use lit; the next far mob gets that one. **(unchecked)**
- [ ] (26.53.58) With sharing on (`/flow share on`), open a vendor's window for a second, then `/reload`. **See:** `/flow problems` names no Share.lua, and `FlowDB.share.vendors` in the saved file has a line for each thing they sell. **(unchecked)**
- [ ] (26.53.56) With Goblin Sponsorship and Cozzle's Key in your bags, look at the step in the Flow Tracker. **See:** "Loot Fuel Regulator Blueprints from Cozzle's Footlocker (you have the key)" and the arrow at the footlocker. **(unchecked)**
- [ ] (26.53.56) Take another quest that needs a thing from a mob first (a key, a carcass), and loot it. **See:** before, "Get ... from ..." with the arrow at the mob; within a second of looting it, the step and the arrow go on to what
  it's for, and no other quest takes over. Use the thing up: the step doesn't send you back for another. **(unchecked)**
- [ ] (26.53.56) Walk into a dungeon and out again without a fight, then right-click Flow Meters. **See:** no line with "0 fights" under Runs. **(unchecked)**
- [ ] (26.53.55) Play half an hour the way you do: quests, a new zone, a hand-in, a flight. **See:** the game never just stands still for a moment. Then `/reload` and read "--- pauses" (Flow's an hour) and "--- over frames" (the longest frame
  of each job: under about 8 ms). **(unchecked)**
- [ ] (26.53.55) Click a step in the Flow Router, then change the order, then finish a step. **See:** the arrow and the list follow at once or within a second, and the list is never empty or half. **(unchecked)**
- [ ] (26.53.55) Open Flow Improvements after a `/reload`, before anything else. **See:** "Looking..." for a moment, then the list. Put on another piece of gear: the list is right a moment later. **(unchecked)**
- [ ] (26.53.55) `/reload` and open your bags at a vendor within the first seconds. **See:** nothing the route needs is offered for sale. **(unchecked)**
- [ ] (26.53.54) Fight something once with this version (Flow keeps what the buttons hold at a pull), then start another fight, `/reload` in the middle of it and press the Flow key as soon as you see the world; then buttons 2 to 4, and with Shift.
  **See:** the buttons are there with their spells and the key casts; or, if the game has them locked, one line in chat that says so, and all of them work the moment the fight ends. Then `/reload` once more: "--- first up" in the diagnostics says at
  which event the game had the buttons locked. **(unchecked)**
- [ ] (26.53.54) The same as a druid: `/reload` in a fight in Cat or Bear Form, then change form. **See:** the key follows the form. **(unchecked)**
- [ ] (26.53.54) `/reload` out of a fight and watch the first ten seconds. **See:** buttons at once, then the Flow Tracker and the arrow, then the route; no long stop. Open the world map or click a step at once. **See:** it works. **(unchecked)**
- [ ] (26.53.54) `/reload` in a group inside a dungeon. **See:** you're back sooner; the diagnostics' second line says CUT SHORT and why. **(unchecked)**
- [ ] (26.53.54) Play half an hour, `/reload`, read "--- pauses". **See:** how many an hour, how many of them Flow's, and what was going on at the last ones. **(unchecked)**
- [ ] (26.53.53) Away from any auction house type `/flow gold`; close it; open it again from the Flow menu, Windows, Gold. **See:** Flow Auctions on its Gold tab, no Post next or Buy next. At the top "Learn riding: ... to go" (at 35 to 40 without
  riding), then numbered things to do with what each brings, your auctions still up, a farm with its zone, and how long the rest takes; a grey line says how old the prices are. Three lists and "Worth a try" under it; nothing cut off or on top of
  anything else; no stutter as it opens. **(unchecked)**
- [ ] (26.53.53) Click the farm's line, then a line of "Kill and loot", a zone, a herb, and one under "Worth a try". **See:** each time your waypoint is set where the tooltip said, and the arrow points there. Click "List ... things". **See:** the arrow
  points at the nearest auctioneer. **(unchecked)**
- [ ] (26.53.53) Under "Worth a try" (with Elemental Earth carried or posted lately, level 38 or more). **See:** "Rock Elemental or Lesser Rock Elemental, Badlands", its price, "chance not known: try 50 kills". Loot ten of one kind, `/reload`, open it again.
  **See:** that kind in "Kill and loot", "only 10 looted". **(unchecked)**
- [ ] (26.53.53) Right-click "Learn riding" while you can't pay for it, "A plan for the gold"; then Flow Improvements, the line "Learn riding: ...". **See:** both open Gold. **(unchecked)**
- [ ] (26.53.53) Open Gold, walk to an auctioneer and talk to them. **See:** Post next and Buy next are on the bar; "List ... things" opens Sell. Market has only its table. In the diagnostics "--- gold plan" says the same as the tab. **(unchecked)**
- [ ] (26.53.52) Point at the first step of the Flow Tracker, best one with several things in its area. **See:** ten lines at most: the step with its number and yards, a line a thing with its count, "Hold Ctrl for details". Keep the mouse there and press
  Ctrl. **See:** the whole tooltip at once, and the short one again as you let go. **(unchecked)**
- [ ] (26.53.52) The same on a row of the Flow Router, a step's number and its area on the world map, a dot of its mobs there, the minimap's mark, the arrow (on the way and once you're there) and the small profession arrow. **See:** each is short, and Ctrl changes each. **(unchecked)**
- [ ] (26.53.52) Point at a locked step (its reason under the others in the Flow Tracker or Flow Router). **See:** one "Blocked: ..." line with why. Click a step. **See:** its card still has the whole text. **(unchecked)**
- [ ] (26.53.52) Right-click the Flow Tracker's title. **See:** "Show Questie's tracker" and "Show WoW's quest tracker" once each; a click switches them. **(unchecked)**
- [ ] (26.53.51) `/flow test`. **See:** Flow Self-Tests near the top of the screen; the count, the bar and the time left move. Press Stop, then Go on. **See:** it goes on from there. Click its X. **See:** the run goes on (the chat says so at the end); `/flow test`
  shows it again. Get into a fight. **See:** "waiting for the fight to end", then on. At the end: "tested whole", what failed, and Reload reloads. **(unchecked)**
- [ ] (26.53.50) On a druid with Dire Bear Form open Flow Improvements. **See:** no "Get Bear Form"; `/flow training` doesn't list it and no spell says "after Bear Form". **(unchecked)**
- [ ] (26.53.50) On Flow Buttons choose Maul for a press in Dire Bear Form, then change into it with a mob targeted. **See:** Maul is on that press and casts. **(unchecked)**
- [ ] (26.53.49) Buttons 3 and 4 with nothing due, out of a fight: `/reload`, go through a loading screen, change a button's jobs. **See:** neither flashes up empty. Open Flow Edit Mode. **See:** both are there. **(unchecked)**
- [ ] (26.53.47) `/flow dungeonmap Scarlet Monastery Cathedral`, "Bosses and loot". **See:** small numbered skulls on the picture, each number the one in the list. Point at the bosses from top to bottom. **See:** an orange circle
  pulses round each, the picture turning to its floor; the line under it says "the circle". Point at one of its drops: the same. Click a boss, move away: the circle stays; click again: it goes. **(unchecked)**
- [ ] (26.53.47) Point at a skull. **See:** its line at the right lights up and scrolls into view; the tooltip names it. Click it on the Quests tab. **See:** "Bosses and loot" with that boss. **(unchecked)**
- [ ] (26.53.47) The Deadmines, Zul'Farrak and Stratholme the same way, and Dire Maul's Pusillin. **See:** Pusillin has a wide, faint circle, "1?" or his number with a "?", and "about here". Scholomance: no skulls, "The game doesn't give the spot". **(unchecked)**
- [ ] (26.53.47) In a dungeon, in a fight: open the map, point, click. **See:** all of it works. Beat a boss. **See:** its skull is dimmed. If a circle is not where the boss really stands, `/flow feedback` with its name. **(unchecked)**
- [ ] (26.53.46) With a full quest log (or one or two slots free) and several finished quests handed in at one camp of the zone you're in, `/reload`. **See:** that camp is first on the route, "40 of 40 quests: handing in 6 first to make room" under the
  Flow Router's title, the same on the step's tooltip; no accept step before it. Walk there. **See:** it stays first all the way, and the steps you passed come after it. **(unchecked)**
- [ ] (26.53.46) With a full log click the ^ on a quest to accept. **See:** the hand-ins that make room go first ("Makes room for ..."), then your quest. **(unchecked)**
- [ ] (26.53.46) With three free slots talk to someone with several quests of your next dungeon or a chain. **See:** Flow accepts no more than fit, and the quest window says the last slots are for others. **(unchecked)**
- [ ] (26.53.46) `/reload` and read "log along the route" under "quest log" in the diagnostics. **See:** the count after each hand-in and accept, never over your log's size. **(unchecked)**
- [ ] (26.53.44) With 10 or fewer slots free in your quest log, look at the Flow Router. **See:** under the title "Finishing what you have first: 36 of 40 quests", no "accept" step but for a chain you're doing, a class quest or your next dungeon, and one
  line "N new quests for later" at the bottom that opens on a click, each with why it waits. **(unchecked)**
- [ ] (26.53.44) Talk to someone with a new quest that isn't one of those. **See:** Flow doesn't accept it, and a line on the quest window says your quest log is nearly full. Click Accept yourself. **See:** it's taken, and it's on your route. **(unchecked)**
- [ ] (26.53.44) Hand in until 13 slots are free. **See:** the line goes and new quests are on the route again; take one or two. **See:** they don't go away again until 10 are free. **(unchecked)**
- [ ] (26.53.44) Tick two or three dungeons with quests left to fetch. **See:** in the Flow menu, Dungeons, and at the left of Flow Dungeon Map all but one say "after" the one that's next, and only that one's quests are fetched. Put another one first,
  or join a group for it in the group finder. **See:** now that one is next. **(unchecked)**
- [ ] (26.53.44) With battlegrounds off your route and Conflict at Darkspear Islands in your log, open Flow Quest Log and tick Worth dropping. **See:** it's there, "for a battleground"; none is for the dungeon that's next. **(unchecked)**
- [ ] (26.53.42) In a city with a trainer for a profession of yours that's within 25 of its cap (Herbalism 210/225 in Undercity), with a zeppelin, boat or flight as the next step. **See:** "Train Artisan Herbalism (one name)" comes first, the way out
  second, whatever way profession steps show; its tooltip has the other trainers, none of the other faction. Train. **See:** the zeppelin is first again. Untick Trainers. **See:** no training on the route. **(unchecked)**
- [ ] (26.53.42) The same profession out in the world, no trainer near. **See:** no detour for it; "off the route" in the diagnostics says it waits for the next town you pass with a trainer. **(unchecked)**
- [ ] (26.53.42) Right-click, one after the other: a profession's tab in the Flow Router, a line of its drawer, the professions' line in the Flow Tracker, the small profession arrow, its mark on the map and on the minimap. **See:** each opens a
  menu at once: the step's name, Open it, Point the arrow here, Only go here, Do this first, Skip this step; then that profession's choices; the others under one entry at the end. On a herb's mark: only Point the arrow here, and the arrow
  goes to that herb. **(unchecked)**
- [ ] (26.53.42) In that menu click "Point the arrow at the trainer", then "Focus on Herbalism". **See:** the arrow goes to the trainer; then the route is only Herbalism, and the entry is ticked, and a click on it brings your route back. **(unchecked)**
- [ ] (26.53.41) Out in the world, let a buff of yours run out or right-click it off, and don't press anything for two minutes. **See:** the button with Buffs shows
  that buff on its plain key all the time, its edge pulsing; its tooltip is the spell's. Target a mob near you without attacking. **See:** still the buff (with Buffs on button 1: your opener). **(unchecked)**
- [ ] (26.53.41) Two buffs off, standing where a quest's item is used. **See:** press, press: the two buffs, then the item, and it stays there while you read the quest. **(unchecked)**
- [ ] (26.53.41) A buff off: prowl, then stop. **See:** no fish or elixir on the key meanwhile, and the buff on it at once after, no fight in between. Into a city: the button
  goes after half a minute; out of it: back. **(unchecked)**
- [ ] (26.53.41) After an evening's play, `/reload` and read "your buffs" in the diagnostics. **See:** for each buff, most of its time off "on a key you see", and no "buffs" line under problems. **(unchecked)**
- [ ] (26.53.40) In a fight, open your bags and click the icon of a set you aren't wearing. **See:** a pulsing gold glow round it and a small clock in its corner, one line in chat; at the smallest icon size too (right-click, Icon size), and it can't be
  taken for the thin gold edge of the set you wear. Point at it: "Goes on when the fight ends. Click again to cancel." End the fight. **See:** the set goes on within a second, the glow goes, and it's brought up to date from your bags as after any click. **(unchecked)**
- [ ] (26.53.40) In a fight click one set, then another, then that one again. **See:** the glow moves, then goes; nothing is put on after the fight. Right-click an icon in a fight. **See:** "Put it on" can be clicked, then reads "Don't put it on". **(unchecked)**
- [ ] (26.53.40) In a dungeon click a set in a fight, close your bags, and pull again as soon as the fight ends. **See:** it's on, or it goes on after the second fight; never half of it for good. "after this fight" in the diagnostics says how each ended. **(unchecked)**
- [ ] (26.53.40) With Flow Top Bar's bag slots shown, drop a bag on one in a fight. **See:** it's back in your bags, the slot has the clock; after the fight it's in the slot, and nothing hangs on your pointer. **(unchecked)**
- [ ] (26.53.38) With Frostmaw [1136] in your log and a Fresh Carcass in your bags, look at its step. **See:** "Use Fresh Carcass at the Flame of Uzel, then kill Frostmaw", the arrow at the flame; the tooltip says he isn't standing there and "You have Fresh Carcass.".
  Put the carcass in the bank. **See:** the tooltip says it's in your bank. Any quest with words of its own will do: `/flow questdata` lists yours under "steps with something to do first". **(unchecked)**
- [ ] (26.53.38) Point at the Flame of Uzel. **See:** "For Frostmaw: use Fresh Carcass here" under the game's own lines. Note what else its tooltip says, and which add-on or quest that's from. **(unchecked)**
- [ ] (26.53.38) Use the carcass there. **See:** the step says "Kill Frostmaw ..." and the arrow goes to him. **(unchecked)**
- [ ] (26.53.37) Open the world map in a zone with several of your quests and move slowly down the Flow Router's list, then the Flow Tracker's. **See:** each step lights a few filled regions with an outline and a dot at each spot, thicker where many
  stand together; a hand-in a small one round its place. No loose circles, no stutter. Point at a step of another zone: the map stays where it is. Zoom in and out: the regions join and part. **(unchecked)**
- [ ] (26.53.37) Look at the top of the Flow Router. **See:** "On your way", your profession tabs, under them up to three steps done in passing and "and N more on the way"; click that and the rest opens. None of them is in the numbered list. Rest on one:
  what's left, and where most of them are. Click the heading: it folds away. **(unchecked)**
- [ ] (26.53.37) Look at the Flow Tracker in the same place. **See:** no "Finishing ... first" line; under your steps "On your way" with the same three, and a line of herbs, ore or beasts by name, those near you first. In a city with nothing to do in passing: no heading. **(unchecked)**
- [ ] (26.53.37) Right-click the Flow button at the minimap, "Map". **See:** "Quest areas" and "Paths you've walked", ticked as in the map button's own menu. Untick each with the map open: the regions, then the paths, are gone. Tick them again. **(unchecked)**
- [ ] (26.53.36) At an auction house, while the bar fills, press pause at its right end. **See:** "Paused." and how far; the button turns into an arrow. Post something from Flow Auctions, Sell. **See:** a row with an old price says "old price: Post looks it up first",
  the first press looks it up, the next posts. Press the arrow. **See:** the read goes on. The bar's words never run under its buttons, over Flow Auctions and over the game's own window. **(unchecked)**
- [ ] (26.53.36) Press the X. **See:** the bar goes; posting still works. Press Read prices. **See:** the bar again. **(unchecked)**
- [ ] (26.53.36) Stay until the bar says "every auction" with a percentage, walk away, come back within 10 minutes. **See:** only what's new or older than 15 minutes is looked up; the percentage goes on where it was, or, if the game dropped its list, there's no
  such part. Leave and come back twice more within 15 minutes. **See:** the bar always ends, or chat says prices are up to date. `/reload`, then "auction visit" in the diagnostics. **See:** "the whole list, asked for no sooner than 15 min ...: it came N of N
  times", a line for each ask, and "going on at ..." or "the list left part-way is gone". **(unchecked)**
- [ ] (26.53.36) Post ten things in a row, some in the game's own Sell page. **See:** no stutter as each goes up; its row says "posted" at once. After `/reload`, "event AUCTION_HOUSE_AUCTION_CREATED" in "--- perf" is far under 58 ms. **(unchecked)**
- [ ] (26.53.35) Hold Ctrl, right-click an NPC with a finished quest and a new one, let Ctrl go, and press through it all yourself. **See:** nothing happens that you didn't press; over the quest window "By hand: Flow does nothing here for you..."; the
  same in their tooltip. Close it, right-click again without Ctrl. **See:** Flow hands in and accepts, as before. Then press Ctrl halfway through a talk. **See:** the line comes up, and Flow stops. **(unchecked)**
- [ ] (26.53.35) Point at an NPC with a finished quest of yours, one with nothing for you, and a mob. **See:** "Flow clicks through this NPC for you. Hold Ctrl as you click to do the whole visit yourself." at the first only. **(unchecked)**
- [ ] (26.53.35) In a group, have someone else accept an escort, once with you near and once while you fight or stand in an NPC's window by hand. **See:** the quest in your log at once, no question left standing. After `/reload`, "shared quests" in the
  diagnostics has a "Join?" line each with whether the quest came, and how the name was matched. **(unchecked)**
- [ ] (26.53.35) In a group, open an escort's page with one member far away. **See:** "Too far away to join: ..." on the line, gone within 2 seconds of them coming near. Accept it with someone who doesn't press Yes. **See:** after 6 seconds "... has
  started. Not on it: ..." in your chat only. If nothing comes, the diagnostics say whether the game could be asked. **(unchecked)**
- [ ] (26.53.34) In Bear Form with three or more on you and Demoralizing Roar on your target, press Swipe over and over for 15 seconds or more. **See:** button 1's advice stays on Swipe. Then stop pressing it but stay in the fight. **See:** after 3 seconds it moves on, and Swipe
  is back 12 seconds later, or at once when you press it. After `/reload` the log has "Swipe shown 3 s and not cast" only for the time you didn't press it. **(unchecked)**
- [ ] (26.53.33) Go into a dungeon. **See:** where the arrow stood, a panel with the dungeon's name, what's left of yours, the next boss and "What's next?"; no arrow. Move it with Ctrl + drag, come out: the arrow stands there too. **(unchecked)**
- [ ] (26.53.33) After the last boss press "What's next?". **See:** within a second or two your next step and the ways, the first marked quickest, with times that seem right; the hearthstone says when it's ready if it isn't; with a mage in the group,
  a portal to ask for. No long stutter. Come out by one: the arrow names the same step. **(unchecked)**
- [ ] (26.53.33) Press it in a fight. **See:** it says it waits, and the answer comes after the fight. Press a way: a line in chat, nothing cast, no "blocked" message. **(unchecked)**
- [ ] (26.53.33) When Flow Dungeon Reminder comes up, press "What's next?" there. **See:** the same answer in that window, not in the panel. Outside again the button is gone. **(unchecked)**
- [ ] (26.53.32) Walk toward a step, then into a dungeon; do a few pulls and loot, hand in or finish a quest, come out. **See:** inside, buttons, heals, threat bars, meters and the dungeon's quests on the Flow Tracker as ever. Outside, within a few seconds, the arrow
  on the step you were heading for (or the next, if you did it), nothing you did in there still asked for, no long stutter. "--- broken promises" has nothing new. **(unchecked)**
- [ ] (26.53.32) After that `/reload` and read "--- perf". **See:** a line for the dungeon with its ms and KB a second (it was 66.8 ms and 3,400 KB in Razorfen Downs on 28 Dec, soon after a reload), and "waited: ... (none ran)". A line "! ran though it should have waited" names a job
  still to stop. **(unchecked)**
- [ ] (26.53.32) `/reload` inside a dungeon, then come out. **See:** the route is worked out once and leads to the step you had before the dungeon. At a vendor inside or right after: Flow Seller offers nothing your route, quests or professions want. **(unchecked)**
- [ ] (26.53.32) Loot an upgrade inside, out of a fight. **See:** its green arrow and the word in chat within a few seconds, as before. **(unchecked)**

- [ ] (26.53.31) With "Accept everything" on, talk to an NPC who has an ordinary quest and then an escort (Belnistrasz in Razorfen Downs, or any escort outside). **See:** the ordinary one is accepted and handed in as ever; the escort's page opens last
  and stays open, "This starts an escort: Flow leaves it to you..." stands over the quest window, and chat says it once. Close the page. **See:** it isn't opened again. Click the quest and press Accept. **See:** it starts, and the line is gone. **(unchecked)**
- [ ] (26.53.31) In a group, someone else accepts an escort. **See:** you join it without pressing anything. Untick "Wait for me before starting an escort" (Flow Settings, Quests). **See:** the next one is accepted at once, as before. **(unchecked)**
- [ ] (26.53.30) Tank a dungeon in Bear Form with a healer whose role in the group is healer, a few long pulls. **See:** button 1's advice is Demoralizing Roar, Swipe or Maul to the end of each fight, never Regrowth, Healing Touch or "Bash, then heal". Press a heal on the
  heal button. **See:** it's cast. Then `/reload`: the log has one "held back ...: you're tanking in ..." line a fight, with the healer's class and no name. **(unchecked)**
- [ ] (26.53.30) The same with the healer dead or far behind, and alone. **See:** badly hurt, the heal is suggested as before; `/flow rot why` says nobody near has the healer role. In Cat Form in that group: as before. **(unchecked)**
- [ ] (26.53.29) `/flow problems`. **See:** no two "blocked" lines that differ only in a button's number; "1 to 10" in one line instead, with the count. **(unchecked)**
- [ ] (26.53.28) A dungeon in a group of four or five with the threat bars on, several pulls long. **See:** coloured bars on the enemies to the last pull, never a change to the plain dark badge half-way. Then `/reload`: "--- problems" has no "threat bar" row, and the
  "threat" part says "the bars fill". **(unchecked)**
- [ ] (26.53.27) Inside a dungeon, `/flow test`, then `/reload`. **See:** no failure that isn't there outside, and in the dungeon the Flow Tracker still shows its quests, Flow Dungeon Map its map and the route waits as before. **(unchecked)**
- [ ] (26.53.26) Travel a minute in the open in your travel form or on your mount, then `/flow transit`. **See:** "ways are weighed at ... yd a second: your long walks", near that speed. In a city with a flight as the next step, take a few steps on foot, then in the form.
  **See:** the flight stays, and only "you last moved at" changes. **(unchecked)**
- [ ] (26.53.25) Log in, wait half a minute out of a fight, then `/flow gates`. **See:** at the end "walked ways": your continent with its points, "worked out in ... ms over ... frames, the longest ... ms" (a few ms), and the ways set aside. No stutter while it
  works; `/reload` and "--- reload" names no long frame of it. **(unchecked)**
- [ ] (26.53.25) In Orgrimmar with a step at Razorfen Downs first. **See:** "Fly from Orgrimmar to Freewind Post". The log's "walk or fly" line names the next best flight with its time. Walk about the city, mount and dismount. **See:** the flight doesn't change. **(unchecked)**
- [ ] (26.53.25) Land at Freewind Post and follow the arrow to Razorfen Downs. **See:** it leads by the road you've walked there before, not to the hill above the dungeon; the walk it gives (about 1,140 yd) is near what you walk. **(unchecked)**

- [ ] (26.53.24) At an auction house open Flow Auctions, then right-click something in your bags Flow would keep (cloth for First Aid). **See:** the Sell page, with it on top, "Flow would keep it: ..." on its row, and "reading price..." until the look-up
  answers. Post it. **See:** "Posted", the row gone, and the rest of its kind marked as before in your bags. The game's own window behind shows the item in its sell slot and no error after the post. **(unchecked)**
- [ ] (26.53.24) Drag another item from your bags over Flow Auctions, on the Summary and on Market. **See:** "Drop it here to post it" over the whole window while you hold it; dropped, it's the first row and the item is back in its bag. Right-click the row.
  **See:** off the list. Try a soulbound thing. **See:** the line under the list says it can't. No "blocked action". **(unchecked)**
- [ ] (26.53.24) Put an outgrown reagent (a Maple Seed once Rebirth takes a newer one) in the profession pouch and open Flow Auctions, then a vendor. **See:** it's offered at one of the two, and the seed you use now at neither. **(unchecked)**
- [ ] (26.53.24) Point at something a vendor sells, with Ctrl held. **See:** coins on "To buy from a vendor" and on the price lines round it. **(unchecked)**
- [ ] (26.53.23) Tap Ctrl + Shift + F ten times, letting go of everything as fast as you can, out of a fight and in one; then Shift + F, Ctrl + F and Alt + F, and the same with button 3's key. **See:** each casts what its small icon shows, never the
  plain key's spell. Then `/reload` and read the diagnostics' "presses of buttons 2 to 4". **See:** for each press "F went down" with the keys held, then "button 4 clicked as Ctrl + Shift (caremore)" even where it says "keys held: none". **(unchecked)**
- [ ] (26.53.23) Press the plain keys of buttons 1 to 4, then press Shift right after the key. **See:** the plain key's spell. Change form in a fight and press each combination: its small icon's spell. **(unchecked)**
- [ ] (26.53.23) Ctrl + Alt + F, and a modifier with nothing on it on button 1. **See:** nothing happens; if you've bound one yourself, yours runs. Hold Shift and click button 4 with the mouse. **See:** Shift's spell. No "blocked action". **(unchecked)**
- [ ] (26.53.23) `/flow test press audit`, then `/reload`. **See:** no new "icon and key disagreed" line in the press audit and no new screenshot. **(unchecked)**
- [ ] (26.53.20) Take a quest that asks you to speak with or listen to someone, and look at its step in the Flow Router and on the map. **See:** a speech bubble, not a skull; no "[Elite]", no area round it, no "back on the route at level ..."; the arrow goes to the person,
  and after talking the hand-in follows. A quest to kill something looks as before. **(unchecked)**
- [ ] (26.53.18) Ride or run to a few steps with the trails on (Follow paths I've walked), the last 150 yards most of all. **See:** the arrow doesn't swing onto a trail and back near the step. In the diagnostics
  "--- route changes" has no new "ARROW ...: its way flipped" line with (v26.53.18) or later.
- [ ] (26.53.17) With "Learning to Ride" in your log and less gold than riding costs, look at the Flow Router, the Flow Tracker and Flow Quest Log. **See:** one locked "Learn riding" (needs 90g), the hand-in locked for the same reason, nothing at the riding trainer
  on the route, no area or mob marks there. With the gold: "Learn riding", then the hand-in; after learning, the hand-in alone. In the diagnostics "--- quests to learn something" names the kind the game gives the objective. **(unchecked)**
- [ ] (26.53.16) Open Flow Auctions' Gold tab (26.53.53; it was the top of Market). **See:** three lists under the plan (zones, kill and loot, herbs and ore), nothing cut off or on top of anything else. Point at a line of each list and at each heading: it says what the number is made of; a zone with under 2 hours says "only"; a herb you never picked says "not tried" and its zones. No stutter as it opens. In the diagnostics, "--- farming" ends with the same comparison and with "the view's last answer: ... the slowest N ms" (under 20). Turn Questie off and open it again: no zones for the herbs you never picked, and no error. **(unchecked)**
- [ ] (26.53.16) Fight and skin for a while, pick a few herbs, ride past a shop. **See:** after a `/reload`, "--- farming" says "timed: kills N min, skinning N min, herbs N min" for the zone, together no more than the time you were there. Leave a thing on a corpse, skin it, loot it again: the thing counts as "kills", the leather as "skinning". **(unchecked)**
- [ ] (26.53.15) On a trip to a class trainer across the sea, train, then fly to a city over there where you have a hand-in or something in the bank for one. **See:** the trainer first until you've trained; once you land, the bank, the hand-in, then the
  way home, and nothing from outside the city. Pointed at, a step says "Before the way home: it's in the town you're in." Walk about, down the lift and back: the same steps in the same order. After the last one the way home is first. In the diagnostics, "--- broken promises" has nothing new. **(unchecked)**
- [ ] (26.53.15) The same ride past a village with a quest giver a short walk from the road. **See:** the quest comes on the route as you near it, before the way home, and goes when you ride on; one up a cliff doesn't come. No stutter while riding. **(unchecked)**
- [ ] (26.53.13) At level 40 without riding and with less than 100g, point at the held "Learn riding" step in the Flow Router. **See:** its last line is "The 100g is a guess. Right-click to set your waypoint there: looking at the trainer's price is free." Right-click it, "Point the arrow here (your waypoint)", and go: the arrow leads to the trainer. Open the trainer's window. **See:** the line is gone and the step has the trainer's price. **(unchecked)**
- [ ] (26.53.12) On a trip to a class trainer across the sea (Moonglade), before you train, `/reload` twice (a developer install). **See:** the same trip on the route, the order as it was (not "Custom route"), no line in chat about a step "across the sea", and no failed self-test in the diagnostics. **(unchecked)**
- [ ] (26.53.12) After training there, fly to Thunder Bluff with nothing to do in that city (else see 26.53.15). **See:** "Hearthstone to ... (back to your steps)" stays your first step all the way, and "--- broken promises" has nothing new for it. **(unchecked)**
- [ ] (26.53.11) Carry two or more kinds of food, one of them Well Fed, and point at each. **See:** one is "the one food Flow keeps for you"; with fewer than 5 of it one other says "kept to eat up too"; the rest are for the vendor or the auction house. The Eat button offers the one Flow keeps. Turn Get my XP bonuses on and off: the route doesn't have you make or buy a dish the bags then sell. **(unchecked)**
- [ ] (26.53.11) Point at a piece of gear that asks for a profession you don't have. **See:** "Flow: needs Engineering, which you don't have"; it isn't an upgrade; Flow Seller has it. In the diagnostics, kept gear prints its "Requires ..." line: check it's worded as Flow reads it. **(unchecked)**
- [ ] (26.53.11) With First Aid between 180 and 210, silk in your bags and no Heavy Silk Bandage: look at the profession steps. **See:** "Buy Manual: Heavy Silk Bandage" with a place, no "Make 8 Silk Bandage". The silk says what it's for and who sells the manual. Open Flow Professions: the line at the bottom counts what waits, and pointing at First Aid's button lists it. **(unchecked)**
- [ ] (26.53.11) Open a vendor who sells recipes, then `/flow places share` and `/reload`. **See:** "V|..." lines among the shared facts, one a recipe, with that vendor's name. **(unchecked)**
- [ ] (26.53.10) At level 40 or so, `/flow dungeonmap`, pick a dungeon five or more levels below you with a quest left (City of Dalaran). **See:** the same count there, in the Dungeons menu and in "--- dungeons" after a `/reload`. Ctrl + click its custom route button. **See:** within
  seconds the Flow Router is that dungeon alone: the quest that opens its last one, the hand-in, the entrance; it stays after a `/reload`. The log in the diagnostics names its steps ("your route's dungeon City of Dalaran: ...").
- [ ] (26.53.10) The same with a dungeon whose quests are all done. **See:** its entrance is the step. Set one whose next step can't be done now (gold, a place Flow doesn't know). **See:** "Your custom route waits: ..." with the reason in the Flow Router's title and in Flow Dungeon Map; nothing overlaps.
- [ ] (26.53.10) In Flow Dungeon Map click a quest under "Pick up before you go", one in your log and one "Not for you". **See:** the row lights when pointed at; Flow Quest Line opens beside or over it with what it asks, "Now:", the distance, and no text over the list or the buttons; "Waypoint to that" moves the arrow; a part clicked shows its own; the same quest again closes it.
- [ ] (26.53.10) Tick "My dungeons" and "My level". **See:** the two headings, yours first, no dungeon twice; "5 levels below you" in green or olive, whole words, "nothing left to do" on one of yours that's done.
- [ ] (26.53.9) A druid with Teleport: Moonglade, away from Kalimdor, the hearthstone ready, with spells to train that `/flow training` calls a trip. Look at the Flow Tracker. **See:** "Cast Teleport: Moonglade (to train, and back)", the trainer, "Hearthstone to ... (back to your steps)", then your steps here; no step of Kalimdor's between them. While you ride to a step: that step first, the trip after it.
- [ ] (26.53.9) Cast it. **See:** the arrow goes to the trainer, not to a step elsewhere in Kalimdor. `/reload` there: the same. Train. **See:** your hearthstone is next, on the Flow key. Use it. **See:** your steps where you were; the trip isn't offered again for what you left. "--- broken promises" has nothing new.
- [ ] (26.53.9) `/flow training`. **See:** "the trip: step 1 of ..." or "NOT on the route:" with a reason that's true; a spell you've never had says "new", not "not used".
- [ ] (26.53.8) With spare Silk Cloth (or another material a vendor pays nearly as much for) in your bags, go to the auction house and wait for the bar. **See:** each such thing either in Flow Auctions' Sell list or marked for a vendor, none with the auction house mark and not listed. Point at one: the reason says over or under a vendor's price, with the numbers. Search for it yourself in the game's window, close it, wait over an hour. **See:** the same mark. At a vendor: Flow Seller sells it.
- [ ] (26.53.8) `/reload` and read "--- auctions" in the diagnostics. **See:** "marked for the auction house, not listed: nothing", or each with why and what ends it; no "TO FIX".
- [ ] (26.53.7) `/flow dungeonmap`. **See:** at the left, under the search box, "My dungeons" and "My level" side by side, whole words; with both off every dungeon, none of a later expansion. Tick each alone, then both. **See:** your ticked ones; the
  ones in the Dungeons menu; either. `/reload`: still as you left them. Search for one the filter hides. **See:** it, under "Not among those you show".
- [ ] (26.53.7) Click a dungeon's box in that list, then right-click the Flow Tracker, Dungeons. **See:** ticked there too, its steps on the route, the picked dungeon unchanged. Untick it there. **See:** the box in the list goes off at once. Scarlet Monastery's box.
  **See:** every wing with something left is ticked. A dungeon far above you. **See:** a grey box that says from which level.
- [ ] (26.53.7) Pick a dungeon. **See:** at the right one tick, "On my route, with my questing", and a button "Do this dungeon first"; hold Ctrl: "Only this dungeon", whole words. Ctrl + click it.
  **See:** the route is that dungeon alone, the button reads "In your custom route (click: take it out)"; click it: your usual order again. The same in the dungeon's own menu, where no third choice is left.
- [ ] (26.53.7) Pick Excavation Site: Wetlands. **See:** "all ... quests done" on its row, nothing cut; where the picture would be, that the game has none, then its level, entrance, bosses and quests. Pick The Hall of Thanes. **See:** if there's a picture, whether it's that dungeon.
- [ ] (26.53.6) With the Green Hills chapters in your log, log out and in (not only `/reload`), and look at the Flow Tracker in the first minute; then `/reload` and read "--- rare drops" in the diagnostics. **See:** the pages as one row all along (the very first login on this version: within seconds of the quest data being ready). The section names the group, not "none"; a line "the quest data's chances came in after Flow's first look" is what was wrong before.
- [ ] (26.53.6) `/flow test buff cycle` with Buffs on button 1, then on another button. **See:** 0 failed both times.
- [ ] (26.53.5) In Stranglethorn with the Green Hills chapters in your log, look at the Flow Tracker. **See:** one row "On the way: Green Hills pages, ... to get", no mob's name, no eye; at most three "On the way" rows, then "and ... more on the way". Click that row: they open, your next step still first; "fewer on the way" closes them.
- [ ] (26.53.5) Click the pages' row. **See:** the missing pages by chapter with prices, and the chance of any. Right-click, hide it: gone as one, and no step to buy them. Put it first: the arrow goes to where they drop.
- [ ] (26.53.5) After a scan at an auction house that lists pages. **See:** one step "Buy ... Green Hills pages at the auction house (about ...)", each page in Flow Auctions' list, and no step for those too dear. Booty Bay only after a scan there.
- [ ] (26.53.5) Have Flow Seller sell a quest item, take its quest, open a vendor again. **See:** "bought back ...: a quest of yours asks for it now", before anything is sold, and it isn't sold again.
- [ ] (26.53.5) Get every page of one chapter. **See:** its hand-in on the route, the other chapters waiting ("3 pages to get").
- [ ] (26.53.4) As a druid out of a city, alone, in Cat Form, with Mark of the Wild and Thorns off (after a death, or right-click them away): press your buffs key (F), and again. **See:** the button up with its edge pulsing; Mark of the
  Wild, then Thorns, then Cat Form, one a press. With "Flow Look's key" on that button: after the last one F targets your step's mob again, and in a fight it did so all along.
- [ ] (26.53.4) The same in Travel Form with Thorns off, running or standing (since 26.53.296). **See:** Thorns on the key, then "Back into Travel Form".
- [ ] (26.53.4) In a group before a dungeon, press the key over and over. **See:** each person's name under it in turn, Mark of the Wild for all, then Thorns for all, your own target unchanged. Send one far away: the others go on. Low on
  mana: a chat line says who still lacks one. Then `/reload`: the diagnostics' "the buff cycle" have each press with "cast".
- [ ] (26.53.4) Eat a buff food, let it run out near a kill step. **See:** that food on the key, not another kind; with it on, no elixir or scroll after it unless you used them together.
- [ ] (26.53.4) Target a mob far off with Thorns off, then walk up. **See:** Thorns offered from afar, not once it's near enough to pull. No row of small buff icons anywhere.
- [ ] (26.53.3) Click your Cat set's icon, then put on a better piece for it from your bags, by hand, with your shirt or tabard slot empty. **See:** in a second or two, "Your Feral (Cat) set now has what you're wearing", and after a
  `/reload` the diagnostics' "--- keep sets" says how the game answers for an empty slot ("nothing at all": that was the cause; "nil": it was something else).
- [ ] (26.53.2) In Stranglethorn with the Green Hills quests in your log, point at a Bloodscalp troll. **See:** "Flow: Green Hills pages: ... you need, about 1 in ... kills drops one" and "Hold Ctrl for details", no line about the Pendant of
  Myzrael (nor, since 26.53.65, Questie's own "[35] Crystal in the Mountains", with its "!" for drops off). Hold Ctrl. **See:** which pages, which chapters, and last the pendant, "rarely"; let go: short again.
- [ ] (26.53.2) Put one of the pages you need in your bank or mail, close it, point at the troll with Ctrl. **See:** that page isn't in the list.
- [ ] (26.53.2) Point at a mob that drops one thing for one quest. **See:** its line as before, "... from it", and with Ctrl who else drops it. On a camp's row in the Flow Tracker with Ctrl: the tooltip stays on the screen.
- [ ] (26.53.1) Wear your Cat set, note one ring and your trinkets, press Build sets under your bags. **See:** each spec's gear goes on in turn, a line for each, then "Your own gear is back on." and it is, each ring on its finger. Click the
  Bear icon. **See:** bear gear, no cat piece.
- [ ] (26.53.1) Put one Bear piece in your bank, press Build sets. **See:** "Your Feral (Bear) set is as it was: ... is in your bank." and the Bear set still has it.
- [ ] (26.53.1) Press Build sets and click another set's icon at once. **See:** "Flow stops building gear sets and puts on ...", and that set is on at the end.
- [ ] (26.53.1) Press Build sets and `/reload` at once. **See:** some seconds after, your own gear goes back on.
- [ ] (26.53.1) Right-click the Cat icon, "Save what you wear into your ... set" with another helm on, then the menu again. **See:** "Back to how it was before you saved your gear into it"; click it: the old helm is in the set again.
- [ ] (26.52.127) Alone, below level 40, with The Vile Reef in your log: look at the Flow Tracker's locked steps. **See:** its tablet waits, "among elites", with a name, levels and "at level 40"; its hand-in says why it waits. After a
  `/reload` it's locked from the start, and the diagnostics' "--- elite areas" has it with about 11 of 18, and a time under 1 ms for the route's build.
- [ ] (26.52.127) Right-click that step, "Add to my custom route". **See:** it's on the route with "(elites)", its tooltip names the elites. Go toward it. **See:** once, some 250 yards before it, "Elites ahead: ..." on the screen and in chat,
  not again beside it. Join a group instead: it comes back by itself. Leave the group while you stand at it: it stays.
- [ ] (26.52.127) Walk through three or four zones. **See:** no quest giver in a town or an ordinary camp is held as "among elites"; no stutter as you come into a zone. In "--- elite areas", the longest frame is under about 5 ms.
- [ ] (26.52.126) With an unbound upgrade worth 5g or more in your bags (Ring of the Underwood), point at your Cat set's icon. **See:** "Better for it, but not put on:" and the ring, with its price. On the ring itself: a yellow arrow, and
  "Waits: better for" on its tooltip. Click the icon. **See:** one chat line about the ring; click again: no second one.
- [ ] (26.52.126) Click "sell it or wear it" in that chat line. **See:** the menu with both, no error window. Choose Wear. **See:** the ring goes on (say yes if the game asks to bind it), chat says so and which other set takes it later. Click the
  Bear icon. **See:** the ring is on there too, and `/reload` shows both sets with it. Then the same two answers on an icon's right-click menu.
- [ ] (26.52.126) With two better rings or trinkets in your bags, click the set's icon once. **See:** both go on, the set is saved, and no green arrow for that spec is left in your bags.
- [ ] (26.52.126) Visit your bank with a piece in it that's better for a spec, close it, point at that spec's icon. **See:** the piece, "take it out of your bank first".
- [ ] (26.52.125) Open the map with a profession step to do. **See:** one row of tabs under the Flow Router's title: the step ("!" and its words), then each gathering profession's icon and skill, nothing cut or
  over the edge. Sweep the mouse up and down across the row, then slowly along it. **See:** nothing opens. Rest on one. **See:** its drawer over the steps, none of which moves; its first line says the profession,
  its skill and what's here. Go along to the next tab: at once. Go down slantwise into the drawer past a neighbour. **See:** it doesn't switch. Leave. **See:** gone in a moment.
- [ ] (26.52.125) Click a tab. **See:** a gold line under it, the steps move down. Rest on another. **See:** that one over it, no step moves; leave, the first is back. `/reload`, open the map. **See:** still open.
  Click it again. **See:** closed, and it stays closed under the mouse. Open one and press the - at the row's right end. **See:** closed.
- [ ] (26.52.125) Rest on the step's tab. **See:** what, how far, which zone and why, all words inside the drawer; its place on the map. Its line puts it on your custom route. In a zone with no herb for you: Herbalism is grey
  and says so. In a fight: the same, "Blocked actions" empty after a `/reload`.
- [ ] (26.52.124) Point at gear in your bags. **See:** "vs your gear" and each spec's icon with a green plus, a red minus or a yellow 0, the same way as the arrows on the item's icon. Hold Ctrl. **See:** what each is held against, and "Its score" in white.
- [ ] (26.52.124) Point at something you're wearing, then at a quest reward, a vendor's gear, and an item linked in chat. **See:** worn: the score in white and "You're wearing this"; the others as in your bags. No number in a spec's colour.
- [ ] (26.52.123) With Cat and Bear ticked under "Keep set for", open a quest whose rewards are better only for the bear. **See:** the green arrow on it, no coin, and on its tooltip "Best for Bear: +6" with why. Turn it in.
  **See:** the same words in chat. Untick Bear and open it again. **See:** the coin on the one that sells for most.
- [ ] (26.52.123) A loot roll, or `/flow roll` and a Shift-clicked item, on gear better only for a set you keep. **See:** "upgrade ... for" that spec, Need.
- [ ] (26.52.122) With a quest's thing in your bank (Compendium of the Fallen), look at Flow Quest Log, its text, Flow Dungeon Quests, and the Flow Tracker inside that dungeon. **See:** ready to hand in, "in your bank", nowhere "to do". Take it out.
  **See:** the words about the bank are gone.
- [ ] (26.52.122) Leave something a quest collects in your mailbox (cloth, say) and close it. **See:** no step to collect it, one to take it out of the mail.
- [ ] (26.52.121) With one trinket on, the other slot empty and a second trinket in your bags, press the Flow key for "Equip ... (that slot is empty)". **See:** both are worn, nothing came off, and the key doesn't offer to swap them. The same with rings.
- [ ] (26.52.121) Untick a spec under "Keep set for" and point at a piece of its saved set in your bags. **See:** if Flow would sell it, it says "in your ... set, which you don't keep". Tick it again: it's kept.
- [ ] (26.52.120) Go into a dungeon with a quest of yours to do in that wing (Scarlet Monastery Library with Test of Lore is a good one). **See:** in chat, within about ten seconds, "in the Library, yours to do:" and a line for each thing,
  "Don't miss" on what lies there to pick up. The Flow Tracker's "Next boss" is one of this wing's.
- [ ] (26.52.120) Beat the wing's last boss with something left. **See:** two seconds after the fight, Flow Dungeon Reminder in the middle of the screen with each thing left, and the tracker's rows marked "Still here". Pick the thing up. **See:** the
  window goes by itself.
- [ ] (26.52.120) With something left, begin your hearthstone inside and stop it. **See:** the reminder at once. Press Got it, begin it again. **See:** nothing more this visit. `/flow dungeonleft` shows it again.
- [ ] (26.52.120) Walk out with something left. **See:** "Something of yours is still in the Library: go back in." With that wing on your route, its entrance is a step with "Still in there: ...". Die inside and walk back. **See:** no such message.
- [ ] (26.52.120) Pick up a quest's thing inside, `/reload`, and read the diagnostics' "left in a dungeon". **See:** the visit with what was left and when each notice came or why it didn't, a copy number ("189-..."), and under "things picked up in
  dungeons" the place by the game's name. Reset the dungeon and go in again: a new visit, with no boss beaten.
- [ ] (26.52.119) Carry a 12-slot bag, wear 12s or bigger, with smaller bags in the bank's bag slots. **See:** its tooltip says it's kept, "bigger than a 10-slot one in your bank". Open the bank. **See:** Flow Banker's Summary lists it under "Into a bag
  slot of the bank". Click "Swap bag". **See:** it's in the bank's bag slot, the 10-slot one is in your bags and marked to sell, nothing is on your pointer, and no "action blocked".
- [ ] (26.52.119) Put something in a small bank bag and look again. **See:** the button is grey, and pointing at it says to empty the bag first. Swap it by hand: did the things stay in the new bag?
- [ ] (26.52.119) `/reload` after the bank, and read the diagnostics' "bank bags". **See:** the bank's bags with the sizes they have, each with its item and equipment slot, and no container with the keyring's 32 slots.
- [ ] (26.52.119) Sell one thing with Flow Seller and one by hand, buy one back, `/reload`. **See:** both in the diagnostics' "vendor sales", with why, "sold by you" and "(bought back)".
- [ ] (26.52.118) With a locked box and a Skeleton Key you lack the Blacksmithing for, point at the box in Flow Seller. **See:** "locked: a rogue with lockpicking N opens it; your ... Skeleton Key needs Blacksmithing N (yours is N)", the numbers as on the
  key's own tooltip.
- [ ] (26.52.117) As a druid in Bear Form, look at the heal button. **See:** its key is Frenzied Regeneration, Shift and Ctrl still Regrowth and Healing Touch. Pull, press it with some rage. **See:** it's cast and you're still a bear. Leave the
  form in the fight. **See:** the key's icon is Rejuvenation, and it casts that. Back to Bear Form: Frenzied Regeneration again.
- [ ] (26.52.117) Carry a healing potion and a bandage, and no seed for Rebirth. Pull something as a bear. **See:** Ctrl + Shift on the heal button is the potion, Alt the bandage. Press Ctrl + Shift + its key. **See:** the potion is used and you're
  still a bear. After the fight: Revive is on Ctrl + Shift again.
- [ ] (26.52.117) Flow Buttons, the heal button's Heal options: untick "Emergency heals you carry". **See:** no potion or bandage there at the next pull; Frenzied Regeneration still is.
- [ ] (26.52.116) Press Ctrl + Shift + F five times, out of a fight and in one, then `/reload` and read the diagnostics' "presses of buttons 2 to 4". **See:** for each, "F went down" with "left Ctrl + left Shift", "CTRL-SHIFT-F bound to
  CLICK FlowButton4:caremore", then "button 4 clicked ... going down". The first of the three that's missing or says something else is where it goes wrong.
- [ ] (26.52.115) As a druid, note the four small icons of the heal button and of the button with cures and buffs. Go Cat Form, Bear Form, pull something, `/reload` in a form. **See:** the same spell on the same press every time. Only Revive's
  press goes empty in a fight: a faint square, its "C+S" still there. Point at it. **See:** "kept for Revive".
- [ ] (26.52.115) Hold Ctrl then Shift, let go, then Shift then Ctrl, out of a fight and in one. **See:** the fourth small icon ringed green on all four buttons, the empty one too. Press F with both held. **See:** what that
  icon shows is cast. If not: `/reload`, and the diagnostics' "presses of buttons 2 to 4" say after "keys held" what the game had down.
- [ ] (26.52.115) Pull in Cat Form with Fight on button 2, go Bear Form in the fight. **See:** button 2's big and small icons become Bear Form's within a moment, and each casts what it shows. Back to Cat Form, then end the fight.
  **See:** they're Cat Form's again.
- [ ] (26.52.114) With a finished quest whose giver has a next part, and another quest done where that part is. **See:** the hand-in comes before that quest on the route; pointing at the hand-in says "Opens ...",
  at the other "Waits for ..."; the next part isn't on the map, in the tracker or in the step count. Hand it in and take it. **See:** both are done in one visit, and the arrow doesn't turn back on the way.
- [ ] (26.52.114) Stand among that quest's mobs instead, or put it first with its ^. **See:** it's done now, not put off. `tools\read-diag.ps1`, "--- look ahead": each hand-in, what it opens, counted or why not, both trips in yards.
- [ ] (26.52.111) Flow Edit Mode, Flow Buffs and Flow Cooldowns both showing. **See:** Flow Buffs' box is round all its rows and icons. Drag Flow Cooldowns under it, a little off. **See:** an upright line at
  the left edges (or the middles), a level one where they meet, Flow Buffs outlined. Let go. **See:** it settles on both, close under with a small gap. Size one with Ctrl + wheel and do it again. **See:** as
  exact. Drag Flow Buffs. **See:** Flow Cooldowns stays. Try a button beside a unit frame, and the arrow near one (its middle only).
- [ ] (26.52.111) Right-click a buff with "Collapse always-on buffs" on. **See:** the plain icons at the left, as much room over them as under. "Icons across", then "Icons up and down": each choice. **See:** the icons move at
  once, the rows with a timer don't. Set Look to Icons, fewer than fill a line. **See:** Icons across moves that line. Grow left with nothing picked. **See:** from the right, as before.
- [ ] (26.52.111) Right-click a cooldown icon, "Line up", Centered; use two or three cooldowns. **See:** the row spreads both ways and its middle stays. Flow Edit Mode, click it, then Flow Buffs. **See:** the same choices as
  buttons in the options window, every word inside its button.
- [ ] (26.52.109) Open the world map with a kill or collect step first, the clean trail on. **See:** its area in colour with a small mark on each spot, not only the disc. Point at other steps in the Flow Router
  and on the Flow Tracker. **See:** that step's area lights up alone. Untick "World map: show the area of a step". **See:** discs and dashes only. Tick it again.
- [ ] (26.52.108) Open the map in a zone where you've skinned something. **See:** under the Flow Router's title a tab each for Herbalism, Mining, Skinning and Fishing (the ones you have), the steps
  clear under them. Move the mouse over Skinning. **See:** the map lights where those beasts live. Rest there. **See:** the drawer opens down over the steps, the beasts with their levels at the
  left and the leather at the right, all words inside it. Go into it past the Fishing tab. **See:** it stays Skinning's. Point at a beast. **See:** only its places, and a tooltip with what
  skinning it gave you and the skill it needs. Leave. **See:** it closes and the map goes back to your step.
- [ ] (26.52.108) Point at Herbalism, then at one herb in its drawer. **See:** the nearest herbs, as before; then only that herb, everywhere in the zone. Click it. **See:** it stays on the map about 20
  seconds. Click Herbalism's tab. **See:** the drawer stays open and the steps stand under it, none hidden behind it. Click again. **See:** closed.
- [ ] (26.52.108) Walk past beasts you've never skinned, open the map, rest on Skinning. **See:** "Not tried yet" with their names in its tooltip. Skin one and look again. **See:** it has a line of
  its own with its leather. `/reload`, read-diag. **See:** "professions here" lists the same, and nothing new under "--- problems" or slow in "--- reload".
- [ ] (26.52.107) With Flow Buffs on, in a form and with Find Herbs on, cast a buff with a timer on yourself, then right-click a buff and tick "Collapse always-on buffs". **See:** the form, the
  tracking and any other buff with no time are plain icons in a line at the very bottom, from the left, the timed ones in rows over them; the bar hasn't moved. Point at an icon: its own tooltip.
  Untick. **See:** the rows that say "on" are back.
- [ ] (26.52.107) With it ticked, start a fight, change form in it and let a buff run out. **See:** no error; the icons and rows are right again at the latest when the fight ends. After a `/reload`,
  "--- aura tooltips" in read-diag ends with a "Flow Buffs:" line: every buff you know is always on is named after "always on:", none after "doesn't say it lasts for good".
- [ ] (26.52.106) With a step to accept or hand in a quest, click the eye beside it on the Flow Tracker, walk up and press Flow Look's key. **See:** they're targeted, a star over their head, nothing
  cast, no message in the chat, "Blocked actions" empty after a `/reload`. Press again. **See:** the star stays. Accept the quest. **See:** the eye goes off.
- [ ] (26.52.106) With "Out in the world" on button 4 and an eye on common mobs, press button 4's key. **See:** it shows your tag spell and "Look for ..." or "Target and tag ...", and does what Flow
  Look's own key does. Loot and skin with it in between, fish with an eye on. **See:** those come first. Eye off: the button is as before. In a fight: its fight spells.
- [ ] (26.52.106) `/flow look`, right-click the Key box (no key). **See:** the small Flow Look button is gone while button 4 does it; Flow Top Bar's Look shows button 4's key.
- [ ] (26.52.105) With an eye on common mobs, press Flow Look's key with one far away (it's targeted, "out of range"), then run past another one. **See:** the button says "Closer: ..."; one press
  targets the near one and casts your tag spell on it. `/reload` and read "--- look". **See:** that press says "switched to the closer one" (or "NOT the closer one": then the game takes no
  nameplate in a macro and its search by name isn't by distance), and the far presses say "range out", not "range not known".
- [ ] (26.52.104) `/reload` three times, a minute apart, then read-diag. **See:** each is seconds shorter than before; "--- reload" (the last section) has two or three lines, each with
  its parts, none "?" on the newest; "leaving" is about 2 s with self-tests; the long frames say how much was Flow's.
- [ ] (26.52.104) Type `/flow test`. **See:** it says how many are left and about how long, you can go on playing, and it ends with "is tested whole". `/reload`, read-diag:
  the third line says "tested whole ... 0 failed".
- [ ] (26.52.104) `/flow banker`, Prices, and type a name in the search. **See:** the list follows each letter at once, with the right prices and names, in order.
- [ ] (26.52.103) With Flow Look's key set up before (mouse button 5): `/reload`, wait 10 seconds. **See:** one line in the chat that the key is Flow Look's only while it looks. In the game's key
  bindings put mouse button 5 on an action button with a potion. With nothing to look for, press it: the potion. Click an eye: Flow Look's key text turns from grey to white, a
  press targets. Eye off: the potion again. **See too:** no `/reload` in between, and after one it's the same; "Blocked actions" is empty.
- [ ] (26.52.103) With an eye on a mob outside, walk into a dungeon. **See:** the key's text is grey and the key does your action bar's; outside again it's Flow Look's. In the dungeon, set a
  mob in `/flow look`. **See:** the key is Flow Look's in there.
- [ ] (26.52.102) On a quest for several kinds of mob in one place, finish one kind with more of them in sight, in a fight too. **See:** its count and its dot go together, at once; the other
  kinds keep theirs, and so does the finished kind if another step needs it.
- [ ] (26.52.102) Type a name in `/flow look`, then click an eye on the Flow Tracker, open `/flow look` again and change only the key. Finish that mob's count. **See:** Flow Look goes back to the
  name you typed, and the finished mob never comes back.

- [ ] (26.52.101) Flow Router on Shortest: click the ^ of a step further down. **See:** it's the top row, every other step still listed after it, Custom route
  ticked, the route and arrow orange, and the bar under the Flow Tracker: "Custom route: <step> first, then the rest". Click a second ^. **See:** the second
  first, the one before it next, then the rest; the bar names both in that order.
- [ ] (26.52.101) Click Shortest. **See:** blue at once, no bar, the arrow back on the step it was on before your clicks. Click a ^ again, then the bar.
  **See:** the same.
- [ ] (26.52.101) Put a quick step first and do it. **See:** "Back to Shortest." once in chat, the route blue, no bar.
- [ ] (26.52.101) Point at a ^ and press and let go of Ctrl. **See:** a line under the ^ and "Only this quest" while it's held, "Do
  this first" without. Ctrl+click it. **See:** only that step's quest left, the bar: "Custom route: only ...". A plain click on another then joins it.
- [ ] (26.52.101) On Shortest, the same plain click from a step's right-click menu, its card, a link in Flow Improvements, "Do this dungeon first" and
  Flow Quest Line's button. **See:** each goes to the top and nothing else leaves the route.
- [ ] (26.52.101) Put two steps first, `/reload`. **See:** both still first, the bar the same; "--- broken promises" has nothing from these clicks.
- [ ] (26.52.101) With Flow Planner, Auto or professions mode on, click a ^. **See:** the step first, the bar says "..., then" the mode, and the mode still on after it's undone.
- [ ] (26.52.100) With a quest for three kinds of mob (Call to Arms: Witherbark Axe Thrower, Witch Doctor, Headhunter), click the three eyes on the Flow Tracker one after the
  other. **See:** each lights and the others stay; the `/flow look` window and Flow Top Bar name all three. Click one again: only it goes off. Ctrl + click one: only it is on.
- [ ] (26.52.100) Right-click an eye, then the step's row. **See:** "Every mob of Call to Arms (1 of 3 on)" in both menus; a click lights all three, another turns all three off.
- [ ] (26.52.100) With all three on, stand near two kinds, one clearly nearer, and press the key. **See:** the nearer one targeted and tagged. Point at an eye: what's on, which one
  a press takes, and who has no room in the macro, if anyone. Finish one kind's count. **See:** its eye goes, the other two stay lit.
- [ ] (26.52.100) `/flow look`, change the key (F12 to mouse button 4). **See:** the text by Flow Look's button changes at once, no `/reload`; Flow Top Bar and the eye's tooltip too.
  The same with `/flow look key F9`: F9 targets, the old key doesn't. Then change it in the game's own Key Bindings: the text follows.
- [ ] (26.52.99) With an eye on common mobs and other players about, target one someone else tagged and press Flow Look's key a few times. **See:** nothing cast; under its
  button "someone else's". Then run to a free one, pressing on. **See:** it's targeted and tagged as soon as it's in range, no pause close up.
- [ ] (26.52.99) The same, but let a mob attack you on the way (stand by the taken one, or pull with a hit). **See:** in the fight the key casts your tag spell on the live enemy
  you have targeted; with none targeted it finds one of the names and tags it.
- [ ] (26.52.99) Kill one, and with its corpse at your feet and another in range, press. **See:** the live one is tagged (this and the taken one nearest use a nameplate in the macro:
  if they fail, the "--- look" lines after a `/reload` say so).
- [ ] (26.52.99) Press while too far, right after a cast, and in a form that casts no tag spell. **See:** "out of range", nothing, "no tag spell in this form"; no chat lines. `/reload`
  and read "--- look". **See:** "presses that cast nothing, kept over reloads" with those presses and the macro's lines; they're still there after another `/reload`.
- [ ] (26.52.99) `/flow look` with the key set up. **See:** both steps still ticked, with mobs in sight too; "Blocked actions" is empty after a few fights.
- [ ] (26.52.97) `/flow look`, pick a mob, click the Key box. **See:** "Press a key or a mouse button for Flow Look" over the window. Press a mouse side
  button over it. **See:** the box says "mouse button 4", both steps ticked at once, and pressing it targets the mob.
- [ ] (26.52.97, 26.52.103) Click the box again and press F12 (on the bag). **See:** step 2 says F12 is Flow Look's while it looks, and the bag the rest of the time; both are so.
- [ ] (26.52.97) Click the box and press Escape. **See:** only the waiting ends, the window stays, the key is as it was. Right-click the box: no key.
- [ ] (26.52.96) With a step whose area is on the minimap, point at it. **See:** a tooltip with a coloured square, the quest, the thing and its count, "from" the mobs,
  "Step 1: where the arrow leads"; the area brighter. Move off the area, then off the minimap. **See:** the tooltip goes and the area is as it was, at once.
- [ ] (26.52.96) The same at the nearest and the furthest zoom, with "Rotate minimap" on, and indoors. **See:** the tooltip comes just where the area is drawn.
- [ ] (26.52.96) Point where two steps' areas lie over each other. **See:** both named, the arrow's first, the squares in the areas' two colours; Ctrl adds the details.
  The Flow Tracker's and the Flow Router's step numbers have those colours too.
- [ ] (26.52.96) In an area, point at a herb, a quest's dot, a player and a flight master on the minimap. **See:** the game's tooltip, Flow's right under it, nothing twice. Click to ping,
  turn the wheel, right-click. **See:** all as before. Point at another add-on's minimap button in an area. **See:** only that button's tooltip.
- [ ] (26.52.96) Point at a row of the Flow Tracker, then the Flow Router. **See:** that step's area bright on the minimap, the arrow's fainter. Then open the world map and point where
  areas overlap (Steps on the map: all). **See:** each named; a click opens the first.
- [ ] (26.52.96) `/reload` and read "--- areas pointed at" and "minimap areas" and "area tip" in `/flow perf`'s part of the diagnostics. **See:** the last few places you
  pointed at and which tooltip said it; "minimap areas" no dearer than before (it was about 2 ms a second), "area tip" next to nothing; nothing under "Blocked actions".
- [ ] (26.52.95) In a zone with a quest whose mobs are everywhere and two or more steps with one place (Arathi: Surgical Spidersilk and the Dabyries' farm). **See:** the arrow
  on a step with one place; right under it "On the way: Surgical Spidersilk 5/12 (Plains Creeper all around here)"; the spiders still marked. Walk through them: the arrow stays.
- [ ] (26.52.95) Click that row. **See:** its card says why the arrow isn't going there yet and after which step it will. Open the arrow's panel. **See:** it's under "Along the way".
- [ ] (26.52.95) Click its ^ in the Flow Router. **See:** the arrow goes to it, and stays. Take the pick back: the arrow is on the fixed step again.
- [ ] (26.52.95) Finish the steps with one place. **See:** the arrow leads to the spiders, then to the hand-in; "--- broken promises" has nothing new after a `/reload`.
- [ ] (26.52.94) With a step for common mobs (Plains Creeper or Giant Plains Creeper), click its eye and press Flow Look's key near some. **See:** one is
  targeted, no sound and no chat line as each shows. Kill it and press again: the next one. The step done: the eye goes, and the key looks for them no more.
- [ ] (26.52.93) With To Steal From Thieves (or any quest for a named mob) on the Flow Tracker, look at its row. **See:** a faded eye at the row's
  end, left of a quest item's icon if it has one, over no text; none on a hand-in to someone who stands still. Point at it: what a click does, and the key.
- [ ] (26.52.93) Click it. **See:** the eye bright; Flow Top Bar's Look item and the `/flow look` window name the mob. Click it again: all go back.
  With `/flow look spider` typed first: "spider" is back after the second click.
- [ ] (26.52.93) Click one eye, then another. **See:** both bright. Loot the first mob's item. **See:** its eye gone, the other still bright.
- [ ] (26.52.93) Wait beside the mob's spot for it to come back. **See:** a sound and a chat line as it appears, or "someone else has tagged it".
- [ ] (26.52.93) Click an eye in a fight. **See:** no error, the eye bright at once; after the fight the macro "Flow Look" names the mob.
- [ ] (26.52.93) With Flow Look's key on F12 and F12 still on the bag, point at the eye. **See:** what F12 does now, and where to change it.
- [ ] (26.52.92) With a quest for something two kinds of mob drop, hold Ctrl over one. **See:** each with its chance, "N s a kill, about M each", the
  quickest first, and "too few kills to tell yet" or "fastest for you". In a fight: the chances only.
- [ ] (26.52.92) Alone, kill, loot and heal up after six of them, walking between, then `/reload`, and read "--- speed" in the diagnostics. **See:** "6 fight(s)
  counted, 6 with the time afterwards", seconds afterwards and walking that look right, few "not seen to die", and "started walking" above 0.
- [ ] (26.52.92) Once one is "fastest for you", point at the step. **See:** one line: "7 to go: about ... from ..., about ... from ...".
- [ ] (26.52.91) In a zone where you have quests, `/flow questlog`. **See:** "This zone (its name)" ticked, only its quests, "12 here, 18 elsewhere: show all"
  under the count. Click that, then the tick, then the tick again: all, the zone's, all. Nothing overlaps from the tabs down to the headers.
- [ ] (26.52.91) Leave it open and ride into the next zone, then into a city with none of your quests. **See:** the tick's name and the list follow; in the city
  every quest, and "no quests here, showing all".
- [ ] (26.52.91) Click "Worth dropping". **See:** only quests that say why they could go, from every zone, each with Drop (which asks). Click it again: the zone's
  quests, as before. With none to drop it's grey: "Worth dropping: none".
- [ ] (26.52.91) Zones tab, untick This zone. **See:** a line for each of your questing zones within a few seconds and no stutter; the Zone header's menu ticks
  "All your questing zones". Then a step's "Open in Flow Quest Log" for a quest in another zone: it's there, lit, This zone off.
- [ ] (26.52.90) Hold Ctrl over a beast near your level. **See:** "Skinning: needs N, you have M" with how likely a point is, in its colour, and "Dropped for you" once you've
  looted one. Let go. **See:** both gone. Over a player, a pet, a critter and a town guard: neither.
- [ ] (26.52.90) Kill, loot and skin three of a kind alone, with auto-loot on. **See:** with Ctrl, "too few to say yet (3 looted)" and "Skinned by you: too few to say yet (3)":
  three, not six. Loot one more in a group. **See:** still 3 looted.
- [ ] (26.52.90) Point at a looted corpse before you skin it, with Ctrl. Then `/reload` and read "--- skinning" in the diagnostics. **See:** the corpse's own words with their
  colour, and a count of your points per tries that matches what you saw in chat.
- [ ] (26.52.90) Point at a quest mob without Ctrl. **See:** the same lines as before, each once.
- [ ] (26.52.89) Open Flow Improvements with Apothecary Gloves (or any "+N" profession gear) in your bags. **See:** no "Hold ... until" row for them. Hover them and
  hold Ctrl. **See:** "Keep: +2 Herbalism while you wear it" under the score when they're no better for any role, and no "Sell".
- [ ] (26.52.87) In a zone with a quest that a quest from another zone leads to (Arathi Highlands: Sigil of Strom, with Trollbane at Grom'gol not done), with the
  zone ticked. **See:** "Accept: Sigil of Strom" is a step while you're in the zone, and its card says "Trollbane, from Nimboya in Stranglethorn Vale, leads here".
  Talk to its giver. **See:** auto accept takes it (with Flow's route ticked). "--- lead-ins" in the diagnostics lists each such quest, held or free, with yards.
- [ ] (26.52.87) A new tauren in Mulgore: **See:** A Humble Task's first part is the step, not the second.
- [ ] (26.52.87) Take a quest, fold its heading in the game's quest log, `/reload`. **See:** its steps stay on your route. Drop a quest: `/flow journal` says it
  "left your log without a hand-in".
- [ ] (26.52.86) With a "Fly from ..." step first, talk to that flight master, close the window, type `/flow transit`. **See:** its lines down to "last choice", no error.
- [ ] (26.52.84) With Blood in the Streets (or any quest far off) in your log and many quests to pick up around, look at the end of the route in the Flow Router
  half a minute after a login. **See:** that quest is on it, after your zones' steps. Then `/reload` and `tools\route-check.ps1`. **See:** no line says
  "CHECK: Flow has a step for it", and "--- off the route" in the diagnostics gives every step a reason.
- [ ] (26.52.84) At an auction house click Read prices and walk away while it reads the whole list. **See:** no stutter as the window closes. Come back within
  five minutes and click Post on a row. **See:** it posts at the first click.
- [ ] (26.52.84) With Flow Banker open on Prices or In the bank, walk away from the bank. **See:** no stutter; the window stays and fills in a moment.
- [ ] (26.52.85) Right-click the Flow Router; under Order click "Auto". **See:** chat says it's on, then within a minute names a
  zone and why; the Router's title and the line under the Flow Tracker say "Auto: <zone>, N quests at your level".
- [ ] (26.52.85) Play a zone with it on. **See:** the arrow stays in the area while you have something to do there, with vendor and hand-ins on the way.
  When it's done chat says so and names the next zone. Write down any step that took you away early.
- [ ] (26.52.85) Open Flow Quest Log with Auto on. **See:** quests elsewhere read "parked: ..." with the reason, low ones nothing needs read "Could drop", a
  finished one never does. Open the card of a low quest that's on the route. **See:** "It's needed for ...".
- [ ] (26.52.85) Click the Auto line. **See:** what it's doing now, "Skip <zone>", "Choose zones", "Turn Auto off"; each does what it says.
- [ ] (26.52.85) With Auto on add a step to your custom route. **See:** the custom route leads and the line says Auto waits. Clear it. **See:** Auto goes on.
  Turn Auto off. **See:** the zones you had ticked are ticked as before.
- [ ] (26.52.85) After a while with it on, `/flow perf`. **See:** "Auto: weighing the zones" and "quest purposes" at a few ms a frame, no new hitch in "--- problems".
- [ ] (26.52.82) With spells to train, open Flow Improvements. **See:** one row, "N spells to train at your class trainer, about ...", with a place. Click it.
  **See:** the spells under it, those you use first. Click again. **See:** folded away.
- [ ] (26.52.82) As a druid with Teleport: Moonglade and the hearthstone ready, type /flow training. **See:** Loganaar and the Thunder Bluff trainers, each
  with minutes there and back, and Moonglade chosen when it's quickest. When the row says it's a trip, the route has the step at that trainer.
- [ ] (26.52.82) At a "Set hearthstone" step in a city without your class's trainer, open its card. **See:** "Undercity has no druid trainer: yours are in ...".
- [ ] (26.52.81) Right-click the Flow Tracker, Dungeons. **See:** a box at the left of each dungeon, empty when it's off. Click one. **See:** it ticks and the
  menu stays. Ctrl + click a name. **See:** the same. Click a name. **See:** that dungeon's own menu; "< Dungeons" goes back.
- [ ] (26.52.81) In the same section point at "Only those I have quests for". **See:** which it unticks and which stay. Click it. **See:** those boxes empty.
- [ ] (26.52.81) Open the world map on a zone, right-click the Flow Tracker, Map. **See:** two headings, "your map now" on the zoomed in one. Zoom the
  map out to the continent and open it again. **See:** it's on the other. Pick 3 zones, then 5 steps. **See:** three marks zoomed out, five steps zoomed in.
- [ ] (26.52.81) In the same menu, Zones. **See:** no map choices there; Mulgore and Ashenvale say "done: ... far below you" or what waits, not "20 left".
  Point at Thousand Needles. **See:** which quest opens the waiting ones, and where. Point at "Untick the ... zones with nothing for you now", then click it.
  **See:** it named them, they're unticked, and your route keeps the quests in your log. `/flow zones` has a line under each ticked zone with the split.
- [ ] (26.52.81) Open the world map. **See:** a Flow Dungeon Map tab left of Flow Quest Log's, windowed and maximized, over nothing of the map's. Click it twice.
  **See:** it opens on your next dungeon, then closes. In Flow Quest Log click Dungeons at the top right. **See:** the same window, on its quests.
- [ ] (26.52.83) Bags open, wearing one gear set: point at another set's icon. **See:** the pieces it would put on have a yellow border, the rest is darker; the
  tooltip lists each with what it replaces. Move away. **See:** all as before. Again with separate bag windows. Put one of its pieces in the bank first. **See:** "in your bank".
- [ ] (26.52.83) Click it. **See:** the lights go out, the set goes on, and what went on is what the list said, the pieces marked "better than the set's" too.
- [ ] (26.52.83) Drag an icon past another. **See:** its name goes with the mouse, a gold line shows where; it lands there, the bag window doesn't move, and the order is the
  same after a `/reload`. Right-click it: Move left, Move right, Order by name.
- [ ] (26.52.83) Right-click a set you're not wearing, Pieces, pick one, "Take it out: leave this slot alone". **See:** the set goes on for a moment, then your own gear is back;
  Pieces says "left alone" for that slot; clicking the set leaves it be. Then "Put in what you're wearing". Rename it (its place and picture stay).
  Delete one, then Deleted sets, Restore.
- [ ] (26.52.83) The same menu, "Open the game's Equipment Manager". **See:** the character window. Use a trinket from it, in and out of a fight. **See:** no "action blocked";
  "Blocked actions" is empty after a `/reload`.
- [ ] (26.52.80) With Apothecary Gloves (or any "+N Herbalism / Mining / Skinning / Fishing" gear) in your bags and that profession learned: `/reload`,
  open your bags. **See:** the profession's picture in the slot's top-right corner, also when the piece is in a gear set. After another `/reload`,
  "kept gear's tooltips" in the diagnostics. **See:** a line for each kept piece, "whole", with its "Equip:" words.
- [ ] (26.52.78) In a fight, `/flow settings`. **See:** Flow Settings in a window of its own;
  its ticks work; Escape and its X close it. After the fight type it again. **See:** the game's Options, the window gone.
  `/reload`: "Blocked actions" is empty.
- [ ] (26.52.79) With a locked box in your bags (an Iron Lockbox): stand still out of a fight. **See:** the Flow key doesn't offer it; the ! button has one low
  row, "Iron Lockbox is locked: a rogue with lockpicking 70 opens it", with what it fetches; no "Open 1 x Iron Lockbox". Have a rogue pick it. **See:** "Open Iron Lockbox" on the key.
- [ ] (26.52.79) As a druid whose Rebirth takes Stranglethorn Seed, with Maple Seed in your bags: `/flow reagents`. **See:** Rebirth's line names
  Stranglethorn Seed as the game wrote it. In the Flow Seller Maple Seed goes, "Rebirth now takes Stranglethorn Seed"; the ! button says to buy 5 Stranglethorn Seed.
- [ ] (26.52.79) `/flow classquests`, at the end. **See:** Tiger's Fury: "this game may not have it, so Flow doesn't advise it"; the ! button doesn't name Wisdom of the Guardians for it.
- [ ] (26.52.77) In the Alterac Mountains, by the ogres or the Syndicate. **See:** no yellow "!" over them, and no "quest drop: Pendant of Myzrael" in the
  Flow Tracker. Point at one. **See:** a grey line "Can drop Pendant of Myzrael (starts Crystal in the Mountains), rarely"; with Ctrl, from how many kinds.
- [ ] (26.52.77) `/flow quest`. **See:** a "quest drop" line for each such quest: marked or too rare, how likely, and since when it counts and why.
- [ ] (26.52.76) With an upgrade in your bags that isn't bound and lists for 10g or more: click the ! button. **See:** one row, its gain "or about ...g
  at the auction house"; the Flow key doesn't offer it. Right-click the row, "Sell it, don't wear it". **See:** the row says it goes to the
  auction house, the bag mark is the auctioneer's, and Flow Auctions, Sell lists it. Right-click it there, "Wear it after all". **See:** the Flow key offers it.
- [ ] (26.52.76) Post one you chose to sell, and let it sell (or come back). **See:** back in your bags it's still to sell, not to wear; once sold, `/flow banker`,
  the Flow Seller's Overrides no longer lists it.

- [ ] (26.52.75) Flow Top Bar, right-click the bag item, "Show bag slots". **See:** the backpack, four bags, the profession pouch, the keyring. Click the
  pouch. **See:** it opens. Out of a fight drag it off and back on. **See:** the slot empties, then shows it again; no "action blocked".
- [ ] (26.52.75) Click the keyring on the strip, then Shift-click the bag item, then right-click it, "Open the keyring". **See:** your keys open and close
  each time, or a line in the chat that says why not. Then `/reload`: "--- top bar" in the diagnostics has a "keyring:" line with what was tried.
- [ ] (26.52.75) Flow Edit Mode with one, two and three cooldowns up. **See:** the box lies over exactly the icons; the first icon doesn't move as others come
  and go. Try Grow: Up, Down, Left, Right, By its place, and Size 150%. **See:** the box goes with the icons each time.
- [ ] (26.52.75) Out of Flow Edit Mode, right-click a cooldown icon. **See:** Flow Cooldowns' options. Left-click one with an enemy behind it. **See:** the click
  goes through. Get one up in a fight you started right after a `/reload`. **See:** no error; the right-click works once the fight ends.
- [ ] (26.52.75) In Flow Edit Mode right-click the box over the cooldowns, then the one over Flow Buffs. **See:** each one's own options.
- [ ] (26.52.74) `/flow dungeonmap Scarlet Monastery Library`. **See:** one window on the Library's floor: dungeons at the left, floor buttons named
  after the wings, bosses wing by wing with the Library's in view. Point at Herod. **See:** the Armory's floor and "somewhere on this floor"; point away: the
  Library again. Click him, point elsewhere. **See:** the Armory stays; click him again to let go.
- [ ] (26.52.74) Same window, Quests, point at Vorrel's Revenge. **See:** Vorrel Sengutz in the Graveyard, Nancy Vishas in the Alterac Mountains marked elite, and
  Monika Sengutz to hand it in. With it in your log, leave the dungeon. **See:** a step for Nancy Vishas in Flow Router (or held, with why, while you're alone).
- [ ] (26.52.74) "Hide the list", then "Show the list"; click another dungeon. **See:** picture, bosses and quests all change. Do it once in a fight.
- [ ] (26.52.73) Outside a dungeon, with a run on your route: right-click the Flow Tracker, Dungeons. **See:** Flow Dungeon Map, Flow Dungeon Quests
  and "Dungeon key above the tracker", a line, then the dungeons. Click the first two. **See:** both on the dungeon whose entrance comes first on your route.
- [ ] (26.52.73) Flow Dungeon Map, "Dungeons...". **See:** a short list, yours first; "All the others, A to Z" pops out, fits the screen and scrolls
  with the wheel, with "N more" at its ends. Pick Excavation Site: Wetlands. **See:** "No picture of it in this game" and its quests, not an empty window.
- [ ] (26.52.72) With "Bank: put N stacks away" on the route, press Deposit at the bank, close it and run off. **See:** the step goes within a few seconds and doesn't come back until your bags hold new things to put away.
- [ ] (26.52.71) Flow Auctions, Sell, bottom left. **See:** "2 h", "8 h", "24 h" and "Auto", Auto lit; "Read prices" beside them, clear of "Post next".
- [ ] (26.52.71) Post something cheap to list, on Auto. **See:** its Post button's tooltip says the fee for 24 h; the game's Auctions tab shows a day left.
- [ ] (26.52.69) At the auction house, Flow Auctions, Sell, with a stack of 5 or more: press Post next until the list is empty. **See:** most of the
  stack first, then a few at a dearer price with "(a try)" on the row; pointing at a row's icon says why in one or two sentences.
- [ ] (26.52.69) Type your own price in a row. **See:** "(your price)", and it posts at that; the reset button brings Flow's back.
- [ ] (26.52.69) `/flow pricing`. **See:** two lines of how often each step sells, then a line for each thing in your bags.
- [ ] (26.52.69) Some days on, after your mail. **See:** what sold as a try is asked at that price now; what came back is asked less.
- [ ] (26.52.68) At the auction house, Flow Auctions, Sell: Alt + click a row's name, its empty space and its Post button. **See:** Flow Prices
  with that item each time, and nothing posted. Then point at the row (its slot lights up in your bags), type in a price box, and post one
  with a plain click: all as before.
- [ ] (26.52.68) Alt + click an item in Buy (its name, then its button), in Market, on Post next in the bar, in the Flow Seller at a vendor
  (the name, then Sell) and in Flow Banker. **See:** its chart each time; nothing bought, sold or switched. On a Flow Banker cell whose
  tooltip says "Alt-click: Flow may sell it again", that happens and no chart opens.
- [ ] (26.52.68) Hold Ctrl over an item on an action bar, then over the same one in your bags. **See:** "Alt + click it for its price chart" only
  in the bags. Untick "Alt + click an item: its auction price chart" in Flow Settings: the words and the click are gone everywhere.
- [ ] (26.52.66) With two or more finished quests to hand in at one camp with a flight master, and a next step you'd fly to, walk toward the
  camp. **See:** the hand-ins first from well before you arrive, then "Fly from ... to ...", then its step; a hand-in's card says
  "Before "...": it's where you leave from, and leaving it means coming back."
- [ ] (26.52.66) Hand them in one by one, walking about the camp. **See:** the first step never changes while you walk to it; the flight
  stays on the Flow Router's list behind them and is first after the last one. `/reload`: no new broken promise, and the diagnostics'
  "route settling" has "camp:" lines naming each hand-in there and why.
- [ ] (26.52.66) Pick the flight yourself, or open the flight map, with a hand-in left there. **See:** the flight stays first.
- [ ] (26.52.66) The same with 3 bag slots free or fewer, something to sell and a merchant you've met in that camp. **See:** the merchant
  there, not in the city at the trip's end.
- [ ] (26.52.65) From level 35 to 39 without riding, open Flow Improvements. **See:** "Save for your mount at level 40: about 100g (you have
  40.2g), 59.8g to go", and your best zone this week when one made 1g an hour or more over half an hour; one line, no hitch as you loot.
- [ ] (26.52.65) Open your race's riding trainer (any level; Kar Stormsinger in Bloodhoof Village for a tauren), close it, `/reload`, then
  `tools\read-diag.ps1`. **See:** under "--- mount", "read at" that trainer with the price its window showed, and each lesson it listed; the
  line in Flow Improvements has that price without "about". If it still says "no trainer read yet", the lesson's real name is in that list.
- [ ] (26.52.65) At 40 with less than the price. **See:** "Learn riding" locked, "needs 100g"; with enough it's on the route. After learning:
  how the first mount comes (the guides say a quest from the mount vendor), and no price on "Get your first mount".
- [ ] (26.52.65) A paladin or warlock from 35. **See:** "Your class quest at level 40 gives your mount and riding with it ...", no "Learn
  riding"; after the quest, whether you can ride.
- [ ] (26.52.64) Open the world map with the Flow Router beside it, profession steps on the minimap only, and a route whose title takes two
  lines ("... Finishing The Barrens, Desolace and Thunder Bluff first"). **See:** the professions line clear under the title, the steps clear
  under it; the same with a waypoint set (its line comes first); the last row clear of "Rows 1-20 of 31".
- [ ] (26.52.64) Point at that line. **See:** the route goes and the herbs' (or ore's) spots show in the hover colour, the nearest named,
  where the minimap's pointer goes too; the tooltip says how far, which zone and your skill. Move down to the steps: no flash of the route
  in between. Move off: the route is back.
- [ ] (26.52.64) Open another zone's map and point at it, then click it (with no profession step). **See:** the tooltip says which zone to
  open; after the click a banner says it too, and that zone's map shows the spot for 20 seconds.
- [ ] (26.52.64) With the map open, point at the professions line in the Flow Tracker. **See:** the same place on the map. The zone note at
  the tracker's foot stands inside it when it takes two lines.
- [ ] (26.52.63) With a dungeon run ticked, click a step for it in a zone you haven't picked. **See:** near the top of the card, "Why it's
  here: ... isn't one of your zones. It's for ..., a dungeon run you picked", what the quest is to it, and how to change it; the dungeon
  named once. Point at the row: the same words. Its (D) or quest line badge, then Text in Flow Quest Log: the same again.
- [ ] (26.52.63) Point at a quest step in one of your zones, a flight or zeppelin, a vendor and a trainer. **See:** the zone and "a quest in
  your log"; the step it leads to and that one's reason; what set the errand off. Hold Ctrl: what changes it.
- [ ] (26.52.63) Point at an area's row (several quests in one row). **See:** a "Why it's here:" under each quest's name; nothing cut off.
- [ ] (26.52.63) `/reload`, then `tools\read-diag.ps1`. **See:** a "why:" under each step of the plan, "every planned step has a reason", no
  "is on the route with no reason" under problems, and "zones check: the plan keeps to your zones" with a finished hand-in on the route.
- [ ] (26.52.60) Open the world map as a window, zoom out to the Eastern Kingdoms and hover Tirisfal Glades. **See:** its card, just
  outside the map, ends with "Undercity: Fishing 1", green from Fishing 75. The same for Durotar (Orgrimmar) and Mulgore (Thunder Bluff).
- [ ] (26.52.60) Point at Undercity there, then on Tirisfal's own map. **See:** the card is Undercity's; Ctrl lists its fish. Point at a pin
  on the city. **See:** the pin's tooltip, and the city's card at the other end of the map's edge, not over the tooltip or the map.
- [ ] (26.52.60) The same with the map full screen. **See:** the card in the corner; a tooltip over that corner hides it, one elsewhere doesn't.
  Untick "Zone info card" (right-click the Flow button on the map). **See:** no card anywhere.
- [ ] (26.52.60) `/reload`, then `tools\read-diag.ps1`, "zone levels". **See:** a line a city saying what the game names at its place on
  both maps, and "Flow's card" with that city's own number on both.
- [ ] (26.52.57) Right-click button 3. **See:** a short menu: its jobs, Reset to Flow's, Set up this button, Flow Edit Mode. Set up this
  button. **See:** Flow Buttons at its tab: jobs with "Flow suggests" and "on button 4" beside them, five presses, its keys, Swap,
  and which of hide / stay / always show it's on now, the same as the button did before.
- [ ] (26.52.57) On each button's tab open each Options, one after another. **See:** they open under their job, the window grows without
  its foot leaving the screen, no words over other words or past a button; hover a cut one for all of it. Then with one button only
  (All buttons, How many: 1), and with four again. **See:** your four as they were.
- [ ] (26.52.57) Untick a job on button 4, then Reset to Flow's on that tab. **See:** only button 4 changes; its keys, its place and a
  spell you chose on a press stay. All buttons, Reset every button to Flow's. **See:** it asks once more before it does anything.
  (Write your jobs down first: `/flow jobs print`.)
- [ ] (26.52.57) On a tab, View: another form; click a press and choose a spell; All situations. **See:** the list in the tab's place;
  a click on a line shows that situation; Back returns. Reset presses..., this button. **See:** Flow's again on this button only.
- [ ] (26.52.57) Pull something with the window open and tick a job. **See:** it's saved, the line says the buttons take it after the
  fight, they do, and "Blocked actions" in read-diag stays empty. In edit mode click a button. **See:** its tab.
- [ ] (26.52.56) `/reload`, then point at each Flow button and hold Ctrl. **See:** the jobs you had, with one Heal where there were two;
  button 3 (both heal jobs before) heals a friendly player you target, else you; a button that had only Heal your group says
  Heal (mouse) and heals whoever the mouse is over. The presses cast what they did.
- [ ] (26.52.55) With Out in the world on F: kill a beast and, with it still targeted, press F twice. **See:** the first press loots, the
  second skins, both from the moment the fight ends, also with a buff due; Q shows neither. The same at a herb or a vein: F.
- [ ] (26.52.54) Q and E Fight, R heals, F Cures, Buffs, Rest and Out in the world. `/reload`, at water with your pole on and a lure in
  your bags: press F for each step. **See:** the lure goes on, F casts, then says "Press when the bobber splashes" and reels in; Q shows
  none of it. Let Thorns run out with your line out: F still reels in, and offers Thorns no sooner than you stop fishing.
- [ ] (26.52.54) Get attacked with your line out. **See:** F is a click on its button again (its fight spell or nothing), Q attacks, no
  "blocked" message. Then loot and skin the corpse, and pick a herb at a gathering step: with F.
- [ ] (26.52.54) Out in the world back on button 1. **See:** Q does all of it, as before. Then read-diag, "presses of buttons 2 to 4":
  each lure pressed ends in "your weapon has a temporary enchant", not "the game waits for you to click what it goes on".

- [ ] (26.52.53) With a Blood Shard in your bags, `/reload`, wait ten seconds, hover it. **See:** Flow keeps it and names Mangletooth with six
  hand-ins, not "no quest Flow knows of". Then read-diag. **See:** "tested whole ... 0 failed", no new hitch in the first seconds.
- [ ] (26.52.52) `/flow plan`: drag the third stop above the second by its name, then move it back with its arrows. **See:** its name goes
  with the mouse, a gold line where it lands, the order changes at once and stays after a second or two; a plain click still opens a stop.
- [ ] (26.52.52) Drag the dungeon above the stop that opens its quest. **See:** it stops just after it, and an orange line says why.
  **Back to Shortest** (Flow's order until 26.53.265) puts all back. Then drag with Ctrl held: the window moves, not the stop.
- [ ] (26.52.52) Type part of a dungeon's, a zone's and a quest's name in Find; tick one of each. **See:** the results within a second or
  two of the first letters (the quests' names are read once), no stutter; they're on the route; Escape empties the box, a second one
  leaves it, a third closes the window. A quest you don't have: its pick-up step comes on the route.
- [ ] (26.52.52) With a dungeon ticked whose quests you've all handed in (City of Dalaran). **See:** it's grey in Flow Planner, and so is
  the dungeon in the Flow Router's Dungeons list, saying your quests there are all done.
- [ ] (26.52.50) `/reload` in Mulgore near Thunder Bluff, with a step in the city (the bank) and the hearthstone at Freewind Post.
  **See:** no "Fly from Freewind Post to Thunder Bluff"; the arrow leads along your trail to the lift. The step's walk in read-diag:
  "your trails lead into the city". The log has "Thunder Bluff: your trails lead in on foot".
- [ ] (26.52.50) Stand still a few minutes with a flight step first. **See:** the first step doesn't swap between two flights
  (route changes in read-diag; "went back and forth between two steps" stops counting).
- [ ] (26.52.49) Click a stop, a quest in it, Later, Could drop and a Drop button. **See:** the quests; Flow Quest Line; the
  reasons; the question before anything is dropped. Open the window from the Flow menu, Plan in the Flow Router's list
  and Flow Quest Log. Once in a fight. **See:** it opens, and Escape closes it.
- [ ] (26.52.48) Open Flow Quest Log and a quest's Text, then `/flow test`. **See:** no Flow Quest Log test fails, and both windows
  are up on the same quest after. Close Text and run it again: no test fails, and Flow Quest Log opens without it.
- [ ] (26.52.47) `/reload` twice, then read-diag. **See:** the third line says "self-tests: Flow 26.52.47 was tested whole ... 0 failed".
  If it says "NOT WHOLE yet ... so far", one more `/reload` each time until it does. Under "--- tests": the time together (it was 12.5 s on
  26.52.46), "set off by them", and the game's pace.
- [ ] (26.52.47) `/flow test`, and keep moving about. **See:** the game goes on; some seconds later "tests: N passed, 0 failed".
- [ ] (26.52.47) From the top of Thunder Bluff with the next step in Mulgore, walk a minute. **See:** no hitch each second; read-diag, "perf",
  "the way: a trail you've walked (or straight)" near 1 ms/s (it was 5.05 on 26.52.40). Stepping onto a trail you walked before, the arrow
  follows it within 12 seconds.
- [ ] (26.52.47) Flow Router, Route includes: untick and tick a kind. **See:** no freeze; its steps go and come back within a second.
- [ ] (26.52.46) Point at button 1 with nothing to press, then with a better ring or trinket in your bags ("Equip ..."). **See:** no
  line at the very top; for the ring, its own tooltip first, then "Button 1" and "Equip it (...)". Hold Ctrl, then Shift, and point at
  the small icons too. **See:** never a line at the top, at the end, or two together; each spell's name once at the top.
- [ ] (26.52.45) `/flow questlog`. **See:** zones stand in from their continent, quests in from their zone, no part of a quest left
  of its zone's name; What, Log, Quest, Line and Lv right under their headers; long names and reasons cut before Line, not over it.
- [ ] (26.52.45) In that list, a finished quest. **See:** "Hand in", who takes it, and no continent named again. The line at the top
  adds up to the headings' counts, in the same words. In the What header tick only "Hand in". **See:** only those.
- [ ] (26.52.45) Click the Zone header (at the left, over the headings) and tick one zone; Show all again. Then the Quest header:
  Level. **See:** the flat list from the left edge with its Zone column, as it was. Look at the Zones tab too: the same as before.
- [ ] (26.52.44) At level 33 to 42, without The Drowned City among your dungeon runs, open Ancient Gurubashi Idol at Mazu'kon
  (Skywatcher Plateau, Mulgore). **See:** no step and not accepted; the chat line says "it's for The Drowned City (level 35 to
  42), which isn't one of your dungeon runs". Then pick The Drowned City (Flow Router, Dungeons). **See:** "Accept: Ancient
  Gurubashi Idol (for The Drowned City)" is a step, its details say "Hand it in back here, to Mazu'kon", and talking to them
  takes it. The level 60 donations there are left alone both times.
- [ ] (26.52.43) Open a quest for a dungeon that starts three or more levels above you. **See:** it isn't taken, and the chat line
  gives the dungeon's levels, not "N above your level".
- [ ] (26.52.42) Take a flight from Ratchet (or another flight master by a dock) with a boat step on the route. **See:** the
  route never turns to the other side of the sea; after `/reload`, the log says how many seconds after your click the game
  said you were on a flight, and no "aboard the ... crossing" beside it.
- [ ] (26.52.41) Flow Router, Route, Zones, a few seconds after a `/reload`. **See:** each zone's "to pick up" is quests you can
  really take; "N more after other quests or levels" for the rest; the tooltip adds up. Take one of them: the number drops by
  one the next time you open the list.
- [ ] (26.52.41) Run, jump and stop about on a dock with a crossing on your route, then step onto the docked boat and wait.
  **See:** the route doesn't change until the boat has left; then "After you arrive at ...". `/reload` on the other side and
  read the diagnostics. **See:** "on a flight" lists the ride's seconds, yards and speed.
- [ ] (26.52.41) With Stone Tokens (or another quest for "friendly" mobs), target one of its mobs. **See:** the diagnostics'
  "quest mobs' sides" has the game's answer; the step has no "isn't sure" line if you can attack it.
- [ ] (26.52.41) Play with Cooking or First Aid on the route, then `/flow perf`. **See:** "gather: skillplan" at worst well
  under 50 ms, the same profession steps as before.
- [ ] (26.52.40) With steps waiting across the sea, point at the crossing step. **See:** if an inn near where you'd land has
  several of your steps round it, its details end with "Set your hearthstone in ... when you get there: N of your steps are
  round it." No such line for a town you're only passing.
- [ ] (26.52.40) Cross, and walk to that inn. **See:** a "Set hearthstone" step there; its details say how many steps are round
  the inn, about how much time it saves and what's left round your home now. Set it: the step goes.
- [ ] (26.52.40) Untick "Hearthstone suggestions" in the route menu with that step on the route. **See:** it goes at once, the
  tick in Flow Settings, Finding your way, is off too, and `/flow hearth` says off. Tick it in Flow Settings: back.
- [ ] (26.52.40) In a city with a "Set hearthstone" step, leave without setting it. **See:** it isn't there when you come back.
- [ ] (26.52.40) `/reload` and read the diagnostics. **See:** "--- hearthstone" lists up to three inns with their numbers and why
  there's a step or not; no new "perf" line naming the hearth step.
- [ ] (26.52.39) In a city with steps nearby and others across the sea, `/reload` and look at Flow Router. **See:** the steps
  of the zone you're in first, then the flight or walk to the boat, then the boat, when the next zone is over there (26.53.154). Point at the crossing step:
  its card says which steps it waits for, or why it goes first.
- [ ] (26.52.39) Press ^ on the crossing step. **See:** it's first at once. Undo it: last again. Then set off for the boat
  with nothing near you left. **See:** it stays first all the way, also after a `/reload`.
- [ ] (26.52.39) With a crossing on the route, in a city with a giver for a dungeon over there (Sage Truthseeker in Thunder
  Bluff, for the Library, at 33 or so and up). **See:** one step "Accept: ... (for ...)" before the crossing, once only; hide
  it and it stays gone.
- [ ] (26.52.39) `/flow dungeonwindow`, Scarlet Monastery, with "Into The Scarlet Monastery" in the log. **See:** its row names
  every wing, and in `/flow dungeons` it's under each with "... is here; the rest is in ...". Kill one of its bosses and look
  again: that wing no longer has it.
- [ ] (26.52.39) With a dungeon quest finished whose next part is given outside (Chief Engineer Scooty). **See:** the next part
  says "Hand in ..., then pick it up", and "Enter ..." comes after the hand-in.
- [ ] (26.52.38) Walk up to a flight master inside a building or a town (Thunder Bluff's) that your route flies from. **See:** the
  arrow stays on them for the last yards. Play an evening, then `/reload` and read the diagnostics. **See:** "arrow" under
  "--- problems" is still x125, and a new "perf" line there names its slowest part.
- [ ] (26.52.37) `/flow questlog`. **See:** your quests under headings, the continent you're on first and your zone first in
  it, each with its count; a finished quest under the zone it's handed in; a dungeon's under the dungeon with "entrance in
  ..."; no quest under a zone only because you took it there. The headings' words fit, and rows and headings line up.
- [ ] (26.52.37) Click a zone's heading, then its continent's, then `/reload` and open it again. **See:** both still folded, the
  + and - right, the counts the same. The wheel goes past headings and quests alike.
- [ ] (26.52.37) With that zone folded, click a step of a quest in it and "Open in Flow Quest Log". **See:** its headings open, the
  quest is in view and lit. Then `/flow tidy`: everything open; Show every quest: folded as you left it.
- [ ] (26.52.37) The Quest header: Level. **See:** one flat list. "Where you do them next (grouped)" brings the headings back.
  In the What header tick only "Do now". **See:** no heading without a quest.

- [ ] (26.52.36) With a step that says "Buy ... at the auction house", open Flow Auctions there, the Buy page. **See:** its
  top line says "Your route has you buy ... here", the item is in the rows, and each press of its button changes the
  button's words; no error with `/console scriptErrors 1`.
- [ ] (26.52.36) `/reload`, wait a minute, `/flow perf`. **See:** "bags: the route's keep list" and "gather: xpbonus" both
  stay well under 50 ms at worst, and your bag icons come up as before.


- [ ] (26.52.35) Flow Auctions, Sell, something you hold 4 of: **Ladder**, 4 stacks of 1. **See:** the window says "Uses all
  4."; with 2 stacks, "Leaves 2 in your bags.". Start it, then press Post four times, as fast as it lets you. **See:** each
  press says "Posting...", the Post buttons grey for about a second, then "Rung 1 of 4 up. Next: ..."; at the end "4 of 4
  up.", none left in your bags, and four auctions on the game's own Auctions tab.
- [ ] (26.52.35) If one says "The auction house was busy: that one didn't go up. Press again.", press again. **See:** the
  same rung goes up, none skipped.
- [ ] (26.52.35) Post one thing from the game's own Sell page. **See:** `/flow posts` lists it once, after a second or so.
- [ ] (26.52.35) Post something at far over its usual price, from Flow Auctions. **See:** whether the game opens its own
  "are you sure" window beside Flow's post, and that the post is counted once. (Not known; note what you see.)
- [ ] (26.52.35) The Sell rows: Ladder, Post 20, Rung 1/4 and Post 1 have room at each side of their words, and the items'
  names still show.
- [ ] (26.52.33) At a profession window, open Flow Batch: click the first count, type a number, press Tab, type another,
  press Escape. **See:** Tab goes to the row below and the first number stays; Escape puts the second back.
- [ ] (26.52.33) `/flow look`: press Tab. **See:** the cursor goes to the key and back to the mob. In the key's box press F11,
  then Escape: the key from before. In the mob's box Escape closes the window, Enter is Look.
- [ ] (26.52.33) Flow Auctions, Sell: click a row's gold, press Tab four times, change the silver and press Escape. **See:**
  gold, silver, copper, how many, gold; Escape puts Flow's price back; Enter keeps yours ("your price").
- [ ] (26.52.33) Search in Flow Banker (Auction prices), Flow Dungeon Quests and Flow Settings: type, then Escape twice.
  **See:** the search empties, then your keys move your character. The words fit in every box, none cut at its edge.
- [ ] (26.52.33) `/flow feedback`: write more lines than fit, then Escape. **See:** it scrolls with the cursor; Escape leaves
  the box and your words stay. `/flow copy`: type a letter. **See:** the text doesn't change; Escape closes it.
- [ ] (26.52.32) Flow Auctions, Sell: a row's **Ladder** button. Click the first box (Stacks) and press Tab four times, then
  Shift+Tab. **See:** Stacks, Each, From %, To %, Stacks again, then back to To %, each with its number selected, and the
  list of prices follows what you type. Type a number and press Escape. **See:** the number from before, and your keys
  move your character again. Type one and press Enter. **See:** it stays.
- [ ] (26.52.31) Point at a Craftsman's Writ you have spares of (or anything that came back unsold 10 times by mail).
  **See:** its Flow Seller line says "didn't sell at auction N time(s) ... to a vendor", or, when a vendor refused it,
  "drop it when you need the room"; never "no auction price known yet" when the tooltip shows a price (0c says "worth
  nothing there"). In Flow Auctions, Sell: one line at the top, nothing over the first row; point at it for the whole
  text. After a visit the log's "answer:" lines end with "(unit ..., buyout ..., bid ..., quantity ...)".
- [ ] (26.52.30) With Get my XP bonuses ticked and fewer than 5 Well Fed dishes, follow "Buy 9 ... (Well Fed ...)" to an
  auctioneer (point at the step first: it says Flow Auctions buys it). **See:** Flow Auctions opens by itself on Buy with
  "Your route has you buy 9 ... here"; the Summary says "For your route: buy 9 ...", its button "Buy 9 [...]"; the dish
  is still the one the step named. Buy them, a press at a time. **See:** the row goes at once and within seconds the step
  is "Take 9 ... out of your mailbox", the arrow on a mailbox. Take them all and shut the mailbox at once. **See:** the step
  is gone, and doesn't come back as "buy" or "take".
- [ ] (26.52.30) Buy only some of what a step needs. **See:** the step and the row both ask for the rest. Do it for a quest's
  material too: all bought, a step "Take 5 Earthroot out of your mailbox: ..." when a mailbox is near your way.
- [ ] (26.52.30) After a visit, `/reload` and read the diagnostics. **See:** "--- auction house actions" has "the route's buy
  list" and "the route's steps that buy here" with the same things; no "buy list" or "buy step" under "--- problems".
- [ ] (26.52.29) Open an auction house and let a price read run with your bags full, then `/reload` and read the
  diagnostics. **See:** no "bags: deciding an item: one run took 50 ms" problem. `/flow perf` lists "bags: the route's
  keep list" with a part for each source (steps, xpbonus, eatButton); none is over 50 ms. "--- route keeps" says how
  often the list was built and finished at once. Sell at a vendor something a step had you cook or buy: it stays, and
  the log says "not sold, the route keeps it".

- [ ] (26.52.28) Turn Flow Buffs on, right-click a buff and tick "Show weapon stones, oils and poisons", then put a stone,
  oil or poison on your weapon. **See:** a row with its name, the time left and any charges. Point at it: the weapon's own
  tooltip. In a fight the row stays and counts down. Take the weapon off: the row goes.
- [ ] (26.52.28) Tick "Shift+right-click the minimap for Flow's minimap options", then Shift+right-click the minimap, in a group
  if you can. **See:** Flow's menu, and no ping. Let go of Shift: left and right clicks ping as always, and Flow's pins still
  take their own clicks. No "blocked action".
- [ ] (26.52.28) In that menu tick "Flow frame", then Thin ring and Full. **See:** one thin gold line round the map with N, E, S
  and W on it, then the full frame again. With a marker ticked, its small arrow rides the line.
- [ ] (26.52.28) Tick "Show a boss's drops during its fight" and pull a dungeon boss, then trash. **See:** Flow Boss Drops for that
  boss only, no hitch at the pull, gone when the fight ends; nothing on trash. Then tick "Boss drops: only what your class
  can use" too. **See:** drops for the specs ticked on Flow Dungeon Map first, another spec's faded and named, nothing you
  can't wear.
- [ ] (26.52.26) Click a quest's step in the Flow Router, then "Open in Flow Quest Log". **See:** Flow Quest Text beside the
  log with that quest: title and level, what to do with your progress, the giver's whole text as in WoW's own log, the
  rewards (point at one: its tooltip; a choice says "Choose one:"). Nothing runs past the panel; a long one scrolls. Click
  other rows: Flow Quest Line opens as before and the text follows; Text on a row changes only the text, and on the lit
  one closes it. Kill something a quest counts with it open: the count moves and your place in the text stays. Ctrl-drag
  the log to each edge of the screen: the panel stays on it, changing sides. `/reload` and open the log: open or
  closed as you left it. Zones tab, Text on a quest you don't have: what Questie says it asks. All of it in a fight too. WoW's own log
  still has the quest selected that you left selected. `/reload`: "--- quest text" says "read by its place in the log".
- [ ] (26.52.25) Button 2 with only Fight as its job, set to "Hide when there's nothing to do", no enemy targeted. **See:** it
  goes away; no faded Thorns. In the diagnostics "buttons up" says "hides with nothing to do" for button 2. Then give it
  Buffs with "Self button always shows my next buff" ticked: the next buff is back, and its menu says Always show.
- [ ] (26.52.25) With food on button 4's key, press Shift, Ctrl, Alt and Ctrl + Shift with it, on presses that show no
  small icon. **See:** nothing happens, nothing is eaten. A press that shows a small icon casts what the icon shows. Do the same on
  button 1 and 2, and with the mouse on the big icon.
- [ ] (26.52.25) Let Mark of the Wild run out (or right-click it off) and look at the Buffs button. **See:** it's on the key and
  still on its own press (Alt for you, if that's where it was); both cast it. The press doesn't become food, before or after a `/reload`.
- [ ] (26.52.25) With Well Fed food in your bags and not Well Fed, run about, then stand still, then take a few single
  steps. **See:** the food goes from the key as you run and comes back about a second after you stop; no flicker. The same in
  Travel Form, and after a fight with food, a drink and a bandage.
- [ ] (26.52.25) Press buttons 2 to 4 a few times each, some with a modifier, some running, then `/reload`. **See:** "---
  presses of buttons 2 to 4" in the diagnostics has a line for each, with what was sent; its second line says the
  empty press stops the key's own: "yes".
- [ ] (26.52.24) With "Hide the game's bag bar" ticked, `/reload`, play a minute, `/reload`. **See:** no bag button of
  WoW's on the screen, and none takes a click where it was; under "--- top bar" each bag button reads "alpha 0.00 (drawn at 0.00)"
  and "has a SetAlpha of its own"; no "game frame" problem with this version. Untick it: the buttons are back, whole and clickable.
- [ ] (26.52.22) Click a quest's step in the Flow Router. **See:** the links on two rows inside the card; Ctrl down and up changes
  the words of two of them and moves nothing. Hold Ctrl over "Open in Flow Quest Log" and click it (an ordinary click, not a
  tap): WoW's log opens on that quest's text and the card closes. Again for a quest of another zone, with the log already open, with
  the map open and its quest list hidden, and letting Ctrl go before the mouse button. A plain click: Flow Quest Log, never WoW's.
  In a fight, Ctrl+click: one chat line with your key. Then a fight with the map open: no "blocked from an action". `/reload`: under "--- game
  buttons" the "last Ctrl+click on a quest link" line says what it was passed to and on which quest the log opened.
- [ ] (26.52.21) Stand at Thunder Bluff's flight master with a step in another zone (Stonetalon, the Barrens) and wait a
  minute or two, then `/reload`. **See:** every "walk or fly" line in the log for that step gives the same walk, each
  ends with "[the walk: the arrow: ...]" or "[the walk: the flight step: ...]" naming the kind, and "--- transit"
  has "last walk estimate" lines. Out of Thunder Bluff with the pass known: about the ways plus 500 yd, not 3x.
- [ ] (26.52.20) Stand by quest givers on your route while the step first is over 800 yd off, and `/reload`. **See:** the
  quests beside you are first after it too; "--- logout and login" says kept first ("after the steps beside you"). Then
  walk 150 yd toward a far step, `/reload`: the arrow still leads there, and "beside you first" says "under way".
- [ ] (26.52.19) Turn Flow Unit Frames on (Flow menu, Show). **See:** WoW's own player frame goes, and its target frame with a target up;
  one chat line says they're hidden and where to bring them back. They stay gone after: another target, a fight, a zone or a
  dungeon, a `/reload`, opening and closing WoW's Edit Mode, joining and leaving a party. Clicking where they were does nothing.
  A druid's or rogue's combo points still show. Right-click a frame's handle in Flow Edit Mode: untick "Your party" and WoW's party frames are back;
  untick "Hide the game's own player and target frames" and all are, clickable. No "blocked from an action". Still seeing one? `/reload`: the diagnostics' "game's
  unit frames:" lines (under "--- top bar") say what each one did.
- [ ] (26.52.18) With Flow Buffs on, point at one of your buffs, as a list and as icons (the tooltip opens where the game
  shows its tooltips, bottom right unless you moved it). **See:** what the buff does and the time left, as on the
  game's own buff icons, counting down while you stay on it, and "Right-click: Flow Buffs' options" last. Stay on one
  that's about to run out: the tooltip goes to the buff that takes its place, or closes. Do it with a debuff on you, and
  in a fight: there is always at least the spell's text or the name and time. With Flow Unit Frames on, point at a
  buff or debuff by your target and on a party member. `/reload`: "--- aura tooltips" says "the game's, by the aura's ID"
  (or "by its place") and "still up"; if no tooltip came, it names what lay over the row or that something closed it.
- [ ] (26.52.17) With a step first that's over 800 yd away and not yet set out for, stand by a quest giver whose quest is on
  your route (a camp with several is best). **See:** the quests beside you go first, then the far step. Then walk 150 yd
  toward a far step with something left behind you: the arrow doesn't turn round. `/reload`: "--- route settling" has a
  "beside you first" line, and "--- broken promises" has nothing new.
- [ ] (26.52.17) Flow menu, Route, Zones: tick a zone at your level you haven't quested in. **See:** the Flow Tracker has its
  quests within a few seconds; the log says "<zone> picked: N of its quest steps on the route X s later". Untick it.
- [ ] (26.52.17) Open a quest at an NPC in a zone you haven't ticked (and didn't say no to). **See:** one chat line with why it
  isn't on your route and what to type; open it again: nothing. `/reload`: "--- offered, not a step" lists it.
- [ ] (26.52.16) Follow the arrow along a trail you've walked (its line says "a trail you've walked") on a continent where
  you've walked a lot, and keep going until the log in the diagnostics has "trails: joined walked tracks". **See:** no
  error ("Nav.lua:32 ... 'bx'"), the arrow keeps pointing, and the log has "a trail to ... dropped: continent ...'s
  network changed (tidy: ... points -> ...)" just after the join. "--- problems" has no Nav.lua:32 line.
- [ ] (26.52.15) Carry a spare Craftsman's Writ and sell at a vendor with Flow Seller. **See:** if it stays in your bags, Flow
  tries it at most once more, on a later sale, then never again: hold Ctrl over it, it says "a vendor won't take it ... drop it when you need
  the room" (or the auction house). After a `/reload`, "--- bag sweep" in the diagnostics lists it, and Flow Banker's
  take-out list has no writ. A Blood Shard says what Mangletooth's hand-ins buy, not "no quest Flow knows of".
- [ ] (26.52.14) With the arrow leading to a flight master for a step beyond it (a turn-in in Thunder Bluff from
  Ashenvale), open the world map and look at the minimap. **See:** the game's own pin and its marker are on that flight
  master, not on the turn-in. `/reload`: the diagnostics' log has "game pin: set on the flight master the arrow leads to"
  and "arrow says: ..." lines with the arrow's two lines, "to fly" and "way: fly ... to ...".

- [ ] (26.52.13) On one continent, with finished quests to hand in on the other. **See:** the zeppelin's or boat's step
  card starts "5 finished quests to hand in there:" and names them; `/flow tidy` says each
  "waits for your crossing"; Flow Improvements has no line about them. With more than 10 quest log slots free it has no
  line about quests to drop either; with 10 or fewer, "Your quest log is nearly full (3 free). N unfinished quests you
  could drop: ..." with each one's reason (an elite one: "elite, until level 43"), none of them a finished one. Click
  the line: Flow Quest Log opens on the list.
- [ ] (26.52.13) Finish a quest in a zone you then untick (with "Finish each zone before leaving it" off), or a low-level
  one far away on this continent. **See:** its "Turn in" step stays on the route.
- [ ] (26.52.12) With your hearthstone ready and set to an inn far off, stand near a flight master with your next step
  a flight away, where "hearthstone, then fly" is quickest (Splintertree Post, hearth Freewind Post, a turn-in at
  Thunder Bluff). **See:** the step says "Fly from Splintertree Post to Thunder Bluff" (the flight master by you), the
  arrow and the map's dotted line lead to that flight master, and the step's card says "Quicker still, if you use it:
  hearthstone to Freewind Post, then fly ...". Untick "Add flights to the route": the arrow still leads to that flight
  master. `/reload`: "--- problems" has no "arrow: a flight step first", and "--- transit" says where the arrow leads.

- [ ] (26.52.11) With several healing and mana potions, Wool and Silk bandages and three kinds of food in your bags, hold Ctrl
  over each. **See:** the best of each kind says "the best potion of its kind you can use (Flow keeps 5)" (or bandage, food,
  drink); the weaker ones say "a weaker potion of its kind: you have Greater Healing Potion (4)" and are marked to sell or
  post. At the bank, Flow Banker's take-out list has the Silk Bandages over 20, and the Wool ones. A quest item for a quest
  you dropped is marked to sell or drop; a Craftsman's Writ keeps one. `/reload`, then the diagnostics' "--- bag sweep"
  lists each kind's best and every bank item's verdict. Untick "Keep only your best potion of each kind" (Loot and
  selling): the potions are kept again.
- [ ] (26.52.11) Carry a library book ("a fine addition to any library's collection"). **See:** a route step "Turn in N
  library books to Owen Thadd" (Alliance: Garion Wendell), "place not known" until you've talked to him once.
- [ ] (26.52.10) Play half an hour with quests on two continents, then `/reload`. **See:** in the diagnostics' "--- perf",
  "route: order steps" says "walks between maps since the reload: N asked, M worked out" with M far under N (it was 7,891
  and 7,314), and "--- problems" has no new "route: order steps" hitch; the self-tests have 0 failed.
- [ ] (26.52.9) With things in your bags Flow would post, go to an auction house you haven't opened for 5 minutes. **See:**
  the moment the window opens, a bar over it (or over Flow Auctions once that opens) says "Flow is about to read prices",
  then "Reading prices. Your bags: 1/8, then the market: 0/28", its green part filling first, then the orange; then "Your
  bags: 8/8, ready to post." It fades once all is read. Open Flow Auctions, Sell, while the green part fills. **See:** rows
  not read yet say "reading price..." with no price in their boxes and both Post buttons greyed; each comes on with its new
  price as its read lands, all of them once the green part is full.
- [ ] (26.52.9) Close the auction house and open it again within 5 minutes. **See:** chat says prices are up to date, once (26.53.36).
  Click **Read prices** on Flow Auctions' Sell page. **See:** the bar again, and the button says "Reading..." until it's done.
  `/reload`: the diagnostics' "--- auction house actions" has the
  read's start, "your bags' part done", "post list refreshed from fresh read" lines; "--- problems" has
  no "scan bar" or "post" auction problem.

- [ ] (26.52.8) `/reload` twice, then read-diag. **See:** the self-tests ran with 0 failed; "=== Log" has no lines about
  Flow Test trainers, test spells or a flight to Thunder Bluff; "=== Log of the self-tests" lists them instead.

- [ ] (26.52.7) Walk to a step a few hundred yards away over ground you've walked before (where the arrow sometimes takes a
  trail), then wander a little near the trail's start. **See:** the arrow picks straight or the trail and stays with it for at
  least a few seconds. `/reload`: "--- route changes" has no new ARROW record for that step and "--- problems" no new "arrow:
  the arrow's way for one step flipped".

- [ ] (26.52.6) As a cat with no combo points, press button 2 (Ferocious Bite) and then button 1 at once, a few times.
  `/reload`. **See:** "--- press audit" lists no new "icon Ferocious Bite, key set to Ferocious Bite on target, cast Claw";
  "--- problems" has no new "button 2: it showed one thing and cast another".

- [ ] (26.52.5) Put Rest and Out in the world on the same button (button 4), finish a fight hurt while the route has an item
  for you to use. **See:** the route's item on that button's key and your food on another of its presses (Shift); eat, and
  that press's own spell is back. `/reload`: "--- rest after a fight" says "on button 4's Shift (button on screen)", never
  "ON NO BUTTON"; "--- problems" has no new "food after a fight".

- [ ] (26.52.4) With Get my XP bonuses on, carry a Well Fed dish made for a much lower level (Brilliant Smallfish at level 30+),
  or let the route have you cook one. Hold Ctrl over it in your bags, then open a vendor. **See:** it says "Keep: Well Fed food
  Flow picked for you: ... (Flow keeps 20)" and Flow Seller doesn't offer it. Shift-click it in Flow Banker (your choice to sell):
  Flow Seller offers it. `/reload`: the diagnostics' "route keeps" lists it.

- [ ] (26.52.3) With a custom route or some quests on your route, open the Flow menu, **Professions** (right after Route) and
  tick Fishing. **See:** the menu stays open with Fishing ticked; chat says professions mode is on; within a few seconds
  the route has no quests, only fishing (and a pole, a lure or a trainer if you need one); the route and the arrow's line
  are violet; the bar under the Flow Tracker says "Professions mode: Fishing 87/150" with your numbers; the Flow Router's
  title says "Professions mode (no quests)".
- [ ] (26.52.3) Do that in a zone whose water is too hard for you (Thousand Needles asks for 130). **See:** the arrow leads to
  water you can fish, and the step's details say what the water here asks for. Fish anywhere and catch one thing:
  `/reload`, and the diagnostics' "professions mode" says 1 fishing spot learned.
- [ ] (26.52.3) Tick Cooking too, then All, then untick one. **See:** the bar follows. Tick "Buy what's missing at the auction house": auction house
  steps for a craft's materials appear, with prices. Right-click the bar: the same ticks.
- [ ] (26.52.3) With a profession at its cap and your level too low for the next tier. **See:** one chat line saying it can't
  go higher until which level, and the same on the bar; not again after a `/reload`.
- [ ] (26.52.3) Click the bar. **See:** professions mode is off, and your custom route or your quests are back as they were.
  "--- broken promises" has nothing from switching it on or off. Another character: the mode is off there.
- [ ] (26.52.3) With Profession steps off and Trainers on, and a profession whose next tier you can learn (skill 50 of 75).
  **See:** "Train Journeyman ..." on your usual route, once you can pay for it.
- [ ] (26.52.2) Tick Flow Buffs (`/flow buffs on`), then right-click one of your buffs. **See:** a menu named Flow Buffs:
  Show Flow Buffs, Move in Flow Edit Mode, Open in Flow HUD, then Order, Debuffs, their size, look and how many,
  How many buffs, Icon size, List width, Icons per row, Look, Grow. Pick 4, then Icons, 6 per row, size 32,
  Grow Left, Debuffs After them: each shows at once (four icons, filled right to left, "+N more" under them). Get a debuff
  (a mob's curse, a poison): it stands after the buffs with a red edge. Do the same in a fight: the menu opens and the
  changes show. Hover a buff: its tooltip (26.52.18's box) ends with "Right-click: Flow Buffs' options". Left-click on the world beside
  the icons still works. "Open in Flow HUD" opens its tab Buffs, with the same choices
  in lines; click one there and the bar changes. `/reload`: every choice is still as you left it.

- [ ] (26.52.1) As a druid in Travel Form, out of a fight, open Flow Buttons. **See:** the View picker reads "Travel
  Form, out of a fight (now)" with every word inside the button, "View" clear of it with a gap, nothing past the
  window's right edge, and the hint at the top on two lines with no "...". Pick another situation from it: it still
  lists them and picks. Open Flow Auctions, Flow Seller, Flow Settings and Flow Quest Log: no button's words run past
  its edges; point at any cut with "...": the whole words show. `/reload`, then the diagnostics: "Button words: ..."
  counts the buttons; "--- problems" has no "overlap" line (if it has one, it names the window).

- [ ] (26.51.47) Get a mob on you and, while it hits you, open each Flow window from the Flow menu's Windows (Settings,
  Buttons, Unit Frames and the rest), Flow Edit Mode, and a right-click menu on the arrow, the Flow Tracker and each
  of your buttons. Ctrl-drag a Flow window and the Flow Tracker. **See:** every one opens and moves; no "can't open in
  combat"; no red "Flow has been blocked from an action" (the game's Options too: Flow Settings opens them). In Flow
  Buttons give a button a new key and change how many buttons: the window says "Key and button changes apply after
  this fight", and when the fight ends the key works and the buttons change. Tick a box in Flow Settings in the fight:
  it stays ticked. `/reload`, then the diagnostics: "Blocked actions" is empty; "after this fight: 0 waiting".
- [ ] (26.51.47) Open Flow Buttons (or Flow Edit Mode), then pull a mob. **See:** the window stays open with "In a fight:
  changes here are saved now; your buttons show and move after it."; the buttons can't be dragged in the fight; when it
  ends they're up and draggable again.
- [ ] (26.51.46) Learn a new rank of a spell on your bars (at your class trainer). **See:** every bar slot with the old
  rank shows the new one (its tooltip says the new rank), not a lower one. `/reload`, then the diagnostics' "api"
  section has a "player map position:" line (expected: "a vector (GetXY)").
- [ ] (26.51.45) With a profession near a tier (Cooking 200 of 225, or 55 of 75 at level 10+), level up or `/reload`.
  **See:** the profession reminder card and Flow Improvements say the same thing (at Cooking 200 neither asks to train;
  at 225 both say it's a quest), and a trainer's tier shows its price on the card.
- [ ] (26.51.45) Open First Aid's window, then Cooking's. **See:** Flow's panel under each window names the right
  profession and its own recipes, and Flow Batch lists First Aid's bandages with First Aid open.
- [ ] (26.51.44) With a quest in your log that asks for 2 of something you carry more of (a stack of 8), point at it in your
  bags. **See:** the tooltip says "more than your quests need (2 kept, for your quest: ...)". At a vendor with it marked
  for the vendor, Flow Seller's Sell: 2 stay, the rest is split off and sold (an empty bag slot is needed). If it's marked
  for the auction house, Flow Auctions' Sell row counts only the spare ones.
- [ ] (26.51.44) `/reload` twice, then `/flow posts`. **See:** no "Linen Cloth x20 @15c" / "Bent Spoon x1 @2g" pairs, old or new.
- [ ] (26.51.43) Ctrl-drag Flow Deaths (`/flow deaths`) and Flow Quest Log somewhere off the middle, then change the game's
  window size or UI scale (or `/reload` after one). **See:** both come back where you put them. `/reload`, then
  "--- problems" has no "can't be put back after a screen change" line.
- [ ] (26.51.42) In a fight, use an item on the easy key or its small icons (a potion, a bandage). **See:** its cooldown
  sweep shows (with the game's own countdown numbers if Flow can't read it), and `/reload` then "--- problems" has no
  Lua error in `Display.lua`.
- [ ] (26.51.41) With a quest that asks for something the auction house sells (a "Buy 2 ... at the auction house" step), open
  the auction house in the first minute (while Flow looks up your bags) and press Buy for my route. **See:** no "Flow is
  still reading prices"; the button goes Looking up..., Buy 2, Getting price..., Pay ..., Paying...; each greyed step says
  why when you point at it. After paying, the row and the route step go at once (before you open the mailbox), and the
  Summary's "For your route" count drops by one. `/reload`, then the diagnostics: "--- auction house actions" lists each
  press, the look-up (listings, cheapest, seconds), the price and the payment, and "the route's buy list N -> N-1";
  "--- problems" has no "auction" line.
- [ ] (26.51.41) Buy one of two needed, then press Buy for my route on the same row again. **See:** it asks for 1, not 2.
  Get the second another way and press once more: "You already have 2 of 2 ... not buying more." Open the mailbox:
  `/flow buylog`'s first line no longer lists it as on its way.
- [ ] (26.51.29 and after: fewer hitches) `/flow perf reset`, then play for half an hour as you normally do: walk,
  open the world map with "Paths you've walked" ticked (a zone, then the whole continent), take a flight, let the
  route change a few times, open a profession window. `/reload`, then read the diagnostics. **See:** in "--- perf",
  "arrow + minimap (2/s)" has no worst over 50 ms and its part "the way: the rest" stays under 10 ms; in
  "--- problems", no new "perf" line for the arrow, "world map (walked paths)", "route: order steps" or
  "gather: skillplan" on this version. The arrow, the map's paths and the route look as they did.
- [ ] (26.51.28) With Get my XP bonuses ticked, a Well Fed recipe you know and its material only in your bank (a Raw
  Brilliant Smallfish), stand in a city with a bank and a cooking fire. **See:** "Bank: take out 1 Raw Brilliant
  Smallfish (for Brilliant Smallfish)" comes before "Cook 1 Brilliant Smallfish"; the cook's details start "You can
  make 1 (the Raw Brilliant Smallfish is in your bank): take it out at the bank first". At the bank, Flow Banker's Take
  out brings the fish (and doesn't ask to put it back); the bank step leaves and the arrow goes to the fire. Right-click
  the bank step: "Not here: use another" is there. "--- broken promises" has nothing new from it.
- [ ] (26.51.28) The same far from any fire (another zone). **See:** the cook step isn't first: Flow Router says
  "Skipped as too far out of the way: Cook 1 ..."; `/flow diag` "--- xp bonuses" says "worth at most 315 yd out of
  your way" and "in the last plan: dropped". Come back by a fire: it's back.
- [ ] (26.51.27) Away from the auction house, with a material in your bags that you've sold at the auction house for more
  than a vendor pays (Wild Steelbloom, Heavy Leather), hover it, then `/flow inventory`. **See:** if its cheapest
  listing is under a vendor's price, it's still marked for the auction house: "... but you sold N for X each after the
  cut in the last 30 days: kept for the auction house ... (Flow went by: cheapest ... seen ... ago; ...)". At a vendor,
  Flow Seller doesn't list it. At the auction house, Flow Auctions' Sell page names it under "no price yet", looks it
  up, then lists it at about the market, or marks it for a vendor if the fresh price, many units deep, is under what a
  vendor pays.
- [ ] (26.51.27) After a whole read where an item's cheapest is one odd unit far under the rest, `/flow inventory`.
  **See:** "the cheapest (Xc) is only a few units, the price past them pays", and Flow Auctions asks just under that
  price, not under the odd one.
- [ ] (26.51.26) With Bodyguard for Hire (or any quest from a giver who walks a road) on the route, wait where it's
  offered and target the giver each time they come by (and talk to them once while they head the way that had nothing).
  Take the quest. **See:** the step's card says where they offer it and which way they were heading ("offers it at
  66.6, 37.4, heading south: seen once"), when they were last seen and which way, and how long until they came back
  the other way; nothing about a reset or a despawn. `/reload`, then `tools\read-diag.ps1`, "escorts and givers":
  a "walking giver group" line with each contact (time, spot, moving or standing, heading) and a "quest 5821's walking
  giver" line with the offer spot and the time back.
- [ ] (26.51.26) Let an escort fail (walk away from it, or let it die). **See:** the "Failed: abandon ... and take it
  again" step says why ("Why it failed (21:05): none of them was in sight ..." or who died), what attacked it, and
  "... offers it again at 66.6, 37.4 when they next come by"; the diagnostics' "escort 5821 failed: ..." says the same.
- [ ] (26.51.25) In Desolace (or any zone a few maps from a step, with mountains between), with a step in Thunder
  Bluff or Mulgore first, `/flow transit`. **See:** "on foot: via Stonetalon Mountains, The Barrens into Mulgore" with
  its yards (several thousand, not the straight line), and the quickest other way taken: the hearthstone, a flight or
  the druids' ride, never "the arrow: straight to the step". With the hearthstone on cooldown and no flight that
  saves enough, walk: **See:** the arrow points at the way into Stonetalon, not over the mountains; "--- broken
  promises" has no new record.
- [ ] (26.51.21) With "Finish each zone before leaving it" on and a few zones picked, one of them with nothing at your
  level (a zone far above you, or a city), look at the Flow Tracker's zone line, then `/flow zones`. **See:** the line
  names only the zones you're working ("Finishing Desolace, Thousand Needles, The Barrens and 1 more first"), never
  "your 9 zones"; `/flow zones` shows the done one as "[x] Ashenvale ...: done for now, 12 above your level", still
  ticked; the route's first step didn't change when you looked; "--- broken promises" has no new "zone" record.
- [ ] (26.51.20) Out of a fight, `/reload`, wait 10 seconds. **See:** one chat line "Flow made 'F Regrowth', ... drag each
  onto its click in Key Bindings > Click Casting"; `/macro`, character tab: an "F ..." macro per heal, cure and buff for
  others (a druid: Regrowth, Healing Touch, Rejuvenation, Remove Curse, the poison cures, Mark of the Wild, Thorns),
  each with its spell's icon. `/reload` again. **See:** no chat line, and the macro window doesn't jump.
- [ ] (26.51.20) Drag "F Thorns" onto a click in Key Bindings > Click Casting; click a party member's frame with it.
  **See:** Thorns at your best rank on them (its tooltip on them, or `/flow ranks`: no lower rank went off). Delete one
  F macro and `/reload`. **See:** it isn't made again; `/flow clicks` lists it as deleted by you; `/flow clicks macros`
  makes it again.
- [ ] (26.51.20) `/flow clicks`. **See:** "click macros, kept by Flow by itself: on", each macro "up to date", the
  character macro places left, and whether this client has C_ClickBindings.SetProfileByInfo.
- [ ] (26.51.19) Have a custom route of one step (right-click a step in the Flow Router: "Only this quest").
  Right-click another step. **See:** "Add to my custom route"; hold Ctrl with the menu open: it reads "Only this
  quest", and back when you let go. Click it without Ctrl. **See:** the bar under the Flow Tracker
  names both steps. Right-click a third step and Ctrl+click the entry. **See:** "Custom route: only ..." in chat
  and only the third step on the bar.
- [ ] (26.51.19) The same, held and not, once each on: a step's card (click a step; its blue link at the bottom), a
  link in Flow Improvements (its tooltip's heading changes with Ctrl), a dungeon's menu ("Add this dungeon to my
  custom route"), Flow Quest Line's button ("Add this quest line ...") and the Flow Router's ^ with Ctrl. **See:** the words
  change as Ctrl goes down and up, a click adds beside what's there (on a custom route), a Ctrl+click leaves only what you clicked.
- [ ] (26.51.19) Right-click a step: "Skip this step", "For 2 levels". Click it. **See:**
  chat says the level it's back at; with "Show skipped steps" in the Flow Router it reads "(back at level N)";
  `/flow nav skipped` says the same. Level up twice. **See:** the step is back on the route at the level, no `/reload`.
- [ ] (26.51.18) As a cat, press button 2's key (Ferocious Bite) with no combo points, then at once button 1's key.
  **See:** `/flow audit` keeps no new "button 2 ... cast Claw" line, and Flow Problems gets no new "press" entry.
- [ ] (26.51.18) Cast Thorns from button 4's Alt, then `/reload`. **See:** if a lower rank went off, Flow Problems'
  "spell rank" line says "a Flow press: button 4's Alt" (or "not a Flow press" when you used your action bars), and
  the diagnostics' "--- spell ranks" lists it.
- [ ] (26.51.17) A druid in Cat Form, with button 1's Alt given Dash for "Cat Form, in a fight".
  `/reload`. Open Flow Buttons out of a fight in Cat Form. **See:** button 1: Alt Dash in your colour, Ctrl Faerie Fire (moved there by it),
  Ctrl + Shift Feral Charge; click Alt: "Yours: Dash (from Cat Form, in a fight)". Prowl and
  look again (or View: "Hidden, in a fight"). **See:** the same three presses; the key Ravage.
- [ ] (26.51.17) Fight a few mobs, some opened from Prowl, some not. **See:** Dash only ever on Alt, Faerie Fire only
  on Ctrl, Feral Charge on Ctrl + Shift, never Ravage on a modifier. `/reload` and read the diagnostics' "--- pull":
  the "presses kept" line after the pulls (and the lines under it) list no v26.51.17 move and no spell on two presses; "--- problems" has no new "press" entry.
- [ ] (26.51.17) In Flow Buttons, click button 1's Alt for "Cat Form, out of a fight" and choose "Flow's default".
  **See:** Dash leaves Alt out of a fight only; in a fight and hidden it stays. Then "Flow's default" in a fight too.
- [ ] (26.51.16) Open a profession (the game's profession window). **See:** the Flow Professions tab with a gear-and-tools
  icon and the Flow Batch tab with an anvil-and-hammer icon left of its words, Flow Batch standing just left of Flow
  Professions without overlapping it. Open the talent window, the spellbook and the character window. **See:** Flow Talents
  with a book, Flow Key Bindings with a key, Flow Improvements with Flow's logo; none with an empty square.
- [ ] (26.51.15) Flow Top Bar with the XP item on. **See:** the XP item has a picture (a golden glow, or a book),
  not an empty slot. `/reload`, then the diagnostics' "xp icon:" line says which picture the game has.
- [ ] (26.51.15) The strips on, a faction watched (the game's Reputation window, "Show as Experience Bar").
  **See:** both strips a little taller (5 px), each on a dim track of its own colour, the reputation strip marked
  every 10% as plainly as the XP strip every 5%. Hover either strip. **See:** one tooltip: "Experience" in gold with
  its numbers and "Each mark: 5% of a level", a blank line, then "Reputation: <faction>" in gold with its standing
  and "Each mark: 10% of a standing". Unwatch the faction: only the Experience part.
- [ ] (26.51.12) Flow Top Bar with the XP item on, the strips off (right-click the bar, untick "XP and reputation
  strips"). Click the XP item, tick "Hide the game's XP and reputation bars". **See:** the game's XP bar at the
  bottom goes see-through and can't be clicked; the reputation item's menu shows the tick on too. Untick it there.
  **See:** the game's bars back. Then `/reload` and read the diagnostics' "xp bars:" line: which names say yes.
- [ ] (26.51.12) Tick the strips back on. **See:** thin marks across the XP strip every 5% and
  every 10% on the reputation strip (their tooltip: the 26.51.15 box above).
- [ ] (26.51.11) Flow Look, set up. `/flow look`. **See:** the Flow Look window: Mob, Pick..., Exact name only, Spell,
  Key, and steps 1 and 2 with a cross. Type part of a rare's name (or Pick... your target), Key F12, then step 1's
  button (Make it, or Overwrite if you had a "Flow Look" macro of your own). **See:** step 1 ticked; `/m` shows the
  macro "Flow Look" under this character's macros with `#showtooltip`, `/cleartarget [dead][help]`, `/targetexact <the
  whole name>` and `/cast [harm,nodead] <spell>`. Step 2's button (Bind F12). **See:** ticked; the game's Key Bindings
  show F12 on that macro. Clear your target and spam F12 walking up to one. **See:** the moment it's in reach it's
  targeted and the spell cast in the same press, no click needed. Target one someone else tagged. **See:** "Flow
  Look: this <name> is someone else's" on screen and a short sound, once. `/reload`, then `tools\read-diag.ps1`,
  Flow Look's lines. **See:** "/targetexact on this client: yes", "whole names seen for a part typed: <part> = <the
  whole name>", the press lines say "macro up to date", and whether any says "another one of that name".
- [ ] (26.51.11) Type only part of a name (no set-up): `/flow look shadowstalker` near Hatefury Shadowstalkers. Once
  one's nameplate showed, out of a fight, spam its key. **See:** it targets one (before, nothing in 21 presses).
- [ ] (26.51.11) Right-click Flow Top Bar, tick Look. **See:** a shut eye and "Off" while Flow Look looks for nothing;
  once it looks, an eye and "<who> · F12". Click it. **See:** the Flow Look window. Right-click it. **See:** "Set up
  Flow Look...", "Auto: follow my steps" and the bar's own rows.
- [ ] (26.51.10) With a Waylaid Crate in your bags and "You're Hired!" in the log, `/reload` twice, then hold Ctrl over
  the crate. **See:** the Flow Seller block reads "Fill it for You're Hired!: one of your cheapest crates for it. It
  sells for about ... empty ...; filling it with 10 Bruiseweed (...)", with a price for each part. Hand in the quest's
  crates, then `/reload`. **See:** any crate left says "It sells for about ... empty" and is listed in Flow Auctions'
  Sell list. Point at its row there. **See:** "Why it's listed: ..." first in the tooltip. A crate that fetches
  nothing empty says "Worth nothing empty here" and stays in your bags.
- [ ] (26.51.10) Open the Merchant's Favor vendor at the supply camp, and hand in a filled crate there. `/reload`, then
  read the diagnostics. **See:** "--- crates" has the Favor you hold, your supply faction standing, "sold for
  Merchant's Favor, read from vendors: N thing(s)", the Favor wanted with the recipes for your professions, and "a
  hand-in of Sealed ... paid ...". No line says "not read" for something the game shows you.
- [ ] (26.51.10) Flow Settings, Loot and selling: tick "Fill every Waylaid Crate you have spare materials for".
  **See:** every crate says "Fill it with spare materials and hand it in"; untick it and they're weighed again.
- [ ] (26.51.10) Carry Deviate Fish (or another food or potion the auction house pays well for). Open Flow
  Improvements. **See:** "12 Deviate Fish: Flow keeps them (food), but the auction house pays about ... each (a
  vendor pays 4c) ... Flow won't." They're still kept in your bags.
- [ ] (26.51.7) Desolace, with Bodyguard for Hire on the route: find the Gizelton caravan at its south end (by the
  goblin vendor east of Shadowprey) and point at Cork or Rigger. **See:** the step reads "... (escort, at the north end
  of their path)", and its card starts ""Bodyguard for Hire" is offered only at the north end of their path ...:
  the arrow points there. Here at the south end (seen hh:mm), Rigger Gizelton offers "Gizelton Caravan"."
  Gizelton Caravan (level 38) has its own step at the south end, and both steps say "both in one trip". After seeing
  them at both ends (or one end twice), the step says "Next at the north end in about N min". `/reload`: the
  diagnostics' "escorts and givers" lists "walking group of npc ...", each end's arrivals and any "came back (a new
  spawn)".
- [ ] (26.51.6, since 26.53.210) Click a Flow window's cog (Flow Banker's). **See:** its settings as a menu at the cursor. A window with no settings of its own (Flow
  Copy) has no cog.
- [ ] (26.51.4) `/flow report`. **See:** its last line says to paste it into a new issue at
  https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose, and chat names github.com/Perpetuator-LLC/flow-wow/issues.
  `/flow feedback`: a line under the text box names the same place; after Make the text, chat says it too.
- [ ] (26.51.4) Esc, Options, AddOns, Flow (and `/flow settings`). **See:** at the very end of the main page, above the
  developer-mode button, "Found a problem, or have an idea? File it at github.com/Perpetuator-LLC/flow-wow/issues ...".
  `/flow help`: More commands and Report a problem end with it.
- [ ] (26.51.2) At the auction house, Flow Auctions' Sell view with more than ten rows. **See:** "Rows 1-10 of N";
  the mouse wheel scrolls it. A material that barely beats a vendor (within a tenth) is marked for the vendor in your
  bags, its tooltip giving the numbers; one with no price yet says "no auction price known yet" and is looked up first.
- [ ] (0.35.1053) Click Post on a row whose price is days old. **See:** "looking it up now"; a second click waits
  ("still looking up"), then posts at the price that came back, never the old one. `/reload`, `tools\read-diag.ps1`:
  "auction visit" lists each search, its answer and each post with its price's age.
- [ ] (0.35.1052, 0.35.1051) Flow Top Bar on: click the clock. **See:** server time (S), local time (L), both, round
  again; the tooltip names both. `/reload`: the diagnostics' "--- top bar" has a "clock:" line and what the bar found.
- [ ] (0.35.1049) A profession trainer whose window lists nothing for you, on an "ask about ..." step. **See:**
  the step clears at once and stays gone until your skill rises 25 points or your cap goes up.
- [ ] (0.35.1043) A druid before the Insect Swarm talent (or any class's talent spell). **See:** it isn't in Flow
  Improvements or on the class trainer step; take the talent: "Train Insect Swarm at your class trainer" shows.
- [ ] (0.35.1041) Developer mode off at the auction house. **See:** no "reading every listing" lines in chat.
- [ ] (0.35.1009, 0.35.998) Flow Top Bar's "hide the game's XP, reputation and bag buttons" ticks. **See:** they hide
  them. Flow menu, Show: Meters unticked while set to "in combat only"; one tick shows them always.

## 0z. Settings sub-pages; Flow Look's key alone (0.35.1046 to 0.35.1048; unchecked)

- [ ] Esc, Options, AddOns. **See:** Flow has sub-entries: the subjects that have something left, Suggested WoW settings. Open each: the keys only on General and Appearance; no error.
- [ ] `/flow settings travel`, then `/flow settings windows`. **See:** each opens its sub-page.
- [ ] Tick only "Flow Look's key" on button 4 (with a key of its own), `/reload`. **See:** no small icons beside button 4; give its Alt a spell in Flow Buttons: that one icon shows, and Alt + its key casts it.

## 0y. Flow Top Bar and Flow Look in Flow Edit Mode (0.35.1037; unchecked)

- [ ] Set Flow Top Bar free (its right-click), then Flow Edit Mode. **See:** an outline on it; drag it; /reload: it stays. Docked at the top: no outline.
- [ ] Turn Flow Look on, Flow Edit Mode. **See:** an outline on it without Ctrl; click it: the window says Flow Look with its size.
- [ ] `/reload`, `tools\read-diag.ps1`: a "flow edit mode" section with a line for each element and no SIZE CLASH.

## 0x. Zeppelins and boats: the route planned from where they arrive (0.35.1033; unchecked)

- [ ] Ride a zeppelin or boat with steps on the route, standing still on deck. **See:** Flow Tracker title "After you arrive at <place>: N steps", its order unchanged until you stand at the landing. `/reload` after, `tools\read-diag.ps1`: "on a flight or crossing" says carried seconds "by a crossing's boarding place" above 0. If 0, the game says you move while a ship carries you: report it.

## 0w. Button 1 opens a profession window (0.35.1029; unchecked)

- [ ] Learn a Cooking recipe, close the window, `/reload`. **See:** the step "Open your Cooking window" first; button 1 shows the Cooking icon, its tooltip "Press to open Cooking". Press it: the window opens and button 1 goes back.

## 0v. One corner for why it's kept; Flow Seller under Ctrl (0.35.1028; unchecked)

- [ ] Bags open. **See:** Apothecary Gloves (or any +Herbalism gear) show only the Herbalism icon top right, nothing about a spec top left; a Fishing Pole shows Fishing once; a Skinning Knife shows Skinning.
- [ ] A piece in a gear set and nothing else. **See:** the set's picture top right. An upgrade for another spec: that spec's icon top right.
- [ ] A BoE green Flow lists. **See:** the auctioneer's mark top left, green BoE top right.
- [ ] Point at a food Flow sells and hold Ctrl. **See:** "Flow Seller: sell at a vendor", "Sold: ..." naming why (outgrown names the better food), "Would keep, overruled: food ...", and for food you cooked "Made with your Cooking (...)" and whether it still gives skill.
- [ ] A Well Fed food Flow sells (0.35.1031), hold Ctrl. **See:** the reason ends "its Well Fed buff (+N ...) doesn't keep it on its own".
- [ ] Point at kept gear and hold Ctrl. **See:** "Flow Seller: keep", "Kept: ..." then "Also: ..." for each other reason.

## 0u. Push to the cap, with "Buy what's missing": the plan (0.35.1026; unchecked)

- [ ] (0.35.1040) Alchemy with "Buy what's missing" ticked, with less gold than the plan's cost. **See:** the line says "you have ...: ... short". After `/reload`, `tools\read-diag.ps1` has "--- profession choices" with each profession's choice and "(chosen)" or "from the old ticks".
- [ ] Flow Professions, Alchemy (or any craft you have): choose "Push to the cap" and tick "Buy what's missing". **See:** the line under says "about ... at the auction house to reach ..."; pointing at its button with Ctrl held lists Learn / Buy / Make in order.
- [ ] `/flow profchoice alchemy plan`. **See:** the same steps in chat, numbered.
- [ ] **See:** the route has "Buy N X at the auction house (about ...)" steps for the whole path, and Flow Auctions' Buy view lists them. Untick it: they're gone.

## 0t. One choice per profession (0.35.1025; unchecked)

- [ ] `/flow professions`. **See:** a button beside every profession (Carry, Pace, Cap or Not now for a craft; Kept, Part kept or Sold for a gathering one); no "sell all" or "keep for" ticks. A character that had Alchemy unticked and Herbalism on sell all shows Not now and Sold, and Herbalism unticked (no steps).
- [ ] Click Alchemy's button, choose "Not now: keep nothing for it". **See:** the line under says "Alchemy: not now: N materials will be sold, worth about ...", Herbalism's button says Sold and it keeps its steps; at a vendor the Flow Seller offers the herbs.
- [ ] Choose "Use what I carry". **See:** herbs marked kept again; no "Buy ... at the auction house" step for Alchemy on the route.
- [ ] Right-click the arrow (profession steps on). **See:** "My other professions" with Alchemy's ticks, the same as in Flow Professions.

## 0t. Get my XP bonuses (0.35.1030, 0.35.1036; unchecked)

- [ ] No Well Fed dishes, no Cooking materials, a vendor's Well Fed food seen before: **See:** "Buy N ..." at that vendor, with its price; `/reload`, the diagnostics' "xp bonuses" list "to buy" and each chain quest's place ("picked up at the object ...").
- [ ] Route menu: tick Get my XP bonuses (it says not checked in game yet). **See:** the next Cozy Sleeping Bag quest (Stepping Stones) as an Accept step at its object, with "For the Cozy Sleeping Bag: about +3% XP" and, for Horde in Westfall, "Alliance land".
- [ ] With fewer than 5 Well Fed dishes and materials for a Well Fed recipe you know: **See:** "Cook N ..." on the route. Untick: the chain and the cooking step go.
- [ ] Own the bag, buff gone, in a city: **See:** a bag icon above the key; out questing: none. Eat a Well Fed dish and lie in the bag, `/reload`: the diagnostics' "xp bonuses" say "read from the game here" and the steps lose "about".

## 0s. What a swap moved; the grid fits (0.35.1023; unchecked)

- [ ] Flow Edit Mode, View: Cat Form, in a fight. Put Dash on button 1's Alt. **See:** Alt orange-edged, Ctrl (Faerie Fire) blue-edged, the status line "Faerie Fire: moved here when you put Dash on Alt"; Ctrl's tooltip says the same.
- [ ] **See:** the View picker, Copy to..., Reset, All and the C+S column all inside the window's right edge (try UI scale 0.64 and 1).

## 0r. One options window; Grow (0.35.1020; unchecked)

- [ ] Flow Edit Mode. **See:** Buttons, Cooldowns, Buffs, Unit Frames on the window's title bar, gear still there; it says Flow Buttons.
- [ ] Click the cooldown row on the screen. **See:** the window is Flow Cooldowns with Grow. Click Up: the faces stack upward. By its place: back to a row.
- [ ] Move your buffs to the bottom of the screen with Grow on By its place. **See:** they grow up. Click the Flow Tracker: its size and Reset size.

## 0q. One Flow Edit Mode (0.35.1018; unchecked)

- [ ] Right-click a Flow button. **See:** "Flow Edit Mode" where "Edit buttons" was; click it.
- [ ] **See:** a faint outline on the buttons, cooldowns, buffs, Flow Tracker, the arrow and Flow Meters (and unit frames when on), and no "drag to move" text anywhere until you point at one.
- [ ] Drag the Flow Tracker and the arrow; Ctrl + wheel over Flow Meters. A plain wheel does nothing. /reload: each stays where and how big you left it.
## 0p. On a flight: the route planned from where you land (0.35.1016; unchecked)

- [ ] Take a flight from a flight map with steps on the route. **See:** Flow Tracker title "After you land at <place>: N steps"; its order does not change for the whole flight; on landing it may change once (the step the flight was for still first). `/reload` after: the log has "on a flight to ...: the route is planned once from there" and no "first step now" lines in the air.

## 0o. A bank that's sometimes an auctioneer; "Not here: use another" (0.35.1012; unchecked)

- [ ] At the Crossroads with a "take ... out of your bank" step, the auctioneer standing there. **See:** the step goes to Thunder Bluff or Orgrimmar, not the Crossroads; target the auctioneer there: "The Crossroads' banker is an auctioneer now: next bank ..., N yd".
- [ ] Right-click a bank step on the arrow (and in Flow Tracker). **See:** "Not here: use another" under "Skip this step"; click: "... isn't here: ... Next bank: ..." and the step points at the next bank. `/reload` puts that NPC back.
- [ ] `/reload`, `tools\read-diag.ps1`. **See:** "places with two services" names Uninspected Shipment / Auctioneer Quickcoin, the times seen, "schedule: none..." (or the hours), and where the bank step goes.

## 0n. Developer mode and gear set marks (0.35.1008; unchecked)

- [ ] (0.35.1044) `/flow dev off`, `/reload`, wait a minute, `/reload`, `tools\read-diag.ps1`. **See:** "developer mode: off", "chat lines in the first 60 s after login, not typed for: 0" (each one named is a line to move behind developer mode); "gear set marks: ... GetItemIDs yes" with a count of game sets.


- [ ] (0.35.1013) Flow Settings, scroll to the very bottom, tap "Tap 5 times for developer mode" five times. **See:** "4 more", "3 more", "2 more", "1 more", "Developer mode on"; the Flow menu has a Dev section (self-tests, problems, diagnostics...). Tap twice more: off, the Dev section gone.

- [ ] `/flow dev`. **See:** "developer mode on (a developer install)". `/flow dev off`, `/reload`: no Flow line in chat at login but answers to what you type. `/flow dev auto` puts it back.
- [ ] Open your bags with a gear set built (Build sets under your bags). **See:** each piece of the set Flow keeps has the set's picture top left; hover: "Gear set: <name>". An upgrade still has its arrow in the bottom row.

## 0m. Flow Auctions: items you can find, a price reset, the chart's dots, experiments, BoE greens (0.35.1005 on; unchecked)

- [ ] (0.35.1005) Flow Auctions, Sell, with your bags open. **See:** each row shows the item's icon and its name in its quality's colour; pointing at a row shows the game's item tooltip and a yellow frame round each bag slot holding it (bags shut: the tooltip says to open them); leaving the row clears the frames; clicking the icon opens Flow Prices' chart for it.
- [ ] (0.35.1006) Type your own price on a Sell row, Tab away. **See:** a round-arrow button left of the gold box; hover it: Flow's price, the cheapest seen and how long ago; click it: the boxes show Flow's price again and "(your price)" is gone; the count you set stays.
- [ ] (0.35.1007) Alt + click an item you've posted (Kingsblood). Point at a price dot, then at a grey "you posted" mark. **See:** no tooltip; the strip under the dates says the price and when ("not a sale" for a dot), and for your post how many, at what, by whom, for how long and what became of it (sold, back unsold, not sold yet); moving off puts the hint back.
- [ ] (0.35.1027) Flow Auctions, Sell, a herb you hold 100+ of: click Ladder. **See:** Flow Price Ladder offering stacks of 20, 8 prices from 90% to 160% of the cheapest; change one box, the list follows; Start: the row says "(ladder)" and its button "Rung 1/8"; each press posts the next rung at its price. After all come back and the mail is read: the row says "Learned: sells at up to ..." and Flow's price for it is that. `/flow ladder` lists each rung. Note whether one click could post more than one rung (it shouldn't).
- [ ] (0.35.1038) Post something, leave and come back to the auction house later. **See:** `/flow posts` says "still up ... h after posting" or "seen sold on the house ... h after posting" for it; `/reload`, `tools\read-diag.ps1`: an `[ah] owned: N auction(s) read ...; the first as the game gave it: ...` line (if the price there is the whole auction's, not each, say so).
- [ ] (0.35.1011) `/flow dev on`, then `/flow priceexp`. **See:** Flow Price Experiments, starting "Are pricing experiments running?", then your experiments, each item Flow would post with its price's source and data, the latest posts. `/flow dev off`: `/flow priceexp` says it's for developers. After a sale while online, `/reload` and look for `[ah] notice` lines in the diagnostics log: which event says "A buyer has been found".
- [ ] (0.35.1015) A green bind-on-equip piece you don't need, with a price seen (Alt + click: its chart). **See:** at about twice its vendor price or more: a green "BoE" mark on its slot, its tooltip reason starts "list it: bind on equip" with the numbers, Flow Auctions' Sell lists it, the Flow Seller doesn't sell it; at about its vendor price: sold to the vendor as before.

## 0l. Flow Look picks a live mob of yours (0.35.999; unchecked)

- [ ] At a contested spawn (Silithid Invader), target one someone else tagged, press Flow Look's key. **See:** your target is not cleared and put back; a live free one in sight is targeted and tagged in the same press, else "No live Silithid Invader in range" and no cast.
- [ ] A dead one targeted: the press never tags it. A live free one targeted: the press only casts the tag spell (no target flicker).
- [ ] (0.35.1035) Each press line may end "your target after: dead" (the name search found a corpse) or "range not known for N" (Forever hides range for nameplates): report either.
- [ ] (0.35.1000) Tick Flow Settings, Finding your way, "Flow Look targets the mob it picked by its nameplate" first for the plate check.
- [ ] `/reload`, `tools\read-diag.ps1`: each "press" line under Flow Look ends "picked keep / plate nameplateN / none; skipped N dead, N someone else's, N out of range". If "plate" presses never change your target, `/target nameplateN` doesn't work in a macro on Forever: report it.

## 0k. Every dropper under Ctrl (0.35.997; unchecked)

- [ ] Point at Silithid Talon (or any quest drop). **See:** "Drops from N creatures: <name> NN%, <name> NN% ..." and no stack count on that line.
- [ ] Hold Ctrl over it. **See:** at once, "Stacks of 20" on its own line, then "Dropped by:" and every mob a line, best chance first, with elite or rare and level; a long list ends "and N more". Let go: short again.
- [ ] An item several vendors sell, held with Ctrl: "Sold by:" and each vendor.

## 0k. Buttons 2 to 4 follow your form; the swing timer (0.35.1044; unchecked)

- [ ] A druid with button 2 a Fight button: pull in Cat Form (button 2's key Ferocious Bite), go Bear in the fight. **See:** button 2's key and presses change to Bear's spells; back to Cat: Ferocious Bite again.
- [ ] Untick "Change the key with your form in a fight": neither button 1 nor 2 changes with the form.
- [ ] Auto-attack a mob. **See:** a thin light line along the top of every Flow button and small icon, filling and starting again with each swing. Untick "Swing timer on every press": gone.
- [ ] After a reload, the diagnostics: "form follow (buttons 2 to 4)", "swing timer:", "the game says: form", "sparks (face size", "Flow Buttons' View strip".

## 0j. The editor: swap, View, no special button (0.35.996; unchecked)

- [ ] Edit buttons. **See:** "View" and a dropdown naming your mode where "Casts (click to choose)" was; it fits inside the window.
- [ ] View: Cat Form, in a fight. Click button 1's Alt, choose Dash. **See:** Dash on Alt, Faerie Fire on Ctrl, neither anywhere else. Pull as a cat: Alt casts Dash, Ctrl casts Faerie Fire.
- [ ] Click button 1's key, choose a spell. Out of a fight in that mode the key shows and casts it; "Follow Flow's pick" gives it back.
- [ ] Click another button's key, "Follow Flow's pick": it shows what button 1's key shows, and follows it.
- [ ] "Using my changes" clicked: it reads "Using Flow's choices", the grid is Flow's layout; clicked again: yours are back.
- [ ] Reset to Flow's, this mode: the orange edges go.
- [ ] Flow Settings and the buttons' right-click menu say "Cooldowns"; `/flow help` says Flow Cooldowns.

## 0i. Opener, and keys by condition (0.35.995; unchecked)

- [ ] Cat Form, Prowl, Ravage a mob. **See:** Q shows and casts Ravage while hidden; from the first press in the fight Q casts Claw. Claw is on no other press.
- [ ] Out of a fight, all buffs on, nothing on you: the Cures and Buffs button's key is the buff that comes off next, never Remove Curse.
- [ ] Cancel Mark of the Wild: the key is Mark of the Wild; cast it, cancel Thorns: Thorns.
- [ ] Get poisoned (or a party member does): the key is Abolish Poison, its tooltip says "on <name>"; cured: back to the default.
- [ ] A party member dies out of a fight: the key is Revive or Rebirth, "on <name>".
- [ ] In a fight, button 2's key with Ferocious Bite is in full colour while it can be cast.

## 0h. One face, one mark (0.35.992; unchecked)

- [ ] In a fight, short of energy or mana: buttons 2, 3 and 4's own pictures show the thin waiting bar, as the small icons do.
- [ ] Cast a spell with a cast time from a Flow press. **See:** the bar along the bottom edge of that press's picture (and any other press holding the spell), not on the others.
- [ ] Target an enemy. **See:** sparks round exactly one picture, the spell to press next; press it: it casts. On cooldown or unpaid: no sparks there.
- [ ] No orange ring or edge round a fight spell any more; no glint round the edges unless ticked in Flow Settings, On your screen.
- [ ] Sparks on a small icon are smaller and sit on the icon (not beside it, not under it).
- [ ] Flow Problems lists no "press: face ... has no ..." line.

## 0g. The editor by situation (0.35.991; unchecked)

- [ ] Right-click a Flow button, Edit buttons. **See:** a "Situation" line under the keys naming where you are, with "(now)".
- [ ] Click it and pick another (Bear Form, in a fight). **See:** the Casts column changes to that form's presses.
- [ ] Click a press there, choose a spell: castable ones first, others grey. Go into that form: the press casts it.
- [ ] Copy to... another situation, then look at it: the same orange-edged presses.
- [ ] Reset... this situation: its orange edges go; the other keeps them. Reset every situation: none left.
- [ ] All situations: a list under the window, a line each; click a line: shown above. Nothing overlaps the Swap row or the status line.

## 0f. Situations (0.35.990; unchecked)

- [ ] `/flow buttons situations` names the situation you're in (your form, in a fight or out). Change form: it changes.
- [ ] A press you gave a spell before this version (Flow Buttons, orange edge) still casts it in every form it did.
- [ ] In Cat Form give a press a spell; change to Bear Form: that press is Flow's default again; back in Cat Form it's yours.
- [ ] Prowl: a press you chose for Cat Form in a fight is still there (it was written for hidden too). Change it while prowling: Cat Form's stays as it was.

## 0e. Buttons show what they cast (0.35.989; unchecked)

- [ ] In Cat Form, Prowl, open on a mob with button 1, then press button 2's key (Ferocious Bite with combo points): it casts. Its icon never shows a spell the key does nothing for.
- [ ] After that fight, Flow Problems has no "press" line; if it has one, send it.

## 0a. Fight order, the ring, the pet, the first-time set-up (0.35.983; all unchecked)

- [ ] F0. (0.35.988) Cat druid, buttons 1 and 2 on Fight (Q and E), level 30+. **See:** Q Claw (Ravage
  while you prowl), Shift + Q Rake, Alt + Q Faerie Fire, E Ferocious Bite, Shift + E Rip, Dash and Cower on
  Ctrl or Ctrl + Shift (not Alt; 26.53.313). Prowl, then pull: only Q changes; over a whole fight and the next pull no
  other press moves. Hover a press: its tooltip starts with its kind ("Finisher: ..."). Bear Form: Feral
  Charge on a press; in Cat Form the diagnostics' "fight order" says "known, placed only in their form".
  Untick and tick "Keep my fight presses where they are": the presses are laid out afresh.

- [ ] F1. With two buttons both on Fight (Q and E), target an enemy. **See:** your first fight spell on
  Q, the second on E, the third on Shift + Q, the fourth on Shift + E. A warlock or other class with
  its first rotation off: Q isn't empty, and pressing it casts. Druid: the same order in caster, cat
  and bear (change form in a fight: Q and its presses follow).
- [ ] F2. Fight with a damage over time spell. **See:** an orange ring on the press to use next; once
  the dot is on the target the ring moves to the next one, and comes back as it runs out.
- [ ] F3. Warlock or hunter with a pet: tick "Send my pet as I press button 1's key", target, press Q.
  **See:** the pet goes at the start of your cast and the spell casts. Then `/reload` and the
  diagnostics' "pet": the pulls marked "[key sent the pet]" with the pet starting early. If Q casts
  nothing with it on, untick it and say so.
- [ ] F4. On a fresh character with `/flow reveal reset` and Flow's saved data cleared: target an
  enemy. **See:** the guide with four choices; pick each in turn (`/flow jobs` to go again), bind keys
  (Escape skips one). **See:** every button you picked on screen at once, and a chat line saying what Q
  casts; Q casts it at the enemy.

## 0b. Landed while this list was written (0.35.946 to 0.35.952; all unchecked)

- [ ] N1. **(0.35.948)** With Rest on button 3 or 4, win a fight hurt. **See:** food or a bandage on
  that button's key (the big icon), its own spell back once you've eaten. Stand in a city with a buff
  due and don't press: the button goes away after 30 seconds and comes back at a fight. Right-click
  button 3, "Always show": it stays.
- [ ] N2. **(0.35.950)** `/flow tidy`. **See:** Flow Quest Log on Ready to hand in, Flow
  can't place, Could drop (Drop still asks first) and every quest thing you hold, bags and bank.
- [ ] N3. **(0.35.950)** In a group, have someone share several quests. **See:** only the ones on your
  route or about your level in your zones are taken; one chat line says which were left and why.
- [ ] N4. **(0.35.952)** With cooking or crafting materials in your bags and bank: look at the route's
  profession steps and `/flow held`. **See:** "Cook 12 ... (Cooking 130 to 142)" from what you hold,
  the bank fetch before it; a trainer step for a recipe you hold materials for; a material for a
  recipe nobody you've seen teaches is sold, with the reason.
- [ ] N5. **(0.35.951, 0.35.949, 0.35.946, 0.35.947)** Walk in and out of a doorway toward a step inside;
  travel ten minutes; open the bank; `/reload`. **See:** the arrow doesn't swap between straight and
  the trail; no hitch twice a minute; Flow Banker's list is whole at once; the self-tests' time by
  area in the diagnostics.

## 0c. From pull requests 62 to 77 (0.35.965 to 0.35.981; all unchecked, each off until ticked unless it says otherwise)

- [ ] P1. **(0.35.981, on by itself)** `/reload` twice and read the diagnostics. **See:** 0 self-tests failed,
  among them the new ones (HelpAdvice, OneButtonJobs, ArrowEcho, MinimapFrame, InfoBar, UnitFrames,
  YourBuffs, MacroIconSearch, SettingsShare, Shortfall, OneChoice, DungeonRuns, Windows); on a new
  level 1 character too. `/flow help`, `/flow rot`, `/flow tracker`: no line with letters missing.
- [ ] P2. **(0.35.966; one window since 26.52.74, so skip)** Open Flow Dungeon Map and Flow Dungeon Quests; click each. **See:** the
  one clicked comes in front. Flow Buttons and Flow Feedback open above the game's windows.
- [ ] P3. **(0.35.967)** Untick "Flow Improvements: the ! button and its list in chat", `/reload`. **See:** no
  ! button, nothing listed in chat at login; `/flow advice` still lists. Tick it again.
- [ ] P4. **(0.35.968, on by itself)** Open the game's group finder. **See:** a Flow Dungeon Map tab on its
  top edge that opens Flow Dungeon Map; `/flow buttons` lists it and says which frame it found.
- [ ] P5. **(0.35.969)** Tick "Search box on the macro icon window", `/macro`, New. **See:** a search bar by
  the icon window; typing a spell's name filters the icons; the macro's name and chosen icon are not
  reset; clearing the box brings every icon back; Okay makes the macro. Then "--- problems" has no
  `macroicons` line and `taint.log` names no Flow line. Untick: the bar is gone.
- [ ] P6. **(0.35.970)** `/flow export settings`, copy the line, change two ticks, `/flow import settings`,
  paste. **See:** Flow Settings Import lists those two changes by name; Apply puts them back.
- [ ] P7. **(0.35.971)** Tick "Pick the only line when an NPC offers just one"; talk to a banker, a flight
  master, a profession trainer. **See:** the service opens at once; with Shift held it doesn't; a
  vendor's shop still opens as before with the tick off. `/flow onechoice` says what it picked.
- [ ] P8. **(0.35.972, on by itself)** In a dungeon, kill a boss with Flow Dungeon Quests open. **See:** a
  line with the bosses beaten this visit, your last run and your average, none cut off; the same
  count the chat line gave on entering.
- [ ] P9. **(0.35.973, on by itself)** Open Flow Batch with a recipe one material short and that material in
  the bank. **See:** "Almost: what you're missing" says it is in your bank, as Flow Crafting Plan does.
- [ ] P10. **(0.35.974)** `/flow buffs on`. **See:** a list of your buffs with time left under the player
  frame; clicks pass through it; it moves in edit mode; in a fight the rows stay and count down.
- [ ] P11. **(0.35.975)** `/flow nav profarrow echo` with a profession step. **See:** a violet see-through
  copy behind the main arrow, tucked under it when both point the same way, out below when not, never
  on the main arrow's text. Say whether tucked-when-close is the right way round. Then choose "under"
  and "beside" again: both as they were.
- [ ] P12. **(0.35.976)** Turn on Flow's minimap frame, then each "Minimap frame marker" tick in turn.
  **See:** a marker in the groove toward that thing; with the tick off the rim arrow is back.
- [ ] P13. **(0.35.977)** Tick "A job is on one button only", then tick Buffs on a second button. **See:**
  it moves there and Flow says so. Untick: a job can be on two buttons again.
- [ ] P14. **(0.35.978)** Give button 3 a key and tick "Flow Look's key" in its jobs, with a step that
  names a mob. **See:** the key targets it, in a fight too; with no name the key does nothing; the
  button's other spells are on Shift, Ctrl and Alt in and out of a fight. No blocked action.
- [ ] P15. **(0.35.979)** `/flow infobar on`. **See:** a bar at the top with gold, bag room, durability,
  experience and the clock; a click on an item opens its menu. Tick "Flow Top Bar at the top moves
  the game's frames down", fight something, untick it. **See:** the minimap and buffs move down and
  come back exactly; no blocked action; `taint.log` names no Flow line.
- [ ] P16. **(0.35.980)** `/flow frames on`, target something, join a party, fight. **See:** Flow's frames
  for you, your target, its target, your pet and party; bars fill though health is hidden; a member
  joining mid-fight gets a frame; right-click gives the unit's menu; no blocked action. `/flow frames
  game hide` then `game show`: the game's frames go and come back as they were.

## 0d. Also landed while this list was written (0.35.954 to 0.35.984; all unchecked)

- [ ] D6. **(0.35.1004)** Flow Unit Frames on, open Flow Edit Mode, right-click a frame's handle. **See:** a menu: untick Your
  party: the party frames go; Percent: the health in percent; + in Size: that frame grows; Lock them: the handles go (untick
  in Flow Settings, "Lock Flow Unit Frames"). Log another character: its own places. No blocked action.
- [ ] D5. **(0.35.1003)** Click Flow Top Bar's free-slots item. **See:** every bag opens; again: they close; Shift-click: the
  keyring. Tick "Fold the game's bag buttons into one". **See:** the backpack, bag and keyring buttons go see-through
  and can't be clicked; untick: back. No blocked action, in a fight too.
- [ ] D4. **(0.35.1002)** With Flow Top Bar on, gain some XP. **See:** the purple strip under the bar grows, rested paler
  ahead of it; watch a faction: a green strip; hover: the numbers. Tick "Hide the game's XP and reputation bars", in a
  fight and out. **See:** the game's bars go see-through after the fight, come back on untick; no blocked action.
- [ ] D8. **(0.35.1017)** Right-click Flow Top Bar, tick Coordinates. **See:** a line in chat naming any map add-on that
  also shows them; the location item shows just the zone. Click the coordinates: they are in the chat box; Shift-click:
  Flow Copy with them.
- [ ] D7. **(0.35.1014)** Right-click Flow Top Bar, Minimap, In the bar. **See:** the minimap gone; Mail, Calendar and
  Add-on buttons on the bar; the location item has a magnifier. Click it: the minimap opens under it; click the map:
  stays; click elsewhere: closes. Pin it (right-click the location): stays. Click Add-on buttons: one menu, each row
  works. Get mail: "New". No blocked action, and nothing moves in a fight.
- [ ] D11. **(26.51.5)** Flow Top Bar with Bags, Hearthstone, Durability and Friends online. Right-click each. **See:** its own
  options first. Bags, Show bag slots: a strip under it; drag a bag onto an empty slot: it goes on; drag one off: it
  comes off; in a fight a line says after it. Hide the game's bag bar: the game's bag buttons gone, back when unticked.
  Click the hearthstone's icon: you hearth (no blocked action, also after a fight). Durability's tooltip: every item,
  worst first; after a repairer, "Repair: about ...". Click Friends online: the friends list.
- [ ] D10. **(26.51.3)** Flow Top Bar with Calendar, Guild online, Reputation and Other add-ons' minimap buttons. **See:** a click
  on the calendar opens the game's calendar, on Guild online the guild window (in a fight: a line saying after it); the
  reputation item names the faction you watch; the minimap-buttons menu lists your add-ons by name and icon, no Questie
  pins, and a row opens that add-on. No blocked action.
- [ ] D9. **(0.35.1052)** Flow Top Bar with the clock. **See:** the time with a small S; hover: both times named. Click it:
  local with L; again: both; again: server. Right-click the bar, Clock: the same three. `/reload`, then the diagnostics'
  "clock:" line: the game's time and the bar's agree.
- [ ] D3. **(0.35.1001, 0.35.1022)** `/flow infobar on`. **See:** the bar spans the screen; the minimap stays where the game
  (or its Edit Mode) put it; move it there yourself. Tick "Flow Top Bar at the bottom of the screen": it sits on top of
  the action bars.
- [ ] D2. **(0.35.993)** In a dungeon, Flow Meters on Run: no Taking part column. Right-click, tick Taking part
  (this run). **See:** "Name (4/6)" after each name, no wider window; hover a heading: what it means. Tick
  Flow Unit Frames (Flow menu, Show, Unit frames). **See:** the game's player and target frames gone;
  untick "Hide the game's own player and target frames" in Flow Settings: back. Open Flow Edit Mode with no
  target. **See:** every unit frame up with its handle, draggable on the first try. Flow menu, Show: Cooldowns, Buffs, Top bar.
- [ ] D1. **(0.35.987)** Right-click the Flow Tracker, point at Windows. **See:** the windows first (Settings to
  Feedback), a line, then ticks for Tracker, Meters, Cooldowns, Buffs, Top Bar, Unit Frames. Tick
  Flow Buffs and Top Bar: each shows at once, and Flow Settings shows them ticked; untick: gone. In a fight,
  Settings, Buttons and Unit Frames are greyed. (0.35.994) Hold Shift over Flow's player frame with a Shift click binding: the click card shows.
- [ ] D0. **(0.35.986)** On Test of Strength (Rok'Alim the Pounder, Thousand Needles), open the world map
  and point at the step in the Flow Tracker. **See:** every place it's seen as a pin (the arrow's one as
  before), a line with chevrons if the quest data gives it a path, the same on the minimap; its tooltip
  says "seen at 2 places" and, once you've been to one, "Checked 1 of 2". With a path, the arrow says
  "On its path: N yd". Diagnostics "area spots": a "mob spots: npc 4499" line with its waypoints.
- [ ] D1. **(0.35.984)** Follow a step to collect an item that a mob drops. **See:** the step names the
  mob that drops it; the arrow, the minimap dot and the world map all point at the same spot.
- [ ] D2. **(0.35.956)** Out of a fight with two of your buffs off, and a group member missing one.
  **See:** each buff comes up on its button's key, one after another, the group's too.
- [ ] D3. **(0.35.954, 0.35.960)** Walk through a doorway and to the end of a walked trail; get a
  quicker way that casts, rides and flies. **See:** the arrow doesn't jerk at the door or the
  trail's end; the arrow's "Quicker:" line says "cast, ride, then fly".
- [ ] D4. **(0.35.957, 0.35.959)** Open the Dungeons menu and hover zones on the world map.
  **See:** dungeon and zone levels as the game gives them (compare two with the game's own group
  finder); nothing reads "?-?".
- [ ] D5. **(0.35.958)** At a flight master far from home. **See:** no route flight over a connection
  Flow hasn't seen; `/flow crossings` lists the doubtful ones.
- [ ] D6. **(0.35.962)** Flow Dungeon Map, "For:" set to "Every spec you play". **See:** each drop
  judged for each of your specs, an upgrade for any marked.
- [ ] D7. **(0.35.982)** On a warlock or priest (or any class), look at bag items. **See:** every
  spec's upgrade mark has its own picture, none blank.
- [ ] D8. **(0.35.963)** Right-click Flow Meters, Show, **Hide**. **See:** the meters go and stay gone
  in a group until you choose Show again.
- [ ] D9. **(0.35.965)** `/flow spec` on a character whose spec isn't Flow's levelling one. **See:**
  "your spec: ..." first, then Flow's advice.

## 1. The buttons (secure: a mistake here blocks your key)

- [ ] 4. **(unchecked, 0.35.942)** In Travel Form, target an enemy and press your key to pull, so
  you change to Cat Form in the fight; then press **Shift + key** and **Ctrl + Shift + key**.
  **See:** each casts what its small icon shows. `/flow key test` after the fight says the keys
  are bound and names no fault.
- [ ] 5. **(0.35.910, 0.35.879)** Right-click a Flow button, **Edit buttons**; in Flow Buttons'
  Casts column click button 1's Shift press and give it a spell "In Cat Form" and another "Out of
  a fight". **See:** an orange edge on the press; in Cat Form in a fight Shift + key casts the
  first, out of a fight the second; `/flow buttons pins` lists both. Right-click the press to
  give it back to Flow.
- [ ] 6. **(0.35.858)** Still in Edit buttons: drag a button, wheel over it to size it, add a
  fourth button and remove it. Then get attacked while it's open. **See:** every button shows
  with its number, key and jobs; the fight ends edit mode with the button where you let go, and
  no "blocked action" message.
- [ ] 7. **(0.35.843)** Right-click button 2: untick and tick a job, tick "Only these jobs",
  "Swap with button 3", then "Back to the default set-up". **See:** the button's spells change
  with each, keys and places stay, and the default comes back whole.
- [ ] 8. **(0.35.878, 0.35.864)** In Cat Form, hold Shift, then Ctrl, then Alt, then Ctrl + Shift.
  **See:** the same four spells at every pull (your class's own for the form); the small icon for
  what you hold is ringed green on every button; the big icon doesn't swap.
- [ ] 9. **(0.35.845, 0.35.881, 0.35.838)** Fight in Cat Form, then swim in Aquatic Form, pressing
  every button. **See:** nothing takes you out of your form by itself; no heal on a fight press in
  Cat Form; in Aquatic Form no Wrath or Shred on a key.
- [ ] 10. **(0.35.837, 0.35.877, 0.35.935)** Win a fight hurt and low on mana. **See:** the
  buttons stay up while you heal; button 1 offers drink, food or a bandage, then your heal; once
  you're full and nothing is due the buttons and the cooldowns row go away, and a button that
  waits says how long is left.
- [ ] 11. **(0.35.875)** Click the small icon beside button 3 (its Shift spell). **See:** it casts.
- [ ] 12. **(0.35.847, 0.35.855, 0.35.884)** Use Prowl and a long cooldown. **See:** one row of
  cooldowns (no second column beside button 1); Prowl says "on" while you prowl, then counts
  down; hold Ctrl and drag the row, and it stays there after `/reload`.
- [ ] 13. **(0.35.866, 0.35.903)** After three fights: `/flow buttons pull`. **See:** each pull
  with its day, Flow's version, and what every press held and why.
- [ ] 14. **(0.35.832, 0.35.865)** With a quest that uses an item on a creature (Kodo Roundup's
  kind), target one and press your key; and loot an item that starts a quest, accept it. **See:**
  the key uses the item on the neutral creature; the quest-starting item stops being offered once
  you have the quest.
- [ ] 15. **(0.35.886, 0.35.888; paladin only)** Put Kings on yourself from button 2. **See:** Flow
  keeps Kings up, and another paladin's blessing on you doesn't stop it asking for yours.

## 2. The route's rules (it must stick with you)

- [ ] 16. **(unchecked, 0.35.945)** Get a step held first (take a flight for a step, then stand
  where another step is nearer) until "A quicker way" shows under the Flow Tracker. **See:**
  "Taking the quicker way in 5..." with a shrinking line; it waits while your mouse is on it and
  in a fight; at 0 the route changes and chat says so. Next time press **Keep mine**: the route
  stays. Untick "Take a quicker way by itself after 5 seconds" (Flow Settings, Finding your way):
  it only offers.
- [ ] 17. **(unchecked, 0.35.944)** Look at a pick-up and a hand-in step in the Flow Tracker and
  under a ring on the flight map. **See:** the person first, the quest in quotes
  (`Sovik: accept "Chief Engineer Scooty"`), not cut off on the flight map.
- [ ] 18. **(unchecked, 0.35.943)** At a flight master, compare the route's flight step with the
  flight map; `/flow crossings`. **See:** no step asks for a flight the map doesn't offer; a
  teleport step says the way on ("Cast Teleport: Moonglade, then ..."); the diagnostics' "flight
  routes" names no refused flight.
- [ ] 19. **(0.35.927, 0.35.862, 0.35.938)** Note your first step, `/reload`: same step. Hearth
  or fly for a step, log out, log in. **See:** the step you travelled for is still first.
- [ ] 20. **(0.35.807, 0.35.852, 0.35.880, 0.35.909)** Follow a "Fly from A to B" step: walk to
  the flight master, open the map, fly. **See:** the step doesn't change as you arrive at the
  flight master; after landing the step you flew for is first and stays first.
- [ ] 21. **(0.35.871)** Right-click a step, "Skip this step", "For 30 minutes". **See:** the route moves
  on; `/flow nav skipped` lists it; it's back half an hour later (or `/flow nav unskip`).
- [ ] 22. **(0.35.768, 0.35.773, 0.35.775)** When the route next sends you by zeppelin or boat.
  **See:** a "Zeppelin to ..." step at the tower before the step it's for; after landing that
  step stays first; the way back waits while there's more to do on this side.
- [ ] 23. **(0.35.763, 0.35.931)** Walk toward a step past other steps; then pick a step yourself.
  **See:** the arrow doesn't swap to a far step for a few yards; your own pick isn't in "broken
  promises" after a `/reload`.
- [ ] 24. **(0.35.779, 0.35.789)** In a zone you haven't ticked (Flow Router, Route, Zones), talk
  to a quest giver; then in a city. **See:** Flow leaves the new quest to you and says so once;
  your own quests there still get steps; in a city only your route's quests are accepted.
- [ ] 25. **(0.35.939)** With a chain begun at a lower level in your log. **See:** its next part is
  on the route though it's low level for you.

## 3. Saved data (a mistake here loses something)

- [ ] 26. **(0.35.924, 0.35.926, 0.35.922)** Open your own profession window, then click a
  profession someone linked in chat, then `/reload`. **See:** your recipes are still yours (Flow
  Batch lists nothing to make in the linked window); Flow Crafting Plan still shows materials for
  recipes you don't know.
- [ ] 27. **(0.35.772)** After `/reload` away from the auction house, `/flow price <item>`.
  **See:** the chart opens with its history (the FlowPrices add-on loaded on demand); reloads
  aren't slower than before.
- [ ] 28. **(0.35.845, 0.35.843)** Go from four buttons to two and back. **See:** each number of
  buttons keeps its own set-up.
- [ ] 29. **(0.35.911)** Add a line to your custom route, `/reload` twice. **See:** `/flow focus`
  shows your own history, with no "a line removed: Cure Poison" from a self-test.
- [ ] 30. **(0.35.812)** After `/reload`, open the route menu. **See:** "Flight paths" is still
  ticked (a self-test used to untick it).

## 4. Quests

- [ ] 31. **(0.35.791, 0.35.826, 0.35.870)** At a quest giver. **See:** a Flow bar with "Accept
  Flow's route" and "Accept everything"; a route quest is taken for you, the one offered right
  after a hand-in too; a quest not on the route gets a line in chat before you accept.
- [ ] 32. **(0.35.790, 0.35.806, 0.35.811)** Click the Flow Quest Log tab on the world map. **See:**
  each quest as Do now, Later, Run or Could drop, with a reason; the Zones tab says how many are
  left for you here; a column header's menu stays open while you tick; "Show on map" opens the
  zone.
- [ ] 33. **(0.35.786, 0.35.792)** In Flow Router click a "2/10" badge; click a step's card link.
  **See:** Flow Quest Line with the chain in order, in front; "Open in Flow Quest Log" scrolls to
  the quest.
- [ ] 34. **(0.35.861, 0.35.835)** With a quest that counts several kinds of creature at one camp.
  **See:** one row ("Kill Hatefury: 6 kinds (2 quests)"), its tooltip listing each objective, and
  Flow's skull over every kind.
- [ ] 35. **(0.35.754, 0.35.758, 0.35.841, 0.35.802)** Point at a quest mob; hold Ctrl; point at
  a faction's creature. **See:** what it drops for your quest and how often; with Ctrl every mob
  that drops it; "a kill gives +5 ..., -25 ..." for reputation; a held elite says why it's held.
- [ ] 36. **(0.35.860 to 0.35.873)** An escort, or a giver who walks a road (the Desolace
  caravan). **See:** the step names the giver, goes where they give the quest or waits where
  their path starts, and an escort above your level waits.
- [ ] 37. **(unchecked, 0.35.908; 0.35.915)** With "You're Hired!" or a Waylaid Crate in your
  bags. **See:** a step for each crate, saying "you have 1 of 10 ...: gather them, or buy them at
  the auction house".
- [ ] 38. **(0.35.844)** In Desolace with Gelkis or Magram Alliance. **See:** Flow tells the rival
  quests apart and doesn't route you to undo your own standing.

## 5. Dungeons (one run)

- [ ] 39. **(0.35.850, 0.35.933, 0.35.929)** `/flow dungeonwindow`; right-click the Flow Tracker,
  Dungeons. **See:** every dungeon at your level (more than 6), each with its level and where its
  door is, how far you are with each, and a box that puts one on your route.
- [ ] 40. **(0.35.900, 0.35.907)** Ctrl + "Do this dungeon first". **See:** the route is
  that dungeon and the way to it, nothing else.
- [ ] 41. **(0.35.895, 0.35.916)** Walk in. **See:** its quest lines and "Last run here: ..." (the
  second time); the Flow Tracker shows the dungeon's quests and bosses; its rows click in a fight.
- [ ] 42. **(0.35.928)** Inside, click the map button on the Flow Tracker's title bar; bind "Flow
  Dungeon Map" in `/flow bind` and press the key in a fight. **See:** Flow Dungeon Map opens on
  your next quest there, with a "Next: ..." bar; the key opens and closes it.
- [ ] 43. **(0.35.819, 0.35.874)** On Flow Dungeon Map. **See:** each boss as a small table, a note
  of at most three sentences, drops with "For:" your spec and "Upgrades only"; click a note to
  copy it.
- [ ] 44. **(0.35.937)** In a group: `/flow meters run`, and `/flow meters runs` afterwards. **See:**
  the whole run's numbers and who took part.
- [ ] 45. **(0.35.916)** Leave with a quest unfinished. **See:** "... isn't done: 3/6 ..." once.
- [ ] 46. **(unchecked, off by default: 0.35.895, 0.35.874)** Tick "Show a boss's drops during its
  fight" and "Drop chances on Flow Dungeon Map" (Flow Settings, Loot and selling). **See:** Flow
  Boss Drops during a boss fight, taking no clicks; a Drop column after some loot. If either
  misbehaves, untick it and say so: both stay off for players.

## 6. Bags, the vendor, the bank, loot

- [ ] 47. **(unchecked, 0.35.941)** `/flow roll window`, drag the sample, `/flow roll window done`;
  then win a roll in a group. **See:** the roll window comes up where you dropped the sample.
  `/flow roll window back` returns it to the game's place.
- [ ] 48. **(0.35.752, 0.35.863, 0.35.917)** At a vendor with nearly full bags. **See:** Flow Seller
  on top of the vendor window with the Merchant and Buyback tabs clickable; crafting materials
  only under "Also sell N crafting items to make room"; an item sent to the vendor shows its
  vendor and auction numbers.
- [ ] 49. **(0.35.829)** Abandon a quest whose item is in your bags. **See:** it's no longer "keep:
  a quest you haven't done uses it".
- [ ] 50. **(0.35.783, 0.35.813)** At the bank with an item for a quest handed in across the sea.
  **See:** Flow Banker says which quest and where; a step takes it out before the hand-in.
- [ ] 51. **(0.35.936, 0.35.906, 0.35.848)** Open and close bags, loot with bags shut, visit the
  bank. **See:** no visible hitch.

## 7. Auctions and gold

- [ ] 52. **(0.35.920, 0.35.940)** At the auction house, the Flow Auctions tab. **See:** one
  window; Summary, Sell, Buy and Market stay clickable over the lists; Market has a row an item.
- [ ] 53. **(0.35.921)** Post an item from Sell, then `/flow posts`. **See:** it posts only after
  reading the price at this visit; the post is listed with its price; in Booty Bay, Gadgetzan or
  Everlook the prices are that house's own.
- [ ] 54. **(0.35.923, 0.35.932)** `/flow market`, and `/flow farming` after an hour out. **See:**
  what sold and how fast; what you looted and its worth, zone by zone.

## 8. The map, windows and settings

- [ ] 55. **(0.35.810, 0.35.816, 0.35.882, 0.35.883)** Open the world map. **See:** one round Flow
  button top left (click: all of Flow's drawing off and on; right-click: the layers and "Open Flow
  ..."); the route as still dashes with small numbered discs and a gold ring on your next step.
- [ ] 56. **(0.35.856)** Point at the minimap's pin, Flow's ring and a step on the world map.
  **See:** each says what to do there, as the Flow Tracker's tooltip does.
- [ ] 57. **(0.35.817, 0.35.823)** Open Flow Dungeon Map, Flow Quest Log and Flow Quest Line
  together; click between them. **See:** each window whole, the clicked one in front, every
  close X clickable.
- [ ] 58. **(0.35.834, 0.35.849, 0.35.899, 0.35.913)** Open bags, talents, spellbook, character,
  a profession, the bank and the map. **See:** Flow's tabs right on each window's top border;
  nothing in the taint log about them.
- [ ] 59. **(0.35.850, 0.35.854)** `/flow settings`: type "combat" in Search; change "Settings
  filed" to by subject and back. **See:** the page jumps to matches; both filings list every
  setting.
- [ ] 60. **(0.35.896, 0.35.898)** `/flow feedback`: pick "a problem", type two lines with your
  character's name in them, Make the text. **See:** Flow Copy with one block, your name taken out.
- [ ] 61. **(unchecked, off by default: 0.35.896)** Tick "A Copy button on the chat window" and
  "Clickable web addresses in chat" (Flow Settings, On your screen). **See:** a Copy button that
  opens the chat's last lines as text; an address typed in chat is a link that opens a copy box;
  no taint or error on chat lines. If not, untick: both stay off for players.
- [ ] 62. **(0.35.797 to 0.35.800)** `/flow threat badge`, in a group fight. **See:** the threat badge at the nameplate's side as a
  framed box that fits "100%", turning yellow then red. `/flow threat bar` brings the bar back.
- [ ] 63. **(0.35.746 to 0.35.761)** `/flow look`, give it a mob's name and a key, press the key
  near one. **See:** one press targets and tags it.

## 9. The other seven classes (needs an alt; all first guesses)

- [ ] 64. **(unchecked, 0.35.889 to 0.35.897)** On a Hunter, Mage, Priest, Rogue, Shaman, Warlock
  or Warrior: `/flow spec`, `/flow talents`, Flow Improvements, then tick "A first rotation for
  your class" (Flow Settings, Easy keys) and fight. **See:** spec advice that says it isn't
  checked in game; a build marked "not checked in game yet"; "go train X" lines; with the tick
  off the key suggests nothing, with it on a sensible spell and no error.

## 10. Small fixes, in groups

- [ ] 65. **Stutter (0.35.796, 0.35.801, 0.35.805, 0.35.831, 0.35.836, 0.35.930).** Play ten
  minutes, open the world map with walked paths on, then `/flow perf`. **See:** no hitch every
  few seconds or half minute; the map opens without a freeze; no row far above the rest.
- [ ] 66. **Pick up quests I'll grow into (0.35.821; off as it comes).** Tick it in the Flow menu,
  Quests. **See:** at most 5 quests a level past your limit offered, never elites or dungeons.
- [ ] 67. **Quest XP (0.35.820).** Point at a pick-up step. **See:** the XP the quest really pays.
- [ ] 68. **Holidays (0.35.793).** Only if an event ends while you play: its quests leave the route.
- [ ] 69. **Later steps fold (0.35.814), no flicker (0.35.857), bars don't overlap (0.35.901).** Run
  the mouse down Flow Router; have a custom route and a quicker way at once. **See:** steady
  rows; the two bars under the Flow Tracker one above the other.
- [ ] 70. **Recipes (0.35.894).** Flow Crafting Plan with a recipe you don't know. **See:** "Learn
  first: ..." ends with who teaches it, the price and the skill.
- [ ] 71. **Weightstone (0.35.887), Cultivation (0.35.747), click healing (0.35.748).** As they
  come up: the stone is suggested before a fight; the key offers Cultivation at a herb;
  `/flow clicks macros` makes best-rank macros.

## 11. The release itself

- [ ] 72. `powershell -ExecutionPolicy Bypass -File tools\lint.ps1`. **See:** 0 warnings.
- [ ] 73. `powershell -ExecutionPolicy Bypass -File tools\package.ps1`. **See:**
  `dist\Flow-<version>.zip` holding `Flow\` and `FlowPrices\`.
- [ ] 74. `powershell -ExecutionPolicy Bypass -File tools\curseforge-upload.ps1 -Since <the last release> -DryRun`.
  **See:** the changelog starts with the summary from [RELEASE-NOTES.md](RELEASE-NOTES.md) ("## Since <the last release>",
  its first line the link to the issue forms), then "Every version in this release", newest first (the oldest
  are cut past 30,000 characters, with a link to the rest).
- [ ] 75. **(the maintainer, on the site)** On CurseForge: paste [CURSEFORGE.md](CURSEFORGE.md) as the description
  and set the project's **Issues** link to `https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose`
  ([PUBLISHING.md](PUBLISHING.md), "The project page"; not set as of 2026-12-13). **See:** the page and the
  CurseForge app show an Issues button that opens the bug and idea forms, and the ticket link first.
- [ ] 76. Publish the release on GitHub (tag `v<version>`, the zip attached, the description the "Since <the last release>"
  section of [RELEASE-NOTES.md](RELEASE-NOTES.md)). **See:** the CurseForge Action goes green and the file appears
  on CurseForge with the same summary on top.
- [ ] 77. Open https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose signed out and signed in. **See:** two
  forms, "Something is wrong" and "I have an idea", and the links under them.
