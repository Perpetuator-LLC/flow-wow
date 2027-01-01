# Focus: Flow picks what's worth doing, and says why

Built 2026-12-27 (26.52.85), not checked in game yet. The player, level 38: "I want Flow to just tell me what is the
optimal thing for me to go do", with low quests cleaned up, except those the dungeons, professions and class quests need
("it's because, you need this for this"), and a route that finishes a place before it leaves.

One tick, off by default: the Flow menu, Order, **Focus: Flow picks what's worth doing**.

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
- "Let Flow pick the zone" unticks them all and finishes the zone it's on. Unticking the one being worked by hand moves on.
- A zone with nothing left for you, or only quests far below you, unticks itself: the Zones list's own "done for now" (`N.ZoneWork`, `N.SpentZones`), three
  gatherings and ten seconds in a row. Chat says it once, its row says it, and it's offered again when there's a quest to take there or you've gained a level.
- The ticks are Focus's own. The zones you ticked before aren't written while it's on, and count again when it's off.
- The list's top line says who chooses and which zone is on now; that zone has its own sign, the ticks are yours.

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
| far below you, nothing needs it | no: safe to drop |
| anything else in your log | no: parked, with the reason |
| new | only in the zone |

"Far below you" is no new number: a quest to pick up more than 4 levels under you (`N.LOW_QUEST_BELOW`), one in your log from 6 under,
where its XP goes down (`X.Share`, the same line as `PS.GREY` and `N.StepAtLevel`).

**What a quest is needed for.** `QP.Of` (Quests/Purpose.lua) walks forward through what can only be taken after it: a quest for your
class, a run you ticked, an XP bonus, a profession you have, or a quest at your level at most three further on. Flow Plan's "Level as
fast as I can", Flow Quest Log and "Why it's here" ask the same function.

**Leaving.** While there's a quest step you can do in the area you're in, every step elsewhere waits, crossings too (`FK.Split`). Only
these break it: a step you picked, full bags or broken gear, and what your level opened (your trainer, a mount). The area becomes the
zone you're in once you've been there 30 seconds and your next step is there; 5 minutes when that step is elsewhere, so a zone you only
cross on the way doesn't hold you.

Before this the route left because an unpicked zone's quests never held you, a crossing could let a zone's far steps go, and finished
hand-ins anywhere were full steps of the route. With Focus off all of that is as it was.

**Errands** (vendor, bank, repair, crafting) and hand-ins elsewhere are the planner's optional steps: worth 800 and 1,300 yards out of
the way. Errands that need each other are weighed as one. Urgent ones stay as they are. Focus adds no gathering.

## Beside Flow Plan, professions mode and your custom route

One leads at a time, the last you asked for. Ticking Focus stops professions mode, pauses Flow Plan and puts the custom route aside.
Starting a plan or professions mode, or adding to your custom route, puts Focus aside; it goes on when that ends. The line under the
Flow Tracker says which leads and what waits. Nothing of yours is written by Focus: zones, runs, ticks and custom route count
again when it's off. (A zone ticked meanwhile is Focus's; until 26.53.216 it changed yours too, which would have left you with every zone you'd gone through.)

Without Questie's quest data Focus says so and leaves the route alone.

## What it doesn't know

Terrain, how crowded a zone is, how long a quest really takes (6 minutes is a guess), or which quests need a group beyond the elites
counted. `/flow focusmode` and the diagnostics' "focus" section have every zone weighed with its numbers, what was kept for what, what was
parked and why, and each time it moved on: a bad pick can be read from a save.
