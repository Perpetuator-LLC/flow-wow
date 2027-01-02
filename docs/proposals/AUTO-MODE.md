# Auto: Flow picks what's worth doing, and says why

Built 2026-12-27 (26.52.85) as "Focus", called Auto since 26.53.228, not checked in game yet. The aim is an autopilot through the whole
game with simple ways to take control. What's here first is step 1, the zones and quests. Dungeons (step 3) are
built since 26.53.314 and told at the end; professions (step 2) are a proposal, not built. The player, level 38: "I want Flow to just tell me what is the
optimal thing for me to go do", with low quests cleaned up, except those the dungeons, professions and class quests need
("it's because, you need this for this"), and a route that finishes a place before it leaves.

One tick, off by default, never switched on by itself: the Flow menu, the top row of Zones, **Auto: Flow plans your route**. The same switch is
**Auto** under Order and in the Flow Router.

## One of three

(26.53.228) "I'd almost want none selected and then just have this one option at the top." Three ways to go, one on at a time, each with its colour:

| | Who chooses the zones | What comes first |
|---|---|---|
| **Auto** (purple) | Flow, or the ones you tick while it's on | what gives the most XP at your level, one place finished before the next |
| **Shortest** (blue) | you, by your ticks | the nearest; quests 3 or more levels above you wait |
| **Custom route** (orange) | you | what you put first, in your order |

Most XP was an order of its own: Auto with the zones left to you. Two answers to "what's worth doing" were one too many, so it's gone as a choice.
Who had it goes by Shortest and is told once; Auto isn't switched on for them, since it takes the zones over. Shortest got the one part of it that keeps
you out of trouble, the quests too hard for now.

## What it decides

**The zone.** The most XP a minute at your level, the way there included (`FK.Weigh`, FocusPick.lua): quests to take there,
those in your log done there, half of what opens after another, finished ones to hand in there, and two quests' worth for each
something needs; over the travel (Flow's own costs) and 6 minutes a quest. Givers together, mobs together and group quests count
as they do for "suggested". The first zone needs five quests you can do now, while one has as many. A second zone is taken only
when the first has fewer than six to do now, and only on the same continent.

**The zone you're in first** (26.53.216). While it has something to do now, and five with what opens after another quest and the hand-ins, Flow leaves it only
for a zone worth 1.5 times as much (`FK.Stays`, `FK.GAIN`). Arathi Highlands at 585 XP a minute, 4 quests now and 11 after them, had lost to
Dustwallow Marsh at 684, twelve minutes away.

**Or your own zones** (26.53.216). "Why can't I just tell it, I want to do Arathi Highlands, I want to do Stranglethorn Vale ... and it can just guide me
through those." Tick them in the Flow menu, Zones: Flow works only through those, one at a time by the same rules (a second beside one with little, one of yours too).
`FK.Order`: the zone you're in, while it has something for you; the one being worked; then the lowest level, which is the middle level of the quests you can do
there now, and the most of them on a tie. None ticked: Flow picks.

- A click adds or removes one. Flow chooses once, when you've stopped ticking and the menu is closed; the zone being worked goes on when it's still yours.
- One tick at the top of the Zones menu says which of the two it is (26.53.310; two choices in 26.53.307): **Let Auto manage zones**. Ticked, the zones are dimmed and show no tick. A click on one ticks it and
  takes the top tick off. Ticked again, Auto finishes the zone it's on and the ticks are kept for the next time. Taken off with none ticked it asks for one; closed like that, it's ticked again.
  The same tick may stand over the Dungeons list later; that isn't built.
  Unticking the one being worked by hand moves on.
- A zone with nothing left for you, or only quests far below you (with Low-level quests ticked, those are done first), unticks itself: the Zones list's own "done for now" (`N.ZoneWork`, `N.SpentZones`), three
  gatherings and ten seconds in a row. Chat says it once, its row says it, and it's offered again when there's a quest to take there or you've gained a level.
- The ticks are Auto's own. The zones you ticked before aren't written while it's on, and count again when it's off.
- The zone it's on now has its own sign in the list; the ticks are yours.

It stays there until nothing you can do is left (three gatherings and ten seconds in a row), or a minute with quests to take and no
step for them. A level gained or a better zone never moves you. You can say "not this zone", or tick your own.

**Which quests.** `FK.Judge`, one rule a step:

| A quest | On the route |
|---|---|
| in the zone, or where you are, at your level | yes |
| needed for something (below), wherever it is | yes |
| finished, and something needed comes after it | yes |
| finished, elsewhere on this continent | when it's on the way |
| finished, across the sea | when you're next there |
| far below you, nothing needs it | no: safe to drop. With your Low-level quests tick (26.53.306): yes in the zone, or where you are |
| anything else in your log | no: parked, with the reason |
| new | only in the zone |

"Far below you" is no new number: a quest to pick up more than 4 levels under you (`N.LOW_QUEST_BELOW`), one in your log from 6 under,
where its XP goes down (`X.Share`, the same line as `PS.GREY` and `N.StepAtLevel`).

**Low-level quests ticked** (26.53.306). "I was expecting it to accept the low-level quest that he has, and it didn't. And I have it checked to do low-level
quests." Then one far below you is a quest like any other in the zone being worked and the area being finished: taken, done before the zone is left. The sums
a zone is chosen by still leave them out, and no trip is made for one. The quest log stays lean: nearly full, they wait before all others. One in your log for
another zone stays parked and safe to drop, unless you took it while the tick was on.

**Your other Route includes ticks.** Unticked, a kind is off the route in Auto as on any other. Ticked:

| Tick | In Auto |
|---|---|
| Current quests | by the table above |
| New quests | in the zone being worked; from elsewhere what something needs |
| Battlegrounds | the ones in your log wherever they are; new ones in the zone being worked |
| XP bonuses | wherever they are |
| Trainers | new spells after a level, and riding, are trips of their own; the others when they're close to your way |
| Repeatable hand-ins | in the zone being worked, when they're close to your way |
| Profession steps, the bank | when they're close to your way |
| Repair, selling | a trip of its own when it's urgent, otherwise when it's close to your way |
| Flight paths, the hearthstone | as on any route |
| Crossings | when something on the route is over there |

**What a quest is needed for.** `QP.Of` (Quests/Purpose.lua) walks forward through what can only be taken after it: a quest for your
class, a run you ticked, an XP bonus, a profession you have, or a quest at your level at most three further on. Flow Planner's "Level as
fast as I can", Flow Quest Log and "Why it's here" ask the same function.

**Leaving.** While there's a quest step you can do in the area you're in, every step elsewhere waits, crossings too (`FK.Split`). Only
these break it: a step you picked, full bags or broken gear, and what your level opened (your trainer, a mount). The area becomes the
zone you're in once you've been there 30 seconds and your next step is there; 5 minutes when that step is elsewhere, so a zone you only
cross on the way doesn't hold you.

Before this the route left because an unpicked zone's quests never held you, a crossing could let a zone's far steps go, and finished
hand-ins anywhere were full steps of the route. With Auto off all of that is as it was.

**Errands** (vendor, bank, repair, crafting) and hand-ins elsewhere are the planner's optional steps: worth 800 and 1,300 yards out of
the way. Errands that need each other are weighed as one. Urgent ones stay as they are. Auto adds no gathering.

## Beside Flow Planner, professions mode and your custom route

One leads at a time, the last you asked for. Ticking Auto stops professions mode and puts the custom route aside. (Flow Planner is the route itself since 26.53.132.)
Starting professions mode, or adding to your custom route, puts Auto aside; it goes on when that ends. The line under the
Flow Tracker says which leads and what waits. Nothing of yours is written by Auto: zones, runs, ticks and custom route count
again when it's off. (A zone ticked meanwhile is Auto's; until 26.53.216 it changed yours too, which would have left you with every zone you'd gone through.)

Without Questie's quest data Auto says so and leaves the route alone. An error in it, three times in twenty minutes, gives your own route and zones back
until a `/reload`, and says so.

## What it doesn't know

Terrain, how crowded a zone is, how long a quest really takes (6 minutes is a guess), or which quests need a group beyond the elites
counted. `/flow auto` and the diagnostics' "auto" section have every zone weighed with its numbers, what was kept for what, what was
parked and why, and each time it moved on: a bad pick can be read from a save.

## Step 2, proposed: "train this before you leave"

Not built. To be decided after step 1 has been played.

**What you'd see.** You finish a zone or are about to fly out of a town, and one step comes first: "Train Artisan First Aid before you leave (5 min)", with its reason
on the card. Nothing else about professions: no gathering trips, no crafting for points.

**What counts.** Only the next rank of a profession you have, when you can take it now and pay for it: at a trainer, or by the quest that gives it. Flow knows
this already: `CC.Way` is the one answer to what, from whom and whether you can, and the dot on Flow Top Bar (`ProfNear.lua`) asks it within 400 yards.

**What it needs**

- A moment: Auto's own "done here" (`FK.Done`), and the step that leaves a town (`Beside.lua` holds class and profession training you can do there by now, `TS.DETOUR` the
  ones the route passes). What's new is the zone's end: a trainer in the zone or town you're about to leave, within a few minutes of the way out.
- A limit: one detour, by Flow's own travel costs, 5 minutes to begin with, and never across a sea.
- A way to say no: "Not now" on the step, which the dot knows too. Then it stays away until the next rank.
- What's short: materials for the quests that give a rank (First Aid, Cooking) only when you have them. Else the card says what's missing and it isn't a step.

**To decide**

1. Every profession you have, or only those with an aim set ("Keep pace with my level")? Proposed: all you have but the ones you said "Not now" to.
2. Cooking and fishing while you level: leave them to professions mode? Proposed: yes.

## Step 3: dungeons, suggested and never started

Built in 26.53.314 (`Modules/Nav/AutoDungeons.lua`), not checked in game yet. Nothing here happens without your yes: a dungeon needs a group and about an hour.

**Who picks.** While Auto is on the Dungeons section of the Flow menu has the same tick at its top as Zones: **Let Auto manage dungeons**. Ticked, the rows are dimmed and the
one Auto has in mind is marked. A click on a dimmed row takes the tick off and puts that run on the route; Auto stays on. Your own ticks are kept either way. Until you've
said anything it's ticked when you have no dungeon ticked, and not ticked when you do. With Auto off everything about dungeons is as it was.

**Which.** One at a time: the run worth going to now (3 quests or more, 1.25 times your questing XP an hour, `D:Best`'s rule), else the best at your level, else the next one
you grow into, up to 4 levels above you. It's kept until it's done, refused or outgrown. While nothing has been taken for it, one that's worth going to now comes before it.

**Its quests.** Taken only where you are anyway: in the zone being worked, where you're finishing up, in a city you're in for something else. Never a trip for one. At most 5 in the
log, none while the log is nearly full, and those that open another of its quests first. Each says "(for Zul'Farrak)".

**Asking.** One line under the Flow Tracker: "Scarlet Monastery is worth doing now: 5 quests, about 1.4 times your questing XP.", with **Take me there** and **Not now**. Not in chat,
not in a fight or an instance, not in a group that's on something else. The gold key stays away while the line is up, and shows the same run otherwise. With the tracker hidden the key
is all there is.

**Yes** is the same as a click on the run anywhere (the key, the minimap's button, Flow Dungeon Map, its box in the menu). Every step of it comes first, what opens its quests and the way
there too. No zone is weighed meanwhile, so afterwards Auto goes on in the zone you left. It's over when you've been in and nothing of it is unfinished, ten minutes after you came out and your group
is gone (what's left stays in your log), when nothing is left to do for it, or when you outgrew it before going. "Skip" in Auto's menu ends it too.

**Not now** holds for that dungeon until two levels later, and no other dungeon is asked about before your next level. A right-click on its row takes it back.

**Left out.** Finding a group: Flow opens the game's group finder on your click and no more.

Step 2 is still to build.
