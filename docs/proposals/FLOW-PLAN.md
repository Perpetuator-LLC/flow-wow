# Flow Planner: the route you have, and where you change it

Rewritten 2026-12-31. "I click plan. What I would expect it to do is to show me all of the stuff that I already have in my
route. And then I can just adjust it ... it should be the same route I already have ... why do I have a different route? Like,
which one's optimal?" Until now the window worked out stops of its own from its ticks, in another order than the Flow Router's,
and none of it counted until "Start this plan". Two answers to one question. Now there is one route, and Flow Planner is the
window where you see all of it and change it. (What it was, and why it was built so, is under "Until 26.53.120" below.)

## What you see on opening

- **On the right, your route**: the Flow Router's steps (`N.plan`), in its order, none left out and none added. Steps that come
  after each other in one place are one **stop** (`PL.Stops`): "2. Desolace  hand in 2, pick up 3". A place the route comes back to
  is there twice. The stop you're on is marked, and its first step is the arrow's. A stop opens to its steps.
- **Under each stop, one line: why it comes here** (`PL.Why`): you put it first; something later needs it; it has to be done
  before a crossing; its zone is being finished first; or it's next on the shortest way. Why a step is on the route at
  all is the step's own card, as everywhere (`WhyHere.lua`).
- **Over the list, whose order it is**, in a few words: "Shortest path", "Your own order", "Custom route: only ...", "Auto: ...",
  "professions mode", "your party's shared route". And the way: "about 25 min of travel", by Flow's own costs, only when each leg is known.
- **Under it, what isn't on the route**: steps you skipped, with when they're back; steps that wait, with what for; the quests in
  your log for later, and those you could drop, each with Flow Quest Log's reason.
- **Opening it changes nothing**, and closing it neither. It's looked at while the window is open, when the route has changed; in a
  dungeon not at all.

## What each control does

| Control | What it does to the route |
|---|---|
| Up, down (a stop or a step), drag a stop | It goes there. From the top down to what you moved, the order is yours (`Picks.lua`, what the Flow Router's ^ writes); after that Flow's order goes on. What needs something first can't be put before it, and it says what. When to cross the sea is yours to say too: a boat moves like a stop. Full bags or broken gear near a vendor still come first. |
| Skip (a stop or a step) | The three ways "Skip this step" has: until cleared, for 30 minutes, for 2 levels. |
| Bring back | A skipped step is on the route again. |
| A tick on the left | The route's own choices, the same as in the Flow menu: which quests, which dungeon runs, which zones. A quest you find by name is on the route while it's ticked. |
| Undo | The last change made here, and the one before it. |
| Flow's order | Your own order goes. Ticks and skips stay. |

So there is no state "only what I ticked" beside "everything": the ticks are what the route is made of, and unticking takes off.

## What goes away

"Start this plan", Pause, Stop, Done and "Go on", the separate stops, "Only for this plan", "Clean up my quest log" (the tick for the
quests in your log) and "Level as fast as I can" (that's Auto, [AUTO-MODE.md](AUTO-MODE.md)). Nothing ticked is lost: ticks of a plan that was never started
aren't put on the route behind your back, they're offered in one line ("From your earlier plan: ..."). A plan that was running
becomes the same ticks on your route and an own order of the steps it had left; your own zones and runs stay ticked too.

## Which order is better? Measured on 2026-12-31

Four routes from saves, each order costed the same way (`FP.Cost`: running, flights, boats and zeppelins, travel spells), in
yards of running (420 yd a minute). "Shortest found" is a search over the same steps, with what must come first kept.

| Route | The route's order | Flow Planner's stops | Shortest found | The planner now, no zone rule | ... your zones first |
|---|---|---|---|---|---|
| Level 43 druid, 31 December, 13 steps | 26,941 | 27,610 | 26,259 | 26,990 | 28,461 |
| The same, if a zone weren't split by the crossing | - | 22,961 | 22,127 | 22,430 | 23,812 |
| Druid, 12 December, 27 steps (that version's order) | 43,026 | 24,320 | 22,658 | 25,863 | 30,489 |
| Warlock, level 1, 13 December, 25 steps, one zone | 8,408 | 7,537 | 6,267 | 8,799 | 8,799 |

- **The route's order is the one to show.** On the route of today it's within 3% of the shortest and shorter than the plan's.
- **"Your zones first" costs way on purpose** (5 to 18% here). It's the player's tick; the plan says so under the stop.
- **One real fault**: a crossing waits for the steps near you, but let go of each one more than 3,400 yd away by itself, so three
  pick-ups of Desolace were planned for after the crossing and five before it. About 11 minutes. Fixed in 26.53.138 (`C.Holds`).
- **For later, a proposal**: ordering by places first came out 6% and 14% shorter than the planner in the two older cases. It could be
  one more order the planner tries before it picks the shortest. That touches every route, so it isn't part of this.
- What this doesn't know: a step has one place in the export, and the replay leaves out the rules for levels, hubs and keeping the first step.

### Again after "one zone at a time" (26.53.126)

The quests started in the druid's log on 31 December that could be done, 37 steps in 11 zones on both continents, no new quests, replayed
outside the game with `FZ.Choose` picking each zone:

| Order | Yards of running | Crossings |
|---|---|---|
| One zone at a time, as `FinishZone.lua` chooses | 71,461 | 4 |
| The same, with what's on the way done on the way | 73,749 | 4 |
| By places, as the old plan's stops | 57,424 | 1 |
| Shortest found | 46,993 | 3 |

Finishing zone by zone is what the player asked for, and it costs way: about a quarter more than going by places here. The replay went to
Stranglethorn first although Kalimdor's quests were nearer, and back to Kalimdor last. It's a stand-in for the planner, on one log: no save made with that
version existed yet. Measure again on one before changing anything.

### Which zone next, and the sea as plain travel (26.53.154)

Measured again on two saves, each from four places (where the save stood, Grom'gol, Orgrimmar, the Undercity) with the hearthstone ready or not,
so 8 starts a case: 31 December with 41 steps in 11 zones, 12 December with 34 steps in 10 zones. Ways by `C.OnwardFn`'s costs in yards of running; a crossing costs
1,700 yards, its wait in it. Time counts two minutes of work a quest. Each cell: yards / crossings / mean minutes until a zone is done / zones done in the first hour.

| Which zone next | 31 December | 12 December |
|---|---|---|
| Most quests less the way, ticked zones first (until now) | 77,827 / 3.4 / 208 / 0.0 | 56,559 / 2.0 / 143 / 1.2 |
| The same, ticked and unticked alike | 66,271 / 3.0 / 186 / 0.0 | 56,559 / 2.0 / 143 / 1.2 |
| The nearest | 62,297 / 2.4 / 177 / 0.2 | 58,404 / 1.8 / 141 / 2.0 |
| The nearest, ticked first | 72,811 / 3.4 / 197 / 0.1 | 58,404 / 1.8 / 141 / 2.0 |
| One or two quests left first | 64,772 / 2.5 / 106 / 3.6 | 66,146 / 3.2 / 137 / 2.4 |
| Shortest trip over all zones (every order tried) | 56,234 / 1.6 / 145 / 1.8 | 57,850 / 1.8 / 142 / 1.4 |
| Soonest done, work by the steps' own ways | 70,596 / 4.0 / 102 / 4.1 | 61,243 / 2.9 / 127 / 3.0 |
| **Soonest done, two minutes a quest (taken)** | **59,942 / 2.9 / 100 / 3.8** | **58,178 / 1.8 / 141 / 2.0** |
| Zones done soonest on average (every order tried) | 65,122 / 3.8 / 98 / 3.8 | 57,854 / 2.6 / 125 / 3.1 |
| Shortest found with no zones at all | 50,585 to 57,156, 1 to 3 crossings | 44,373 to 53,470, 1 to 2 crossings |

- **The rule in one sentence: the zone you can be done with soonest, the way there plus two minutes for each quest of yours left in it.** It clears the zones with
  one or two left as it comes by them, without a rule of their own, and is within 7% of the shortest trip over all zones.
- **Your zone ticks don't put a started quest first any more**: that alone cost 11,000 yards on 31 December. They say whose new quests come on the route.
- **On 12 December it's 3% longer than before** (58,178 for 56,559), and clears two zones in the first hour instead of one.
- **Finishing zones at all still costs way**: 5% to 31% over the shortest found without them. That's the wish, as above.
- From where the save of 31 December stood, hearthstone ready: 54,221 yards for 73,793 before. That route had 4 steps, with the rest waiting over the sea.
- **Played through with the code itself** (each step done, the route made again, both saves, all 16 starts): nothing left over and no going back and forth, 60,770 yards and
  2.6 crossings on average; what came next wasn't what the route had just said 1.4 times in a whole trip, mostly two hand-ins at one place changing turns.
- **A third save, from 31 December in the evening** (43 steps, standing in Stranglethorn): played through the same way, 59,693 yards and 3 crossings. It was 80,764 until a quest's things
  came out of a bank on the side that needs them (`WW.Fetch`): its bank step stood after the steps beside where they're used, a second trip to the Hinterlands.
- **With the setting off** the same save takes 79,923 yards: the planner's own order goes back and forth between neighbouring zones. Worth a look of its own.
- What it doesn't know: levels, new quests, how long a kill takes, and the real waits. Measure again on a save made with this version.

## The versions

1. 26.53.121: the window shows the route on opening.
2. 26.53.124: moving, skipping, bringing back, Undo and Flow's order change the route.
3. 26.53.132: the ticks are the route's own; starting, pausing and stopping are gone; what was ticked is offered, what was running goes on.

Settled while building: a quest added by name joins a custom route too (a tick that did nothing there would be a second kind of tick), but not
"Only this quest", which is one quest by its own word. With a custom route on, its lines stand first on the left and can be taken out there.

# Until 26.53.120: say what you want to do, see it as a few stops, and the route follows

Written 2026-12-24, before the code. The player had 28 quests, 22 of them next done across the sea, and
wanted to tidy them up, start no new chains elsewhere, and run two dungeons. A guide written by hand (six
stops in order, what to do at each and why, and what to do with every other quest) was "great, how can we get
Flow to do this kind of thing and allow the user to state their intent clearly and easily". This is that.

## Words

- A **tick** is what you want: a dungeon's wing, a zone, a quest, "Clean up my quest log", "Level as fast as
  I can", and new quests "only for this plan" or "anything on the way".
- A **stop** is a place (a zone, a city, a dungeon) with a few things to do there. The same place may come twice.
- A **step** stays what it was: one thing the route has you do. A stop's steps are the route's own steps.

## How a plan is kept

`ns.db.plan`, per character, its own section: the ticks, whether it's on or paused, the stops as last worked
out (place, name, skipped or done), your order when you changed it, and which stop you're on.

**Nothing of yours is overwritten.** Your zones (`nav.zonesOn`), dungeon runs (`nav.dungeonRun`) and custom
route (`nav.focus`) are never written by a plan, so there is nothing to put back: not after a `/reload`, a
logout or an error. While a plan runs, the places that read those choices ask one function each
(`N.ZonesSel()`, `D.RunRec()`), which answer with the plan's. When it ends they answer with yours again.

**What you change by hand while a plan runs is yours to keep.** Ticking or unticking one zone or one run
changes your own choice, as always, and the plan's tick with it. A choice of many zones at once ("this
continent", "none") changes only your own, and says so. "Add to my custom route" adds the line, which waits
until the plan ends, and says so. A step you pick goes first until it's done, then the plan goes on.

## How stops are made

1. **What there is to do** comes from the steps Flow has already gathered, before anything is cut from them,
   each with its quest, its place and what it waits for; and, for a dungeon you ticked, from the run's own
   list (`D:Runs()`: quests to take first, hand-ins that open one, the entrance).
2. **What's in the plan**: a ticked run with everything it needs; the quests of a ticked zone; a ticked quest;
   with "Clean up", every finished quest and every quest you can do now; with "Level as fast as I can", those
   that are worth XP, and the zone Flow would suggest. A far place with one or two quests and nothing ticked
   there isn't worth the trip: those go under Later, saying so.
3. **By place**: the steps at one place are one stop. A step that waits for one elsewhere comes after it, so a
   place can come twice.
4. **The order** is the shortest trip by Flow's own costs (`ns.hearthWhere.CostFn`: running, flights, boats and
   zeppelins, travel spells), with two rules above it: what's needed first comes first (a hand-in that opens a
   dungeon's quest, a quest to take for it), and nothing is left on this side of the sea that would bring you back.
   Two orders are often about as long as each other. Then the one that gets you to the runs you ticked, and to most
   of your quests, sooner is taken (`PS.SOON`, `PS.RUN`). The hand-in of a quest you haven't done yet doesn't shape
   the trip: it joins a later stop there, or is a stop of its own when it's worth the way, or is named as "next time
   you're there".
5. **Every other quest** gets Flow Quest Log's own answer (`QR.Verdict`): Later or Could drop, with its reason.
   Dropping is the same button, which asks first. Flow never drops a quest.

What the game doesn't tell (a quest with no known place, whether you'd find a group) is said, not guessed.
All of it is worked out over several frames, and only when something changed: a quest, a tick, a level.

## Following it

The route is the first unfinished stop's steps, plus what a custom route also lets through: errands (repair,
bags, trainers), the crossing or flight there, a step you picked. It stays on that stop until its steps are
done, you skip it, or nothing of it can be done; the later stops are worked out again, the one you're on isn't
moved. A stop is called done only once its quests say so, or after several looks at a settled quest log, never
in the first seconds after a login.

- **Zones and "finish the selected zones first"**: the plan's zones count as the picked ones.
- **Custom route, professions mode**: a custom route waits. Professions mode is the last thing you asked for,
  so it goes in front, and the plan waits for it.
- **Dungeon runs**: the plan's runs count as picked while it runs; one you've finished is done, not unpicked.
- **Crossings**: the rules are as they were. As only one stop's steps are on the route, a crossing waits for
  that stop and nothing else.
- **Promises** (`RouteWatch`, `RouteSettle`, `LoginPromise`): starting, skipping, pausing and stopping are your
  own choices; a stop finishing is the step being done.
- **Auto accept** by the route takes only quests that are steps, so "only for this plan" holds by itself.
  "Accept everything" and quests you take by hand are untouched.

The core asks a new registry kind, `routeMode`, and never names Flow Planner (but for its section in the Flow menu).

As built (26.52.51):

- **Skip** and **Done** both go on to the next stop; what's left goes under Later with Put back. A skipped run or zone
  is planned again when it's ticked anew.
- **A dungeon with quests of yours left is never called done by Flow**: you may be on your way back in. Done is one click.
- **Nothing left to do that can be done** for 45 seconds: Flow goes on and says why. Not while you're still on the way there
  over the sea.
- **"Finish the selected zones first"** ("Finish each zone before leaving it" since 26.53.154) and the city rules read the plan's zones as if they were yours.
- **The errands** go by the custom route's own ticks, not a third set.

As built (26.52.52):

- **Your own order** is kept as places, not as numbers, so it survives stops coming and going. What's needed first can't be put
  after what needs it; to go to the dungeon without its quest, skip the stop that opens it. A stop you placed isn't left out for being far.
- **A stop put first while the plan runs** is where you go now. That's your choice, so it's no broken promise.
- **Search** reads names only when you type. A quest that can't be taken now is shown with the reason and no tick.
- **A tick that no longer fits** is said, never unticked by Flow.

## The versions

1. The logic and the window: ticks, stops with their reasons, Later and Could drop. The route isn't changed.
2. The route follows it: Start, skip, done, pause, stop; the lines in the Flow Tracker and the Flow Router.
3. Dragging (a shared list part) and buttons that do the same, search, and the quiet line when a tick no longer fits.
