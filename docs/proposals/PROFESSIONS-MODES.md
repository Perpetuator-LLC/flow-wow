# Professions in one place, with modes (proposal)

Written 2026-12-20, against 26.51.24. **Decided by the maintainer on 2026-12-23; the first part is built
(26.52.3).** Where the rest of this page says otherwise, the next section wins.

## Decided (2026-12-23)

Two separate things, not four modes of one:

- **Professions on your usual route:** today's options stay as they are (Profession steps on or off; on the
  minimap only, the route, a needle, a small arrow, an echo). They fit professions in beside your quests.
- **Professions mode:** a takeover. The whole route is a professions plan: no quests, no class trainer, no
  dungeon run. "Get my Fishing up right now: where is the closest?"

| Question (§8) | Decided |
|---|---|
| One pick, or several? | **Tick which ones**, with "All my professions" on top. |
| Quests while it's on | None. |
| How far | It stays on **until you stop it**, and goes to 300. When a profession can't go higher (a cap that needs a character level), Flow says so plainly: in chat once, and on the bar. |
| The ways profession steps show | They stay, as part of the usual route. |
| Per character or shared | **Per character**: characters have different professions. |
| Training | Part of it. The Trainers tick also has profession training now, on the usual route. |
| Buying | A tick, **Buy what it needs**. |
| The custom route | The mode **isn't** a custom route: the route itself is the professions plan, in violet, and says so. A custom route waits untouched and is back when you stop. |
| Dangerous zones | Go where the profession needs, whatever your level, and say **(High Level Area)**. Only a real block (a cap until level N) holds it back. |

Built in 26.52.3: the mode, its menu section, Fishing's nearest water, training, the cap notice. Still to do,
from the phases in §7: one training step for a whole city (2), points per hour and where to skin (3), pairs
planned together (4).

---

What the maintainer asked for, in short:

- Professions get their own section in the Flow menu, right after **Route**, beside Quests, Dungeons,
  Zones, Steps and Windows. The ways profession steps show (on the minimap only, a faint needle, a small
  arrow, an echo of the main arrow) move under it.
- A player chooses a **mode**: plan all my professions into the route; focus on one now ("I just want
  to go level Fishing", whatever my level) by the fastest path from where I stand; only tell me when
  I'm near one; or off.
- Gathering and crafting that go together are levelled together: pick herbs here, make potions there.
- The route tells you when you can train: "go to Thunder Bluff and learn Journeyman Cooking".
- Today the pieces are scattered; bring them together.

---

## 1. How professions work today, and where each piece lives

### What decides whether profession steps exist at all

| Piece | Where | Saved as | What it does |
|---|---|---|---|
| The **Profession steps** route kind | `Modules/Nav/Goals.lua` (`routeKind` `professions`, order 50, off by default since 0.35.586) | `ns.db.nav.kinds.professions` (and its older name `ns.db.nav.professions`), **shared by every character** | Claims every step from the skill plan (`skillplan`), the auction buys (`craftbuy`) and the profession errands. Unticked, `SP:Targets()` returns nothing and the errands plan no trainers: **no profession steps at all**, not even tier training. |
| How they show | `N.PROF_WAYS`, `N.ProfMode`, `N.ProfShow`, `N:SetProfShow` (`Modules/Nav/Nav.lua`) | `ns.db.nav.profArrow`, `profMinimap`, `profArrowSide`, `profArrowEcho` (four booleans for one choice of five) | On the minimap only, on the route (main arrow), a faint needle under the main arrow, a small arrow of their own, an echo of the main arrow. All but "on the route" give profession steps a route of their own beside the main one. |
| Which professions you take | Flow Professions (`Modules/Professions.lua`) | `ns.db.prof.plan` (per character), else the class's suggestion | `ns:ProfessionPlan()`. The reminder card (`ns.db.prof.remind`) now and then says "Train the next Cooking tier". |
| What to do with each one | `Modules/Crafting/ProfChoice.lua` (0.35.1025) | `ns.db.prof.choice[prof]`: `asgo` / `fast` / `notnow` (per character) | Level it as I go (gather, never buy), Level it fast (buy at the auction house, aim for 300), Not now (sell its materials, no steps). `ns:ActiveProfessionPlan()` leaves out "Not now". Choosing Fast also ticks the Profession steps kind. |
| How far to take a craft | `Modules/Crafting/CraftAim.lua` (0.35.720), the goal box on the profession window | `ns.db.crafting.aim[prof]`: `pace` / `carry` / `cap` (per character) | Keep pace with my level, use what I carry (default), push to the cap. |
| The target skill | `SP.Pace` (`Modules/Crafting/SkillPlan.lua`) | none | Your level's skill (75 by 10, 300 by 60), 300 on Fast. (Fishing had a `pace` table of its own until 26.53.206; its first aim goes by the zone's water, `FishZone.lua`.) A craft plan starts when you're 10 behind. |

### What makes the steps

- `Modules/Crafting/SkillPlan.lua` (2,378 lines, navGoal `skillplan`): for each profession behind its
  target it plans gather, smelt, craft, learn and buy steps, from your bags, bank and what the guides say
  (`profGuide`, `itemSource` in `Guides.lua` and `GuidesCrafting.lua`). Gathering goes to the zone you're
  in, or the zone your route goes to next (`SP.ZoneNeed`, `SP.AheadMap`). It never sends you to another
  zone **for** a profession.
- Fishing is a "gather" guide with `spots = true`: its spots come from the `skillSpots` registry
  (`Modules/Nav/Places.lua`), which has **one** fishing spot in the whole game (Elwynn's lake, by Lee
  Brown). The per-zone fishing skill is known (`Modules/Nav/MapZoneLevels.lua`, "Fishing 130 (205)") and
  what each zone's water gives (`MapZoneFish.lua`), but only for the world map's zone card, not the plan.
- Tier training (`SP.Tier`, `SP.TierGoal`, `TR.ReadTier`, `ns.db.prof.tierSeen`): Journeyman, Expert,
  Artisan from the trainer, a book (Expert Cooking, First Aid, Fishing) or a quest (Artisan secondaries),
  with the price the trainer named. The errands provider in `Goals.lua` puts it on the route as
  `train:<prof>`.
- Recipes at the trainer: `learn:<prof>:<recipe>` (a recipe the plan uses: the **training** kind),
  `learnheld:<prof>` (recipes you hold materials for, with their prices) and `trainerlist:<prof>` ("see
  what you can learn"), both from `HeldMats.lua` and `RecipeSources.lua` (the **professions** kind).
- Near you, whatever the route: `Modules/Crafting/Nearby.lua` draws herb and ore clouds on the minimap
  ("Profession nodes near you", on by default) and the Flow Tracker names them ("Nearby herbs and ore
  above your top step"). `GatherSpots.lua` remembers every node you gathered.
- The XP-bonus cooking (`Modules/Nav/XpBonuses.lua`, routeKind `xpBonuses`, `xpbonus:` steps) is about XP,
  not skill: a Well Fed food cooked or bought.

### Where a player changes it

| Where | What's there |
|---|---|
| The Flow menu (arrow, Flow Tracker, a step on the map, the Flow Router's Route button: all one builder, `Menu:RouteItemsRaw`) | Under **Route**: the "Profession steps" tick and the five ways under it (`Menu.KindItems`); "Trainers: class, weapon skills, riding, recipes" (the training kind). |
| The profession arrow's right-click (`N.ProfMenuItems`) | The same five ways and "Off", then each profession's choice (`PC.RouteMenuItems`), then the small arrow's Docked / Free and its name. |
| Flow Settings | "Faint profession arrow" and "Profession arrow beside the main one" (On your screen / Finding your way: the same choice as the menu, a third time), "Profession reminders", "Flow key does fishing and gathering steps", "Offer Find Herbs / Find Minerals on your Flow key", "Fishing on the self button", "Keep materials for Skinning and Herbalism extras", "Nearby herbs and ore above your top step", "Profession nodes near you", "Recipes that use it". |
| Flow Professions | Which professions you take, and each one's choice. |
| The profession window | The goal box with the aim (CraftAim), "Make N", Flow Batch's tab. |
| Flow Crafting Plan | Each craft's steps against what you hold. |
| Commands | `/flow professions`, `/flow prof remind`, `/flow profchoice`, `/flow held`, `/flow gather for <craft>`, `/flow nav profarrow`. |

### What's scattered or doubled

1. **One choice saved four ways, shown in three places.** The way profession steps show is four
   booleans, set from the Flow menu, the profession arrow's menu and two Flow Settings ticks. Each has had
   its own bug (0.35.632, 0.35.635: "it unchecks profession"; the settings ticks drew no arrow).
2. **"Off" isn't off.** The Profession steps kind unticked hides the steps, but the herb and ore clouds
   and the Tracker's "Nearby" line are separate settings, so most players (unticked since 0.35.586) live in
   a mode that's really "only tell me when I'm near", without it being called that.
3. **Training rides on the wrong tick.** Learning Journeyman Cooking is a *profession* step, so with
   profession steps off (the default) the route never says it. Learning a recipe the plan needs is a
   *training* step and does show. That's why nothing told the maintainer to go to Thunder Bluff: only the
   reminder card, now and then, and a line in Flow Improvements.
4. **Three knobs for "how hard":** `SP.Pace` (your level), CraftAim (pace / carry / cap) and ProfChoice's
   Fast (300 and buy). A player can't tell which wins.
5. **No mode is per character.** The kind and the way are shared by the account, so a character
   levelling Fishing turns profession steps on for every alt too.
6. **Nothing sends you somewhere for a profession.** The plan uses the zone you're in or the next one on
   your route. "I went to fish and I can't do it in the area I'm in" has no answer today.

---

## 2. The modes, as a player chooses them

Four modes, one at a time, **per character**:

| Mode | What the player sees |
|---|---|
| **Plan them into my route** | Every profession you take is levelled as you go: trainers, gathering on the way, crafting where there's a station, buying (on "Buy what it needs"). Optimised with your quests, as profession steps are when ticked today. Shown the way you pick (below). |
| **Focus on one now: Fishing** | The route is that profession (or pair) until it reaches the target: the fastest path from where you stand, whatever your level. Your quests wait. Training, tools, the water or zone to go to, the materials, the station. When it's done, Flow says so and goes back to the mode you had. |
| **Only tell me when I'm near** | Nothing planned. When you're close to something useful (herbs or ore that raise your skill, water you can fish, a trainer in the town you're in who can teach you something, a forge when you hold bars to make), the minimap and the Flow Tracker say so. You decide. |
| **Off** | Nothing: no steps, no clouds, no Tracker line. |

**Decision: one mode with a focus pick, not a mode per profession.** The reasons:

- The player thinks about *what am I doing right now*, not nine separate switches. "I just want to
  focus on Fishing right now, and don't tell me to go do my professions" is one sentence about the whole
  set: Fishing is the route, the others step back.
- A mode per profession gives combinations that make no sense (two professions both "Focus"; "Focus" on
  one and "Off" on its partner).
- The per-profession choice already exists for what really is per profession: **Not now** (leave this
  one alone), and gather or buy. It stays (renamed, §7), and every mode respects it.
- While focusing, the other professions are "Only tell me when I'm near": you still see the Peacebloom
  you walk past, nothing more.

**Focus's target.** It goes as far as you can go from here, by default to your **next cap** and
including the training that raises it: Fishing 87 aims for 150 ("Expert Fishing next: a book"). A
fly-out lets you choose "As far as I can (300)", which carries on through each tier. Reaching the
target ends the focus with one line in chat ("Fishing 150: done. Back to your route.") and puts the
previous mode back.

**Your level doesn't matter, but danger does.** A level 20 sent to fish in Stranglethorn for Fishing 150
is told so: the zone's level beside it, and a place at or under your level preferred when the time is
close (§6).

---

## 3. Paired professions levelled together

A pair is a gathering profession and a craft that uses what it gathers. Flow already knows the pairs
(`PC.GATHER_FOR`, `PC.CRAFTS_FOR` in ProfChoice.lua) and already plans a craft's materials from gathering
when you have the gathering profession (`SP.Farmable`). What's missing is planning **both skills at
once**: picking where to gather by what raises *both*, and making as soon as the materials are in hand.

| Pair | Gather | Then make |
|---|---|---|
| Herbalism + Alchemy | herbs your skill can pick that the next potions take | at any place (no station), between herbs |
| Mining + Blacksmithing | ore, then smelt (a forge) | at an anvil, in a town on the way |
| Mining + Engineering | ore, smelt | anywhere (an Arclight Spanner in your bags), a vendor's parts |
| Skinning + Leatherworking | hides from beasts at your skill | anywhere; salt and thread from a vendor |
| Fishing + Cooking | fish your skill can catch here | at a campfire (you can light one) or a town's fire |
| Cloth + First Aid, Tailoring | linen, wool, silk from humanoids at your level (no profession gathers it) | bandages anywhere; tailoring at none |

**How one plan reads** (an illustration: Herbalism 40 and Alchemy 35, a Horde druid in Mulgore at level 12; the recipe
numbers are Flow's own guide, `GuidesCrafting.lua`, not yet the game's word):

1. Alchemy trainer, Thunder Bluff: learn Lesser Healing Potion at 55 (it's coming up). Buy 20 Empty Vials.
2. Pick Peacebloom and Silverleaf on the way out of Thunder Bluff: 20 of each (Herbalism 40 -> 55).
3. Make 20 Minor Healing Potion right there (Alchemy 35 -> 55: it goes yellow at 55).
4. The Barrens, by the Crossroads: pick Briarthorn (needs 70; you'll have it after Mageroyal), Earthroot
   and Mageroyal (Herbalism 55 -> 85).
5. Make 12 Lesser Healing Potion from the Minor ones and the Briarthorn (Alchemy 55 -> 70)...

The rule: **gather until you hold enough for the next craft's skill-ups, make them, carry on.** Making
right away keeps bags free and shows progress in both skills. A craft that needs a station waits for the
next town on the way, not a detour.

A pair is offered in the Focus fly-out only when you have both (or have one and plan the other), and a
pair can be focused like one profession: "Focus on Herbalism + Alchemy".

---

## 4. The menu

A **Professions** section right after Route in every Flow menu. All of them are built by one function
(`Menu:RouteItemsRaw`), so adding it there puts it everywhere: the arrow, the Flow Tracker, a step on the
map, the Flow Router, the dungeon and zone menus. As every section, it folds into one row with a fly-out
(`Menu.Fold`). The profession rows leave the Route section (no entry in two places).

The exact text:

```
Professions
  ( ) Plan them into my route
  ( ) Focus on one now                                  >
  ( ) Only tell me when I'm near
  ( ) Off
  -------------------------------------------------------
  Show planned profession steps                         (grey caption)
  ( ) With my other steps, on the main arrow
  ( ) A faint needle under the main arrow
  ( ) A small arrow of their own
  ( ) Echo of the main arrow (not checked in game yet)
  ( ) On the minimap only
  -------------------------------------------------------
  Each profession                                       >
  Flow Professions...
```

While a focus is on, the first row says so and gives the way out:

```
Professions
  Focusing on Fishing: 87 -> 150 (Expert is a book)
  Stop focusing (back to Plan them into my route)            (in red)
  ( ) Plan them into my route
  (*) Focus on one now: Fishing                         >
  ...
```

The **Focus on one now** fly-out:

```
Focus on one now
  Fishing        87 of 150     Expert next: a book
  Cooking       130 of 150     Expert next: a book
  First Aid     140 of 150     Expert next: a book
  Skinning       98 of 150
  Herbalism + Alchemy (together)   40 + 35 of 75
  -------------------------------------------------------
  How far                                               (grey caption)
  (*) To my next cap
  ( ) As far as I can (300)
  -------------------------------------------------------
  [ ] Quests on the way stay on my route
```

The **Each profession** fly-out is today's choice per profession (ProfChoice), under its new names:

```
Each profession
  Fishing:        (*) Gather as I go   ( ) Buy what it needs   ( ) Not now
  ...
```

Notes on the rows:

- The display ways apply to **Plan them into my route** (and to the hint of "Only tell me when I'm
  near": a small arrow appears only while something is near). In Focus the profession *is* the route, on
  the main arrow, so the ways are greyed with "(you're focusing: it's your route)".
- **On the minimap only** stays a display way, not a mode: profession steps are still planned and the
  minimap points to the next one, however far. "Only tell me when I'm near" plans nothing and says only
  what's close. If the maintainer feels those two are the same thing, drop the display way (§8).
- The profession arrow's own right-click keeps its arrow options (Docked or Free, its name above or
  under) and points to the section for the rest; it no longer repeats the ways.
- The two Flow Settings ticks for the arrow ("Faint profession arrow", "Profession arrow beside the main
  one") become one choice under the **Professions and Crafting** subject (§7).

---

## 5. "Train now"

**What the player should see**, whenever they can train and the mode isn't Off:

> Thunder Bluff: learn Journeyman Cooking (5s) and 3 new recipes (1s 20c, as the trainer priced them)
> Also here: Expert First Aid (its book, from a vendor here), your class trainer (2 spells)

One step per city visit, at the first trainer the route reaches there, naming everything to learn in
that city, with the total price so the route waits until you can pay (as `goal.cost` does already).
In "Only tell me when I'm near" it's a hint when you're in the city; in Plan and Focus it's a step.

**What exists:** the tier, its level, skill and price from the trainer (`SP.Tier`, `SP.TierCost`,
`tierSeen`); books and quests for the secondaries; the trainer's recipe list with prices
(`RecipeSources.lua`); which recipes you'd learn (`HeldMats.lua`); trainers by profession
(`ns.places:TrainersFor`); the reminder card's "what to train next" (`P.NextSteps`).

**What's missing:**

1. **The tick.** Tier steps belong to the Profession steps kind, off by default, so they're never on the
   route. Move `train:<prof>` (and `learnheld:`, `trainerlist:`) to the **training** kind, which is on
   by default, renamed "Trainers: class, weapon skills, riding, professions". Small, and on its own it
   fixes "it needs to tell me to go to Thunder Bluff".
2. **One visit, not five steps.** Today `train:Cooking`, `learn:Cooking:<recipe>`, `learnheld:Cooking`,
   `trainerlist:First Aid` and the class trainer are separate steps with separate texts. A small
   combiner groups the training steps in one city into one step's words (each trainer stays a place the
   arrow goes to, in order).
3. **Which city.** `P.NearestTrainer` is a straight line on your continent. It should be the travel
   planner's time (`T.Way`: walk, flight, hearth, ride), so a player in Orgrimmar with a Thunder Bluff
   hearth is sent the quicker way.
4. **New recipes as your skill rises.** A trainer's list read once has every recipe with its skill; once
   your skill passes one worth learning, that's training too, without reading the list again.
5. **Before the list is read:** "Cooking trainer: see what you can learn" stays the honest step.

---

## 6. The fastest-path planner for a focus profession

### What Flow has

| Data | Where | Good for |
|---|---|---|
| Recipe paths: learn, yellow, green, grey, materials, station | `profGuide` (`Guides.lua`, `GuidesCrafting.lua`), corrected by your window (`Recipes.lua`), the account's book and the shared one | which craft gives points at your skill, and what it takes |
| Where materials come from | `itemSource` (gather node and skill, smelting, mob drops, vendor) | gather, smelt, buy or farm |
| Herb and ore nodes, by skill, and where they can grow | `gatherNode` + Questie objects; `GatherSpots.lua` (where you gathered) | where to gather at your skill |
| Fishing skill a zone needs, and what its water gives | `MapZoneLevels.lua` (`ZL.ZONES[id][4]`, `[5]`), `MapZoneFish.lua` | which zones you can fish without fish getting away |
| Tier rules, prices, books, quests | `SP.Tier`, `tierSeen`, `TIER_BOOK`, `TIER_QUEST` | when to train and where |
| Prices | vendor prices seen (`ns.db.prices`), the auction house (`AH.LatestPrices`) | buy against gather |
| Your stock | `SP.Stock` (bags, bank, bars from ore) | what you need still |
| Travel | `T.Way` (walk, flight, hearth, ride, crossings), `Legs.lua` (trips timed) | how long to get there |

### What Flow lacks

1. **Where the water is.** One fishing spot in the game. The zone is known, the shore isn't.
2. **Points per hour.** Flow guesses one catch per skill point (`CATCH_PER_POINT`). Nothing says how
   many herbs a zone gives an hour, how many beasts to skin, how long a craft takes (Flow Batch's bar
   knows the last one).
3. **Skinnable beasts by level.** Skinning's skill follows the beast's level (level x 5), and Questie
   knows mobs and their levels, but whether a mob can be skinned isn't in Flow's data.
4. **Cloth by mob.** Which humanoids drop which cloth (for First Aid and Tailoring): `DropLog.lua` only
   recorded quest items; since 26.52.90 it counts all loot of the corpses you loot alone.

### How the plan is made

The planner chooses, again and again, **the activity that gives the most points per minute, counting the
trip there**, until the next point where something better opens up (a new zone you can fish, a new
recipe at the trainer, a recipe going green):

1. **List what you could do now**, per profession, from a registry (`profActivity`, §7), so every
   profession plugs in the same way:
   - Fishing: each zone whose water your skill can fish (with your lure), at its nearest known spot.
   - Herbalism, Mining: each zone with nodes your skill can gather and that still raise it.
   - Skinning: each zone with beasts whose level gives you points.
   - A craft: each recipe that still gives points, where you can make it, with its materials gathered,
     bought or held.
2. **Price each one**: the trip (`T.Way`'s minutes), the work (points per hour: a starting guess per
   profession, replaced by what Flow measures, below), and gold (training, materials bought).
3. **Pick the best and plan it to its end point**, then pick again from there. A few rounds ahead are
   enough; the route recomputes as you go, as it does now.
4. **Hand the steps to the route** as today's skill plan does, with the focus as a route objective that
   keeps only these steps (the `routeObjective` registry's `keep`, which the code's own comment in
   `XpValue.lua` foresaw: "fishing only", "first to 300 Mining").

**Fishing first, because it's simple.** Any catch can raise Fishing; the zone only decides whether fish
get away. So the fastest Fishing is "the nearest water whose zone your skill (with a lure) can fish",
and the Expert book bought and read at 125 on the way (Fishing's Expert is a book, not a trainer). Where the water is:

- **Learned:** each fish you catch, Flow keeps where you stood (as `GatherSpots` does for herbs), for
  every character, and shared with the other places through `tools/share-places.ps1`.
- **Seeded:** fishing trainers and fishing supply vendors mostly stand by water. Their places are known
  (`ns.places`), so they're the first spots in each town.
- **Zone only, said plainly:** "Fish in Durotar: any water there (Flow doesn't know a spot here yet)",
  with the area drawn on the map, until a spot is learned.

**Measure, don't guess.** Each skill point gained is logged with what did it (a catch, a node, a craft,
a skin), the skill and the time, so points per hour by profession and skill band come from play, and
the diagnostics show them. Until then the starting guesses are marked as guesses in the step's details.

---

## 7. What changes in the code

### Registries (extend by registering)

| Registry | New or extended | What it holds |
|---|---|---|
| `profMode` | new | `plan`, `focus`, `near`, `off`: `{ order, label, tip, steps = fn(goal, focus) -> keep?, hints = bool }`. The menu, Flow Professions and `/flow prof mode` list them. A fifth (say "Only at trainers") is one registration. |
| `profWay` | new, from `N.PROF_WAYS` | the five display ways, each `{ order, text, tip, arrow = "main" / "needle" / "beside" / "echo" / "minimap" }`. The contributor's echo becomes a registration, as it should have been. |
| `profPair` | new, from `PC.GATHER_FOR` / `PC.CRAFTS_FOR` | `{ gather, craft, station, note }`: the pairs in §3. ProfChoice reads them too. |
| `profActivity` | new | per profession, `list(prof, skill, here) -> { { where, from, to, perHour, trip, gold, steps } }`: Fishing by zone, gathering by zone, skinning by beasts, crafting by recipe. The focus planner only ranks what's registered. |
| `routeObjective` | extended (one registration) | `profFocus`: `keep` the focus's steps and the errands they need (repair, sell, bank, flights); quests only when "Quests on the way" is ticked. |
| `routeKind` `training` | extended | claims `train:<prof>`, `learnheld:` and `trainerlist:` too (§5). |
| Menu | one line | `section("Professions", safe(ns.profModes.MenuItems))` after Route in `Menu:RouteItemsRaw`, and "Professions" in `Menu.SECTIONS`. |

The new code goes in its own files: `Modules/Crafting/ProfModes.lua` (`ns.profModes`: modes, focus,
menu items), `Modules/Crafting/ProfFocus.lua` (the planner), `Modules/Crafting/FishSpots.lua` (water
learned and seeded), each listed in `Flow.toc`, each with its tests.

### Saved data: moved, merged, migrated

| Today | Becomes | Migration (once, kept readable until saved, as `PC.Migrate` does) |
|---|---|---|
| `nav.kinds.professions` (shared) + `nav.profMinimap` | `prof.mode` (**per character**): `plan` / `focus` / `near` / `off` | ticked -> `plan`; unticked with "Profession nodes near you" on -> `near` (what they see today); unticked with it off -> `off` |
| `nav.profArrow`, `profArrowSide`, `profArrowEcho`, `profMinimap` (four booleans) | `nav.profWay` (shared: a look, not a choice for one character): `main` / `needle` / `beside` / `echo` / `minimap` | today's `N.ProfMode()` answer, read once |
| (none) | `prof.focus = { profs, target, previousMode, since }` (per character) | none |
| `prof.choice`: `asgo` / `fast` / `notnow` | the same keys, new words: **Gather as I go**, **Buy what it needs**, **Not now** | none (words only). Choosing "Buy what it needs" no longer ticks profession steps on by itself: it asks the mode. |
| CraftAim `pace` / `carry` / `cap` | unchanged for now; a focus overrides it for the focused craft (its target is the focus's) | none |
| Flow Settings: "Faint profession arrow", "Profession arrow beside the main one" | one choice, "Show planned profession steps", subject **Professions and Crafting** | reads `nav.profWay` |

`N.ProfMode`, `N.ProfShow`, `N:SetProfShow` keep their names and read the new keys, so the arrow,
minimap and map code (`MapOverlay.lua`, `MinimapPin.lua`, `RouteTracker.lua`) don't change.

### Phases

| Phase | What | Size |
|---|---|---|
| **1. The section, the modes, Focus on Fishing, and training on the route** | The Professions section with the four modes and the five ways under it (rows moved out of Route); `prof.mode` and `nav.profWay` with their migration; Focus as a route objective for **one** profession, with Fishing's own activity: pole, lure, the tier (book at 150, quest at 225), the nearest zone your skill can fish by travel time, water spots seeded from fishing trainers and vendors and learned from your catches; "Focusing on Fishing: 87 -> 150" in the Flow Tracker; done at the target. Tier training moved to the training kind. Self-tests and click tests for every row. | medium: about 3 new files and small edits to Goals.lua and Menu.lua |
| 2. "Train now" as one visit | The combiner (one step per city, everything to learn there, the total price); the city by travel time; new recipes from a list read before. | small to medium |
| 3. Focus for every profession | `profActivity` for Herbalism, Mining, Skinning and each craft; the planner ranking them; the points-per-hour log and its diagnostics section. | large |
| 4. Pairs | `profPair`; focusing a pair; gather-then-make in one plan; the Focus fly-out's pairs. | medium |
| 5. One place in the windows | Flow Professions gets the mode at its top and a "Focus" button on each row; the profession arrow's menu trimmed to its arrow options; the Flow Settings rows merged; docs (ARCHITECTURE, FEATURES, README, Help). | small to medium |

Phase 1 is useful on its own: the maintainer can say "Focus on Fishing" and be sent to water they can
fish, and the route tells them when to go to Thunder Bluff.

---

## 8. Risks and questions for the maintainer

**Asked before building (answered at the top of this page):**

1. **One mode with a focus pick** (proposed), or a mode per profession?
2. **Quests while focusing:** off the route (proposed, as you said: "don't tell me to go do my
   professions"), with a tick to keep the ones on the way? Or always kept when on the way?
3. **Focus's default target:** the next cap (proposed), or as far as you can go (300)?
4. **"On the minimap only" and "Only tell me when I'm near":** keep both (one plans and shows faintly,
   one plans nothing), or merge them into the mode?
5. **Mode per character** (proposed; today it's shared by the account), and the display way shared?
6. **Training on by default** in every mode but Off (proposed), through the existing Trainers tick?
7. **Rename "Level it fast" to "Buy what it needs"**, so "fast" means one thing (Focus)?
8. **Focus and the custom route:** a focus sets your custom route aside and brings it back after
   (proposed), or a focus is refused while you have one?
9. **Dangerous zones:** prefer zones at or under your level unless it costs more than, say, 25% more time?

**Risks:**

- **Broken promises.** Switching modes changes the route at once. RouteWatch must read it as the
  player's own pick (like a custom route), not a broken promise; a test for it in phase 1.
- **Fishing spots are thin.** Until spots are learned and shared, many zones say "any water there".
  Honest, but less helpful.
- **Points per hour are guesses** until measured; the plan's order may be wrong at first. The details
  say so.
- **Skill reading.** A profession whose skill the game doesn't report (`ns.api.Skill` "unsure") can't be
  focused; the fly-out says why.
- **Three "how far" knobs remain** (Pace, CraftAim, Focus's target) until phase 5 folds CraftAim into the
  focus target and the mode; worth deciding whether "Push to the cap" simply becomes "Focus, as far as
  I can".
- **Gold.** Training, books and "Buy what it needs" cost money; a focus whose next step can't be paid
  waits, and says so, as tier steps already do.
- **Nothing here is checked in game.** Phase 1 adds boxes to `docs/RELEASE-CHECK.md`: the menu section,
  the migration on a real character, a focus on Fishing from a zone you can't fish, the training step in
  Thunder Bluff.
