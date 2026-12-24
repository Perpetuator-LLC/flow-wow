# Flow Plan: say what you want to do, see it as a few stops, and the route follows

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

The core asks a new registry kind, `routeMode`, and never names Flow Plan (but for its section in the Flow menu).

As built (26.52.51):

- **Skip** and **Done** both go on to the next stop; what's left goes under Later with Put back. A skipped run or zone
  is planned again when it's ticked anew.
- **A dungeon with quests of yours left is never called done by Flow**: you may be on your way back in. Done is one click.
- **Nothing left to do that can be done** for 45 seconds: Flow goes on and says why. Not while you're still on the way there
  over the sea.
- **"Finish the selected zones first"** and the city rules read the plan's zones as if they were yours.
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
