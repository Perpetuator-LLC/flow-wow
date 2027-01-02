# Flow buttons: what a press casts, and when it changes

Written for 0.35.990 (13 Dec 2026), brought up to date to 26.51.4 (the editor of 0.35.996, the keys by condition of
0.35.995, the swing timer and form-following of 0.35.1044, a button whose only job is Flow Look's key, 0.35.1047, which gets
nothing on its Shift, Ctrl, Alt and Ctrl + Shift). Nothing here is checked in game yet. The code is in
`Modules/Rotation/`; [ARCHITECTURE.md](ARCHITECTURE.md) has the modules, this file has the rules.

## The rule

A Flow button has a key and four presses (Shift, Ctrl, Alt, Ctrl + Shift with that key). What one
of them casts is decided by exactly two things:

1. **The situation you're in.** A situation is your *form* and your *mode*, both things you can name:
   - form: **No form**, each form or stance on the game's own bar (Cat Form, Bear Form, Aquatic Form,
     Travel Form, Battle Stance, Shadowform, Ghost Wolf ...), and **Hidden** (Prowl, Stealth) as its own;
   - mode: **in a fight** or **out of a fight**.
2. **Your choice for that situation, else Flow's default for it.** Nothing else: no "any form", no
   "any situation", no falling through to a wider choice.
3. **(26.51.17) A choice holds across its form.** A press you gave a spell in one situation of a form
   holds in that form's others: the other mode, and hidden or not (hidden in Cat Form is Cat Form's; a
   rogue's hidden is No form's). Nearest first (`S.Kin`): the situation itself, the same form in the
   other mode, then the hidden / not hidden twin. A choice you made there yourself wins, and "Flow's
   default" chosen there is kept as `{ flow = true }` so nothing is held. Button 1's key keeps to its
   own situation (hidden, it's the opener). A spell held from elsewhere goes only where it can be cast
   (`S.Castable`) and never onto a second press of the situation. "Faerie Fire on Alt for Cat Form, in a
   fight" had left the opener and out of a fight to Flow's order, which put it on Ctrl there.

`ns.situations` (`Situations.lua`): `S.Now(fight)` is the situation's key (`"Cat Form|fight"`),
`S.Effective(store, key, opts)` (26.51.17; `S.Held(key)` reads the game for its options) gives every
press's choice in a situation, with where each is from; `S.Resolve(conds, key, default, usable)` is one
press's own. Your choices are kept per character in `ns.db.buttonPins[button][press][key]`.

**Flow's own presses stay put (26.51.17).** When a choice of yours takes the press Flow's layout gave
another spell, that spell goes to the press Flow's layout gave yours, if free: a swap, the same at the
pull (`BP.Allocate`), in Flow Buttons' table (`S.TableOf`) and in the form handler (`P.Overlay`). It used
to go to whatever press was left in the order, so Dash sat on button 1's Ctrl one fight and button 2's
Ctrl + Shift the next. An opener (Ravage, Ambush) never has a press of its own (`FO.CellOf`), even when
the layout was read while you were still hidden. `PressWatch.lua` checks each pull: a spell on two
presses of one button, or one of Flow's on another press than in an earlier pull of the same form,
version and choices, is a Flow Problems entry of kind `press` and a line under the diagnostics' "--- pull".

| Class | Situations |
|---|---|
| Druid | No form, Bear, Aquatic, Cat, Travel (Moonkin, Dire Bear when learned), Hidden; each in a fight and out: 12 or more |
| Rogue | No form, Hidden: 4 |
| Warrior | No form, Battle, Defensive, Berserker: 8 |
| Priest | No form, Shadowform: 4 |
| Shaman | No form, Ghost Wolf: 4 |
| Hunter, Mage, Paladin, Warlock | No form (a paladin's auras are on the bar and count as forms): 2 or more |

The list is read from the game's bar (`S.Forms`), so a class Flow has no list for still gets its own.

### Flow's default for a situation

- **In a fight** (`S.FightDefault(form)`, which is `FightOrder.lua` and `FightKinds.lua`): the form's
  fight spells laid out by what they're for. Button 1's key is the opener, then the builder; its Shift
  and Alt are the debuffs you keep up; button 2 has the finishers; getting away and staying alive are
  on Ctrl and Ctrl + Shift (26.53.313: until then Alt and Ctrl the other way round; the thumb lands on Alt).
  Which press is easy is said once, `FO.PLACES` and `FO.PRESS`. Each spell keeps the press it was given.
  Buttons whose job isn't Fight keep their job's spells (heals, cures), and one that also heals keeps
  Shift and Alt for its heal and your potion, so there the second easy press is still Ctrl.
- **Hidden, in a fight**: the form's own layout, with the opener (Ravage, Ambush) on button 1's key.
- **Out of a fight**: the same fight presses (what you see before the pull is what the pull locks),
  and on the buttons with those jobs, the *due things* below.

### The due things out of a fight (kept, on purpose)

These are the only things that change a key out of a fight without a change of situation. Each
takes the *key* of the button that has its job, never a press you chose, and gives it back when it's
done:

| Due thing | Job | When |
|---|---|---|
| Rest: food, drink, a bandage | Rest | hurt or low on mana after a fight (Flow's estimate: health is hidden on Forever) |
| What's missing: your buffs, a targeted friend's, your group's, one buff item, then your form again | Buffs | one thing a press (26.53.4: the next section) |
| A cure | Cures | a debuff on you (or a friend you target) that you can remove |
| The route's thing | Out in the world | at a step that needs a press: an item, a spell, reeling in, looting, skinning, gathering, a window's button (the key of the button with the job; 26.52.54) |
| A profession window to open ("Open your Cooking window") | Out in the world | the step is first: "Press to open Cooking" (0.35.1029, `craft:window`); the key goes back once the window is open |

Since 26.52.25 (not checked in game yet):

- **A buff on the key is still on its own press.** Alt + F stays Mark of the Wild while F shows it. Since 26.53.315 only F has the picture ("One spell, one picture", below).
- **What gets used up never takes a spell's press.** Food, a bandage, a buff item and the campfire take the key, else a
  press no buff, cure or res calls its own (`BP.KEEPS_PRESS`; a spell that only fills an empty press lends it). With no
  such press, food after a fight takes the key from the route's thing until you've eaten; anything else waits, and the
  diagnostics' "button plan" says why ("waiting, on no button").
- **Not within 2 seconds of a press of that button** (`BP.PRESS_HOLD`), unless it was there when you pressed.
- **Not ahead of a missing buff** (food after a fight comes before buffs, as in the table further down).
- **Not while you move**: food, drink, a bandage and sitting at a campfire (`BI.Moving`: gone at once, back after a
  second still; your speed hidden by the game counts as standing). The same in every form.

#### A buff that's off is on the key, on screen, until it's cast (26.53.41, not checked in game yet)

Out of a fight, for every class and every buff its rotation keeps up:

- **Its button never goes quiet** out in the world. `BS.Keeps` (`ButtonsStay.lua`) is the one place that says what never does: a buff of
  yours that's off or about to run out (`s.keepUp`, not in a city or an inn), and a quest's item while you stand where it's used (`s.here`).
- **It comes first on the plain key** (`BP.BuffsFirst`): before a quest's item, loot and the rest of "Out in the world", a drink or
  food for a scratch, and buff items. Before it: the dead, a cure, healing up when you're really hurt (`E.QuiteHurt`), and
  `BP.BEFORE_BUFFS` (your line is out, the fishing pole off before a fight). The rest is back on the key as soon as your buffs are on. A
  heal or an attack whose own press is the key keeps it only when you're really hurt, or with an enemy near enough to pull.
- **An enemy you target holds it only on button 1** (`BC.PullFirst`): that key is your opener's.
- **Food and buff items wait** while one of yours only waits a moment (`BB.ItemsWait`), and for the first moment after a fight.
- **The diagnostics** ("your buffs") add up for each buff how long it was off in the world, how much of that it was on a key on screen,
  and why not for the rest (`W.Count`). One that could be cast and was on no key you see for `W.MISSED` (60) seconds is a problem
  (`W.IsMissed`), once each time it's off.

A spell you gave that key yourself stays on it. A class whose rotation isn't in use (not checked in game yet, and not turned on in Flow
Settings) has no buffs to offer.

#### The buff cycle (26.53.4, not checked in game yet)

Press the key of the button with Buffs, and the next missing thing stands there: your buffs, your group's (one buff for
everybody, then the next buff), one buff item, the way back into your form. Its edge pulses as for a heal that's wanted.
It goes by the job, so with Buffs on button 1 the same runs there. `Modules/Rotation/BuffCycle.lua` (`ns.buffCycle`).

**When a buff waits** (`BC.Held`; one rule for yours, your group's and a friend's, for every class; `BC.Riding` is the one more reason theirs wait and yours don't):

| You're | The key |
|---|---|
| in a fight, dead, on a flight, hidden (Prowl, Stealth) | no buffs |
| in a form you fight from, or a stance | offers them, though casting takes you out of a form; the way back is offered next |
| in a form for travel (one your class has no spell list for, `FormsNoList.lua`), or mounted | offers yours, moving or not (26.53.296): the tip says it takes you off your mount or out of the form, and the way back into the form is offered next. Your group's and a friend's, and food and elixirs, not while you move; once you've stood still a second (`BI.Moving`) |
| eating, drinking, bandaging, fishing | not until you're done (it would stop that) |
| targeting an enemy | offers them; with Buffs on button 1 (26.53.41: only there) not while it's near enough to pull: within 28 yards, or in reach of your pull; an answer the game doesn't give counts as near |
| in a city or an inn | nothing is missing there, as before |

- **Your group:** cast by unit, so your own target stays. Who has it, has a stronger one, is dead, offline or out of
  reach is passed over; one the game says is out of reach or sight waits 10 s (`BC.SKIP`). In a raid your own party has
  all your buffs before the rest (`E.GroupNext`). At 30% mana (`E.GROUP_MANA`; hidden: a heal you can't afford) theirs
  stop, and one chat line says who still lacks one; yours go on.
- **One buff item** (`BI.Suggest`): the one you used last, if you carry it and its buff is off, and what you used within
  3 minutes of it; never used one: the best you carry for your spec, one, not one of each kind. Only with a fight ahead
  (a kill step, just after a fight, in a dungeon) and not in a city.
- **After a press** the buff counts as on for 2 s whatever the game's list still says (`BC.JUST`), so the next press is
  the next thing.
- **Up for Flow Look only where a press can be of use** (26.53.296, `Modules/Nav/LookNear.lua`): one of those it looks for is in sight (and 10 s after), or you're
  within 150 yards of one of the step's places for it; it goes at 200. A name with no place known keeps it up. The same for the button with "Out in
  the world" and Flow Look's small button (one you opened with `/flow look` stays). The key and its macro are the same, near or far.
- **Flow Look's key is lent.** With "Flow Look's key" on the same button (`BP.Lend`, `X.Lend`), the key casts what's due
  while something is, and targets your step's mob again when nothing is and from the pull on. Your route's steps take it
  only for a corpse, herb or ore in reach, or when Flow Look has nothing to look for. Its Shift, Ctrl, Alt and Ctrl +
  Shift never move for it.
- **Nothing else on your screen.** The row of small icons (Flow Missing Buffs, 26.52.113 to 26.53.3) is gone.
  `BuffWatch.lua` still finds what's missing for the diagnostics, with the one reason it isn't on the key (`W.KeyWhy`);
  "the buff cycle" there has the last 20 things the key offered and the last 10 presses with the game's answer.

They aren't situations because you can't pick a spell "for when I'm hungry": Flow picks the food.
What you *can* choose is whether a button has the job (right-click it, or its tab in Flow Buttons).

### An empty press does nothing (26.52.25)

The game looks a press up by its modifier and, finding nothing, uses the key's own spell or item. So a press Flow has
nothing for is never cleared: it holds a type that does nothing (`EmptyPress.lua`: `EP.OFF`, and `EP.Rest` for every
modifier and mouse button), on all four buttons. A press with a spell but no unit of its own says so, or it would take
the key's unit. A key with a modifier in it (Shift + F) clicks under a name of its own (`EP.KEY`), so it isn't read as
the button's Shift press.

**It keeps its place (26.52.115).** A small icon with nothing on it is a faint square under its press's name
(`EP.Place`), on all four buttons, ringed while its keys are held; its tooltip says what the press is kept for
(`EP.PlaceTip`, `BP.PlaceFor`). A button none of whose presses has held anything (its only job "Out in the world") has no
places, nor has one whose only job is Flow Look's key.

Every press of buttons 2 to 4 is written down (`Audit.lua` `Au.KeepPress`, the last 40 of the session): the
diagnostics' "presses of buttons 2 to 4". Since 26.52.115 each says which Ctrl, Shift and Alt keys the game had down (Flow
has no press for Ctrl + Alt or all three, and reads those as none), and a line above them counts every combination the
game has reported.

Under them, since 26.52.116 (`KeyTrail.lua`): what the game has each of their keys bound to, and each key from the keyboard to
the cast: it went down (what was held), a click reached the button (its name, going down or coming up), a cast that came by none of
Flow's buttons. The game casts as the key goes down (its own setting); the click of the key coming up is kept too, and with
Ctrl + Shift let go first it read as the plain key until 26.53.23: "(the key coming up)". Each press is named by its click.

### Each combination has its own click (26.53.23, not checked in game yet)

The game picks a key's binding as the key goes down, but a button works out "which modifier is held" when its click runs. Up to
26.53.22 the five combinations of buttons 3 and 4 were one click (`LeftButton`), so Ctrl + Shift + F with the modifiers let go
in between cast plain F's spell, and plain F with a modifier pressed in between cast that modifier's. Now:

| Pressed | The click, on buttons 2, 3 and 4 | On button 1 |
|---|---|---|
| the key | `flowkey` (`EP.KEY`) | `flowkey` |
| Shift, Ctrl, Alt, Ctrl + Shift + the key | `careshift`, `carectrl`, `carealt`, `caremore` (`EP.SLOT`) | `heal`, `ctrl`, `emerg`, `more` |
| a combination with nothing bound to it | a click of `FlowEmptyPress`, which does nothing (`EP.BindRest`) | the same |

- What a press casts is written twice on buttons 3 and 4 (`X.Attrs`): under its click's name (`*type-careshift`), which the keys use,
  and by the modifier held (`shift-type1`), for the mouse and for your own bindings and macros that click `LeftButton`. The form
  handler (`FF.TargetsOf`) sets both in a fight. A plain key is written twice on every button (`type`, `*type-flowkey`).
- `EP.BindRest` takes only a combination nobody has: not one of your own bindings, not another add-on's. It's looked at again
  after each change of a binding, out of a fight. A key that is a game command at the moment (Interact, a macro) is left alone.
- The press record (`Au.PressId`) goes by the click's name; "keys held" on its line is what was held at the click, and the line
  "F went down" under it says what was held as the key went down.
- A self-test's presses go into lists of its own (`testAside`), and no screenshot is taken while one runs.
- Every key is bound through `ns.binds` (`Binds.lua`, 26.53.48; lint refuses the game's own calls elsewhere): an owner a file, `B.Clear`,
  `B.Click`, `B.Command`, `B.Macro`. So a self-test that changes your keys, or how many buttons there are, has them put back in the same frame,
  and the run names it ("changed the keys Flow has bound for you").

### Eating and drinking (26.53.315, not checked in game yet)

`ns.meal` (`Modules/Rotation/Meal.lua`) says whether you eat and whether you drink, apart: by the game's list of your buffs where it
can be read, else by what you used, from the press on. Until then food stayed on the key until Well Fed, ten seconds in, and the
drink waited for a count of your casts that starts at 0 with each `/reload`.

| You | The Rest button's key |
|---|---|
| eat | the drink, if your class uses mana and it isn't known to be full (`M.Worth`); one a sitting |
| drink | the food, if you're hurt or it gives a buff you lack |
| do both, or the other isn't worth it | what's due next that doesn't stand you up |

### One spell, one picture (26.53.315, not checked in game yet)

Each spell has one press. What's wanted now comes to a key for the moment, and its press keeps casting it: the plan does that on
purpose (`BP.Allocate`: "now", "default", "up", and Flow's pick on button 1). `ns.shownOnce` (`Modules/Rotation/ShownOnce.lua`) keeps it from
being *shown* twice: the key has the picture, the press an empty place's (`EP.Twice`), until the key is done with it, or while
you hold its modifier. A press you gave a spell always shows it. The same in a fight, where button 1's corner shows advice only
if no button of Flow's has the spell (`FM.Has`); else the sparks are on it there. Buttons' keys are never put away: a key shows what it casts.

### Who a press goes on, and the game's self-cast key (26.53.315)

Which modifier picks a press never changes who it goes on. A heal: the friendly player you target, else you (or whoever the mouse is
over, on a button set so). A cure: whoever is known to have something, else as a heal. The game's own buttons look at the
self-cast key (Alt, unless changed) only when they have the attribute `checkselfcast`; Flow's don't, and a self-test fails on one that does.
"What the buttons are used for" in the diagnostics counts who heals on Alt went on, with a friend targeted.

### One press for each heal, cure and buff (26.52.115)

On a button without Fight a spell's press doesn't depend on your form, on a fight, on what's due or on a `/reload`
(`SteadyPress.lua`). The layout is dealt once, by the plan's own rules, from every spell of the button's jobs that you know in
a fixed order with nothing due: heals from the key on, bringing back the dead on Alt and Ctrl + Shift, cures, then buffs,
then what fills up. It changes only when you learn a spell or a job changes; emergency heals (below) are laid over it.

- A press you gave a spell is yours; the spell that lives there steps aside.
- What's due takes the *key* as before; the presses don't move.
- A spell that can't be cast now leaves its press empty. Revive (Redemption, Resurrection, Ancestral Spirit) is never offered in
  a fight (`NF.SEED`); its press there goes to an emergency heal you carry, or stays empty: never to a filler.
- Buttons with Fight keep a layout for each form.

`PressWatch.lua` `PW.Strays` compares the pulls: a spell of such a button on another press than before is a Flow Problems
entry and a line under "--- pull".

### Emergency heals (26.52.117)

What saves you when a fight goes wrong is part of the Heal job (`EmergencyHeals.lua`), on the first button that heals and
doesn't fight. In this order:

1. **Your form's own** (Frenzied Regeneration in Bear and Dire Bear Form): the button's *key* while you're in that form, on you.
   The key's own heal (Rejuvenation) would take you out of the form; the others keep their presses. The game's form handler
   (`FormFollow.lua`) changes that key in a fight, both ways.
2. **Your class's own** (Lay on Hands, Last Stand, Desperate Prayer): a press of its own, always the same.
3. **What you carry**: a healthstone, then a potion, then a bandage, each on a press that can do nothing in a fight, Ctrl + Shift
   first: an empty one, one whose spell can't be cast in a fight (Revive) or whose reagent you lack (Rebirth without a seed),
   then one that only fills up. With none left it isn't shown. Out of a fight the spell has its press back.

All of it is set at the pull. A press you gave a spell is never taken. A class with a new one registers it (`emergencyHeal`).
Healing potions and bandages can be used in Bear and Cat Form and don't end it (a player's combat logs, November and December 2026:
43 uses, none refused for the form). No healthstone was in those logs; the diagnostics' "emergency heals" keep the game's answers.

### When the healthstone or potion comes first (26.53.104)

`PotionNow.lua` (`ns.potionNow`), for every class: before the plan for several and before any heal, `PN.Why` says
- `low`: the game's low-health warning is on (35% of your health). It stays until you use it.
- `several`: alone, `E.OVERWHELMED` or more on you, badly hurt by Flow's estimate, and a heal shown for more than `E.OW_PATIENCE`
  seconds since your last. Shown 3 seconds, then it steps aside for 12 like other advice.

The numbers, from 4,263 fights in 51 of a player's combat logs: low and alone with one enemy 29 of 400 died, with two 41 of 137, with
three or more 31 of 55. The rule with three or more comes up in 62 fights: 31 died, 26 of the others lived without a potion, only 4 of
those never got low. With two enemies the early part would come up in 206 fights and 145 were won without: so not then. In a group
116, and 91 never got low: so only at the warning.

What you drank is remembered for 2 minutes (`PN.Cooling`), and your own spells' cooldowns the same way (`A.OwnCooldown`,
Compat.lua), as the game hides both in a fight.

### Tanking with a healer (26.53.30)

In a fight, while you hold the enemies and a healer of your group has you, Flow's advice leaves out your heals that cost you the
tanking (`TankHeal.lua`). Only the advice: the heals keep their presses on every button, and a press of one casts it.

- **You hold them:** in a form of the rotation's `tankForms` (a druid's Bear Forms; a cat never, whatever the role), Defensive
  Stance, Righteous Fury, or the tank role in the group; with no role in the group, the one Flow plays you as.
- **A healer has you:** someone whose role in the group is healer, alive, online and near (`E.GroupUnits`). Nobody is taken for one by class.
- **Left out:** a heal that ends your form, or one with a cast time, and what leads up to one (Bash or War Stomp to heal behind). An
  instant one, an `emergencyHeal`, a healthstone and a potion stay.
- **The key at the pull** isn't locked to such a heal, on button 1 or another Fight button. A Heal button's key is its own job and stays.

`/flow rot why` has a line "Heals on yourself"; the log's `[heal]` part says "held back" once a fight.

### In a fight nothing is decided

A secure button can't change what it casts in combat. So:

- At the pull, every button is written from the table for the situation you pull in.
- A change of form in a fight swaps **button 1** (its key and presses) to that form's table, through the
  game's own form handler (`Cast.lua` `C.SetFormKeys`): each form's table is written before the fight.
  **Buttons 2 to 4 follow too** since 0.35.1044 (Flow Settings, Your easy key: "Change the key with your form in a
  fight"; `FormFollow.lua`, below under "Not done yet"); before it they kept what they had at the pull.
- A button's picture is read from what its key is set to cast (0.35.989), so it can't show a spell the
  key won't cast. A mismatch is the problem kind "press". **Its small icons too since 26.52.115** (`X.Truth`,
  `K.Casts`), so after a change of form in a fight buttons 2 to 4 show the new form's presses
  (`FF.Follow`, five times a second in a fight), and the sparks (`FM.Cells`) go by the same. A press the new form has nothing for keeps
  the spell it had, and shows it. After the fight everything is written again (`FF.Forget`).

## Seeing and changing it (0.35.996; a tab for each button: 26.52.57)

Right-click a Flow button, *Set up this button*: Flow Buttons at that button's tab. Its jobs are at the top (Flow's own marked, each
job's options under it), then its **Presses**, then its keys, Swap and when it shows. *All buttons*, the last tab, has every button's
presses at a glance, how many, where they go and how they look. With the presses:

- **View [ Cat Form, in a fight ]**: the mode the presses are shown for (a mode is a situation: your form or hidden, in a
  fight or out). It follows the one you're in until you pick another. They are that mode's table
  (`S.Table`): Flow's choices, with yours over them.
- **Click a press** to choose its spell for that mode. Every press can be chosen, button 1's key too.
  - *Follow Flow's pick*: the press casts what Flow would have you press next (your rotation, your route,
    resting; in a fight the spell the fight began with). Button 1's key does this unless you choose
    (`P.PickByDefault`); any other press can be told to (`{ pick = true }`, `BP.PinsNow`).
  - *Flow's default*: the press is Flow's again.
  - *A spell*: it's **swapped** in (`S.Swap`, `P.Choose`): what the press had goes to the press the chosen
    spell was on. A spell sits on one press only in a mode (`S.TableOf` takes a spell you placed off the
    press Flow's default had it on).
  - *What a swap moved* (0.35.1023): the other half (Faerie Fire, sent to Ctrl when you put Dash on Alt) is
    drawn with a **blue edge**, not your orange one, its tooltip says "Moved here when you put Dash on Alt",
    and the window's status line says it at once. The mark is kept with the choice (`pin.moved`, `S.Swap`,
    `P.MovedOf`, `P.MovedNote`); choosing a spell on that press yourself clears it.
- Every control shown is measured against the window's edge (`V.MeasureFit`): one past it goes on Flow Problems.
- **Using my changes / Using Flow's choices**: per mode (`S.MineOn`, `S.SetMine`, saved in
  `ns.db.buttonSit.off`). Flow's choices keeps yours and uses none.
- **Copy to...**, **Reset presses...** (this button in every mode, or every button in this mode or in all), **All situations** (every mode
  in a list in the tab's place; click one to see and change it, *Back* closes the list). *Reset to Flow's* beside the jobs is only
  for the jobs and who a Heal button's heals go on: the spells you chose stay.

Where button 1's key of yours is applied: out of a fight where Flow's pick is shown (`Display.lua`, `P.KeyStep`;
never over something urgent, a fish on the line), at the pull where the key is locked (`Cast.lua`), and in the
form handler's table for a change of form in a fight (`P.Overlay`).

## As it was first built (0.35.991)

Flow Buttons (right-click a Flow button, Flow Edit Mode) has a **Situation** line under the keys
(`Modules/ButtonsSituations.lua`):

- the picker names the situation the Casts column shows, "(now)" when it's the one you're in; pick another and
  the column is that situation's table (`S.Table(key)`: your choice where it can be cast, else `S.Default(key)`);
- a click on a press chooses its spell for the situation shown, castable ones first (`S.Castable`);
- **Copy to...** (`S.Copy`) and **Reset...** (`S.Reset`, one situation or all);
- **All situations**: every situation on a line with all its presses.

For a situation you're not in, Flow's default is exact on the Fight buttons (the layout the pull and the form
handler write) and shown as it is now on the others (heals, cures, buffs don't go by form).

## A key: the first condition that's true, else its default (0.35.995)

**Each key holds the first of its button's spells whose condition is true now, in a fixed order; else its
default.** Deterministic (the same state gives the same key) and dynamic (it follows the state). Out of a fight
it's worked out a few times a second; in a fight it's what was true at the pull, since no press can change.

| Order | Condition, true now | The key holds | On whom | In the code (`ButtonPlan.lua`) |
|---|---|---|---|---|
| 1 | someone is dead: a dead friend you target, or anyone of your group dead, online and in reach | your res (Revive, Rebirth...) | them | `BP.DeadNow`, `BP.DeadOf`; from `rez` |
| 2 | food, a bandage or a drink is wanted after a fight (26.53.41: with a buff of yours off, only when you're really hurt; else after it) | that item | you | from `rest` |
| 3 | a curse, poison, disease or magic you can lift is on you or on someone of your group in reach | its cure (one for each kind) | you first, else them | `BP.Afflicted`, `BP.Cures`; from `cure` |
| 4 | a buff of yours is off | that buff, in your rotation's order (Mark of the Wild, then Thorns) | you | `BB.DueBuffs`, `BP.BuffsFirst`; from `buff` |
| 5 | something in reach out in the world: a corpse, herb or ore, your step's thing (a button with that job). With your buffs on it's first of all, as before | that | | from `route` |
| 6 | a friend you target lacks a buff of yours | that buff | them | `E:FriendTarget`; from `friend` |
| 7 | someone of your group in reach lacks a buff of yours, and has no stronger one | that buff | them | `E:GroupBuff`; from `groupbuff` |
| 8 | a buff item is wanted | it | you | `BI.Suggest`; from `buffitem` |
| 9 | casting took you out of your form | the form | you | `BC.Back`; from `back` |
| 10 | tracking, or a form to travel in (an action that can wait, `X.CanWait`); the campfire | it | you | from `route`, `camp` |
| else | none of them | the default | | `BP.KeyDefault` |

- **The default** of a button with Buffs: of your buffs the one that comes off next (`BP.NextOff`; with none on
  you, the first you know). It's marked standby, so it doesn't bring a quiet button up. A button with no Buffs
  job and nothing true: its first press that isn't a cure or a res goes on the key as well (and stays on its press,
  26.52.25), else the key is empty.
- **Never by default:** a cure or a res (`BP.ONLY_WHEN_DUE`, `BP.KeyOK`). A cure whose own press was the key
  before 0.35.995 is given another.
- **The other presses don't follow conditions:** a cure, a res or a buff keeps its own press (its "home") so
  it's found in the same place; only the key walks the order. The tooltip of a press names who it's for
  (`ButtonTip.lua` `BT.On`: the step's `target`). (26.53.302) A small icon's starts with the spell's or item's own (`BT.OverPress`).
- **In a fight:** a condition true at the pull still takes its key (a curse on you: its cure). Buffs that are
  on stay off the keys (`BP.KeyOK(c, true)`), so a Cures and Buffs button's key is empty at the pull unless
  something is due. Fight buttons are laid out by kind (below).
- **Button 1's key** is Flow's pick out of a fight and the fight's key in one: while you're hidden the opener
  (Ravage), from the moment stealth breaks the builder (Claw). The swap is the game's own (the form handler,
  `Cast.lua` `C.FormPlan`: `[form:3,stealth]` then `[form:3]`), so it happens in the fight. The lock is taken at
  `PLAYER_REGEN_DISABLED`, the last moment a press can be set; if stealth has already gone by then, the key is
  the builder from the start. An opener and the builder take no other press (`FO.PressKind`, `FO.LayoutFor`).
- `/flow buttons` diagnostics ("button plan") print which conditions are true now and the default.

## What a press looks like (0.35.992)

Every press has one face, with the same parts, on each button's own picture (its key) and each small icon
beside it (`Modules/Rotation/PressFace.lua`, `ns.pressFace`; `PF.PARTS`):

| Part | What it says | Drawn by |
|---|---|---|
| picture | the spell or item the press casts (from the secure button, 0.35.989) | each button's own file |
| timer, sweep | the time left on its cooldown (the game's own number in a fight) | `ns.PaintStatus`, `ns.SetCooldownFrame` (`Display.lua`) |
| power | the bar of what it's waiting for: mana, rage, energy against its cost | `ns.PaintPower` (`PowerBar.lua`) |
| cast | your cast's progress along the bottom edge, on the faces holding the spell being cast | `CastEdge.lua` (`CE.FacesFor`) |
| sparks | **press this now, it will cast**: the fight spell to use next, when it's ready | `FightMark.lua` (`FM.Paint`), `Fuse.lua` |
| swing | a line along the top that fills to your next swing: in a fight, with your target in reach | `SwingEdge.lua`, `Reach.lua` |
| queue | the spell the game has kept to cast next, at the right end of the cast bar (grey: pressed too early) | `SpellQueue.lua` (`SQ.Paint`) |

The faces are still built by four files (`Display.lua`, `BuffButton.lua`, `CareKeys.lua`, `ExtraButton.lua`);
`PressFace.lua` names the parts, makes the ones a face lacks out of a fight, and a self-test fails on a face
without one. Building them in one place is not done.

What went round the buttons before, and what each meant:

| Thing | File, since | What it meant | Now |
|---|---|---|---|
| Sparks | `Fuse.lua`, 0.35.488 | buttons 1 and 2 only: what the button shows isn't greyed out (button 2: it's not faded) | the one mark: the press to use next, when it will cast, on any face |
| Glint | `Sheen.lua`, 0.35.429 | nothing, on purpose ("only for looks") | off unless ticked |
| Orange ring / edge | `FightMark.lua`, 0.35.983 | the fight spell to press next (first of the order that's due, or your rotation's pick, even on cooldown) | gone: the sparks, and only when it will cast |
| Green ring | `HeldRing.lua`, 0.35.864 | the press the held modifier would cast | kept |
| Gold pulsing ring | `HeldRing.lua` / `Display.lua` | Flow's advice on button 1's small icons | kept |
| Orange pulsing edge | `Pulse.lua` | button 2 wants a heal now; out of a fight a missing buff (or cure, buff item, your form again) is on the key, any button (26.53.4) | kept |
| Faded, greyed picture with the blue edge through it | `BuffButton.lua` (button 2, in a fight) | the buff rotation doesn't want the spell the key holds: wrong for a fight spell | 0.35.995: a fight spell is bright; grey only means "can't be cast yet" |

The auto-attack badge is not on a face: it's the weapon's, the same for every press, and stays one icon beside button 1.

## What went (0.35.989 and 0.35.990)

| Before | After |
|---|---|
| A choice could be for "Always", a form in any situation, a situation in any form, or both; the most specific castable one won (`P.Order`: four keys) | One key: the situation. The wide ones are written out once (`S.Strip`, `S.Adopt`) |
| A choice that couldn't be cast fell through to the next wider one, then to Flow | It's Flow's default, at once |
| Hidden wasn't a condition: Prowl shared Cat Form's choices | Hidden is its own situation |
| A click on a press opened a menu of every condition, each opening the spells (`P.CondMenu`, `P.CondList`) | It opens the spells for the situation you're in |
| At the pull, stealth counted as a form to keep: a key whose spell "would drop your stealth" was emptied for the fight, and still showed the spell | Stealth doesn't empty a key; the picture is the key's attribute |

## Every condition the code reads today

Collected by grep on 13 Dec 2026 (0.35.990); line numbers drift, the function names don't. "Kept" means it
still decides something after 0.35.990; the last column says what it is in the rule above.

| Condition | What it changes | Where | In the rule |
|---|---|---|---|
| Form or stance (`A.Form()`) | which fight order and layout; which of your choices | `FightOrder.lua:336` (`formNow`), `ButtonPlan.lua:893` (`BP.FormKey`), `ButtonPins.lua:231` (`P.FormNow`), `Situations.lua` (`S.Read`) | the situation's form |
| Form, in a fight (`[form:n]`) | button 1's key and presses, by the game's handler | `Cast.lua:1001` (`C.SetFormKeys`) | the situation's form (button 1 only) |
| Hidden (`IsStealthed`, `[form:n,stealth]`) | button 1's key (the opener); your choices for Hidden | `FightOrder.lua:338`, `Cast.lua:996` and `:1103`, `Situations.lua` (`S.Read`) | the situation's form "stealth" |
| Hidden, at the pull | emptied a key whose spell would end stealth | `FormSpells.lua` (`FS.FightKey`; gone in 0.35.989: `FS.FormOnlyDrops`) | removed |
| A spell that drops your form | not put on a Fight button's press; a job's own key keeps it unless "In a form, a heal button's key waits" | `ButtonPlan.lua:439` (`BP.DropsNow`), `FormSpells.lua` (`FS.DropsOf`, `FS.KeyStep`), setting `ns.db.buttonsFormHold` | part of Flow's default |
| A form Flow has no list for (Aquatic, Travel, Ghost Wolf) | no press holds a spell that would leave it | `FormsNoList.lua:68` (`FN.For`) | part of Flow's default |
| In a fight (`PLAYER_REGEN_DISABLED`, `InCombatLockdown`) | every button written once, then locked | `Cast.lua:1180` and `:1369`, `ExtraButton.lua` (the pull handler), `ButtonsStay.lua:94` | the situation's mode |
| A spell the game refuses in a fight (Prowl, "You are in combat") | no fight press holds it | `NoFight.lua:32` (`NF.No`) | part of Flow's default |
| Enemy targeted, out of a fight | the fight presses show before the pull; buttons 3 and 4 come up | `ButtonPlan.lua:500-505` (`BP.Candidates`), `FightOrder.lua:422` (`FO.Enemy`), `ExtraButton.lua:713` (`X.DueWhy`) | not a situation: the fight presses are there out of a fight anyway; it only shows a hidden button |
| Dead friend targeted | a rez is due (score 99, else 40) | `ButtonPlan.lua:508`, `:568`, `:584` | a due thing (the heal-your-group job) |
| Friend targeted, or the mouse over one | who a heal or cure lands on, at the press | `Buttons.lua` (`J.HealUnit`), `Cast.lua:1410` | not a condition on the spell |
| Role (tank, healer, damage) | which jobs each button starts with | `Buttons.lua:167` (`J.Role`), `J.DEFAULTS` | Flow's default set-up, once |
| Jobs of a button, "Only these jobs" | which kinds of spell its presses take | `Buttons.lua:45-68`, `ButtonPlan.lua:53` (`BP.KindsOf`), `:152` (`BP.Allocate`) | Flow's default |
| Hurt or low mana out of a fight (Flow's estimate) | food, drink or a bandage takes the Rest button's key | `BuffButton.lua:202` (`BB.RestKeyOf`), `:1018`, `Display.lua:1099` (button 1's rest key) | a due thing: Rest |
| A buff of yours off, a group buff missing | it takes the Buffs button's key in turn | `BuffCycle.lua` (`BC.Held`), `BuffButton.lua` (`BB.DueBuffs`), `Engine.lua` (`E.GroupNext`) | a due thing: Buffs |
| A debuff you can remove | the cure is due (score 86, else 60) | `ButtonPlan.lua:384` (`BP.Cures`) | a due thing: Cures |
| The route's step needs a press | it goes first on the key of the button with Out in the world, whatever the step does (`StepPress.lua`, `SP.Owner`: the first of its buttons with a key; nobody's: button 1). The campfire's go by Rest. An urgent one (your line is out) comes before a buff, a cure, food and a spell you gave that key | button 1: `Display.lua` (`X:Current`); 2 to 4: `ButtonPlan.lua` (`BP.WorldStep`, score 200, `BP.ForUrgent`) | a due thing: the route's |
| Nothing due on button 2 | Prowl as standby, the next buff (only with the Buffs job on button 2: `BB.NextBuff`, 26.52.25), the plan's key, or hidden | `BuffButton.lua` (`BB.IdleWhat`, `BB.Standby`, `tick`) | still there: see "Not done yet" |
| You're moving | food, drink, a bandage and the campfire aren't offered, nor, in a travel form or mounted, elixirs and buffs for others (your own are, 26.53.296) | `BuffItems.lua` (`BI.Moving`, `BI.Offer`), `BuffCycle.lua` (`BC.Riding`) | part of the due thing Rest |
| You pressed the button less than 2 s ago | nothing that gets used up moves onto it | `ButtonPlan.lua` (`BP.JustPressed`) | delays only |
| Fishing pole in your hands (`[equipped:Fishing Poles]`) | the first press puts your weapon back in a fight | `BuffButton.lua:1487` | kept as it is (one override) |
| Dead or a ghost | button 2 holds nothing | `BuffButton.lua:632` | kept |
| Critical health at the pull | a held key keeps its heal after all | `FormSpells.lua:296` (`FS.FightKey`, `E.Critical`) | part of Flow's default (only with the "waits" setting) |
| Target casting (an interrupt usable) | the interrupt is a fight candidate (92) | `ButtonPlan.lua:534`, `:544` | not a condition any more for a press's place: `FightKinds.lua` gives interrupts their press (0.35.988) |
| Cooldown, usable, range, energy, combo points | the ring and the countdown on a press; never which spell it holds | `FightOrder.lua:450` (`FO.DueOf`), `FightMark.lua` | not a condition on the spell |
| A modifier held | which press the big icon shows (a setting) | `HeldRing.lua`, `ExtraButton.lua` (`X.PaintButtonMod`) | a picture only |
| Nobody pressed a due thing for half a minute | the button goes quiet; never with a buff of yours off out in the world, or a quest's item where it's used (`BS.Keeps`) | `ButtonsStay.lua` (`BS.QuietStep`), unless that button is set to stay while something is due (`BS.Show(b)`; `ns.db.buttonsQuiet` until it has a choice of its own) | shown or hidden only |
| "Always show" on a button | it stays up with its key's spell; button 2 also with "always shows my next buff" and the Buffs job. One answer for the menu, Flow Settings and the diagnostics: `BS.Always` | `ButtonsStay.lua` (`BS.AlwaysOf`, `BS.Words`) | shown or hidden only |
| Edit mode, the first-time set-up | every button shows | `ButtonsView.lua` (`BE.Enter`), `ButtonPreview.lua` | shown or hidden only |
| Your own choice for a press | that press casts it | `ButtonPins.lua` (`BP.PinsNow`, `P.Overlay`), `Situations.lua` | the rule's first half |
| Settings that switch a rule | `buttonsFightOrder` (the order across buttons), `buttonsFightKeep` (presses kept), `buttonsClassPresses` (the class's own presses when the order is off), `buttonsFormHold`, `buttonsOneJob`, `buttonsShare`, `buttonsDeck`, `buttonsQuiet` | `FightOrder.lua:46-49`, `ButtonPlan.lua:817`, `FormSpells.lua:270`, `Buttons.lua:91`, `:373`, `:669`, `ButtonsStay.lua:40` | Flow's default; see "Not done yet" |
| Caches and timers | the plan is kept 0.2 s (`ButtonPlan.lua` `cache`), the fight order 0.2 s (`FightOrder.lua` `memo`), the form filter 5 s (`BP.DropsNow` `dropMemo`); button 2's key is re-picked every 0.25 s and its presses every 0.5 s | as named | delays only |

Not found in the code that fills a button: mounted, swimming, on a flight, resting in an inn, indoors. Aquatic and
Travel Form come through the form; the game greys out what it refuses.

### The swing timer (0.35.1044)

A seventh part of every face (`PF.PARTS`): a line along the top that fills to the next swing (`SwingEdge.lua`).
Swings come from the combat log where the client lets add-ons read it, else they're counted from the start of
the attack at the weapon's speed. "Swing timer on every press" turns it off. The diagnostics say which source.
Since 26.53.100 it shows only while a swing can come: in a fight, with the enemy in your weapon's reach as far as the game
says (`Reach.lua`: Attack or a melee spell of yours in range; nothing said: as if in reach), and it counts from when you came into reach.

### Button 1 stays (26.53.100)

With an enemy targeted, auto attack on or a fight going on, button 1 never goes away (`KeyStays.lua`), whatever the class,
form or mount; its badge and the badge's click button are parts of it. It shows only what a press does: out of a fight the
spell the pull would put on the key, and the key is set to it; in a form that keeps the key empty, or in a fight whose key
is empty, a grey picture and the reason. Hidden by a choice of the player's own (the rotation helper off, `Reveal.lua`) it stays hidden.

### What's cast next (26.53.62)

The game keeps **one** press made near the end of a cast or of the global cooldown and casts it when it can. An add-on
can't cast, nor keep a list of casts, so Flow only shows what the game does (`SpellQueue.lua`, the eighth part of a face):

- **When:** the cast bar (`CastEdge.lua`) is gold, and blue for the stretch in which a press will be kept. With no cast
  on, only that last stretch of the global cooldown shows, on the faces of the spell you just cast. How long the stretch is:
  the game's setting `SpellQueueWindow`, else 0.4 s. A channel is no wall: a press cuts it short, except in its last stretch.
  A fishing line never turns blue: the press reels in, and the game keeps spells only. An item's press (the food before fishing, a potion) is never shown as kept.
- **What:** the kept spell's icon on one face: the one with the cast bar (a key's big icon first), else the press's own.
  A name beside it when it helps someone else. The latest press replaces the one before.
- **Too early:** the icon in grey for 0.6 s. Flow goes on watching that press: if it goes off after all, the window is
  longer than thought, and that's noted.
- **How it's known:** the game's word first (`IsCurrentSpell` for a spell that isn't the one being cast; a failed cast or
  "not ready yet" is a no), else Flow's reckoning: the press, the end, the window, no refusal. The game's "nothing waits"
  counts only once it has said "waits" for three presses that then followed: on this client it isn't known that it says so.
  Refused for another reason (out of range, no mana): nothing shows, it isn't about the time.
- **On Flow Cast Bar too** (26.53.272, `CastBar.lua`): the same stretch as the blue end of the bar, the same icon at its end, the same grey. It follows the queue by
  itself, with "Show what's queued to cast next" off as well (`SQ.Watched`).
- **The window, not the latency.** Of 7,777 presses (1 January 2027, the setting at 400) a press was kept up to 0.4 s before the end and hardly ever
  before that: at 0.3 s 71 cast and 5 were too early, at 0.4 s 37 and 472. In the last tenth of a second, where the latency lies, 294 cast and 29 were too early,
  about as in the tenths before it. A kept spell began 0.03 s after the end on average. So nothing of Flow's shows the latency.
- **Counted** (`SpellQueueLog.lua`, "--- spell queue"): each press's time before the end and what came of it, apart for each
  value of the setting; what the game made of a value you chose; keys held for 2 s and how often they cast.

### Before and after, counted

- **Before:** a press's spell could turn on about 20 things: form, hidden, in a fight, enemy targeted, dead
  friend, role, jobs, hurt, a buff off, a cure due, the route's step, nothing due on button 2 (four fallbacks),
  the pole, critical health, an interrupt usable, and for your own choices four levels of condition with a
  castable test at each.
- **After:** the situation (form or hidden, in a fight or out), your choice for it, and Flow's default. Out of a
  fight four due things can take the key of the button with their job: rest, buffs, cures, the route's step.

## Not done yet (said plainly)

- **Buttons 2 to 4 follow a change of form in a fight** since 0.35.1044 (`Modules/Rotation/FormFollow.lua`): one secure
  handler, armed at the pull with each form's table for every Fight button past button 1 (`S.Table("<form>|fight")`);
  the form you pulled in gets what the buttons held then. Heal, cure and buff buttons don't follow (their
  defaults for another form aren't exact: `S.Default`). Stealth isn't a state of its own there.
- **Flow's default out of a fight is still dealt by score** (`BP.Candidates`, `BP.Allocate`), not read from a
  table written ahead. It gives the same answer for the same situation and the same due things, but the code that
  works it out was not reduced in 0.35.990: `ButtonPlan.lua`, `CareKeys.lua`, `Queue.lua` and button 2's idle
  fallbacks in `BuffButton.lua` are all still called (checked by grep: `K.Plan`, `K.Shift`, `K.NoTwice`, `Q.Now`,
  `Q.MoreList` and `X.Steps` each have a caller outside the tests), so none could be taken out blind, with no way
  to run the game. The proposal in the notes folder (`buttons-situations-proposal.md`, phases 2 to 5) is the plan
  for that: one secure header per button, driven by the situation.
- **The settings above** still switch rules (`buttonsFightOrder` off brings back the class's own presses). Each is a
  second path through the same code; once the layout by kind has been played, they should go.
- **Code that can't be reached, found by a sweep and left in** (each needs a look in game before it goes):
  `CareKeys.lua:208-251` (the path for when the plan isn't in use: `J.Planned` is always true),
  `BuffButton.lua` after the `return` near `:1612`, `Queue.lua`'s `Q.Now` chain (only an error's fallback), and
  `ExtraButton.lua`'s `X.Steps` / `jobSteps` / `X.Order` / `X.FightSteps` fallback. Taken out in 0.35.992, with no
  caller anywhere: `BB.FillTooltip`, `X.Pick`.
- **The faces are named in one place, not built in one place** (0.35.992): four files still make their own frames.
