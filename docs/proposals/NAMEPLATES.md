# Slim nameplates: three steps

Agreed 2026-12-30. The player, a tank or a cat in five-player dungeons: the plates stood too tall and lay over each other, and "I want to see how much
threat the tank has on each mob, so I know which one I can hit."

**Step 1 is built (26.53.87, not checked in game yet). Steps 2 and 3 aren't approved: ask before building them.**

## Step 1: slim bars on the game's own plates (built)

- One threat bar, 4 high (5 on your target), no words. Behind, in blue, the tank's threat on that mob; in front, yours, or while you tank the
  closest of the others'. Where the blue ends the mob turns. Green, orange from 75%, red-orange from 90%; red behind when someone has it who shouldn't.
- One scale for every mob, so the longest blue is the mob the tank has most on. The full track is a fixed amount of threat by your level.
- From the moment anyone in the group is on a mob's list, not only once you are.
- Combo points as small dots under your target's bar, green when a finisher could be cast now.
- While a mob casts, the bar stands inside the health bar's lower edge: the cast bar is left alone and the plate doesn't grow.

**What it can't do.** Dungeons hide the amounts from add-ons. A bar can be filled with a hidden amount, but no two can be compared, so the scale can't fit
itself to the pull: two mobs past a full track look the same, and at the start all are short.

**Telling the game a plate's real size: looked at, left out.**
- `C_NamePlate.SetNamePlateSize` is marked as restricted, holds for every plate at once, and the game sets it again itself whenever its plate options change.
- `SetStackingBoundsFrame` on a plate isn't marked as restricted, but the game's own code never calls it, what it does isn't written down, and it can't be
  undone (it takes no nil). One try in a fight could leave the plates wrong until a `/reload`.
- It isn't needed: the game keeps 18 units under a health bar for the cast bar, and the bar with its dots takes 16. The diagnostics ("threat") say what the size is.

## Step 2: Flow's own plates (not approved)

- Flow draws the whole plate: health, name, threat, debuffs, each a thin line.
- A cast takes the name's line, so a plate never grows and never pushes its neighbours.
- The game's own plates stay for special bosses, whose plates carry parts of their own.
- On your target: energy and the global cooldown, if the game lets an add-on read them in a fight.
- To find out first: whether the game's plate can be put out of sight without marking it as an add-on's (blocked actions), and what is hidden in dungeons.

## Step 3: unit frames in the same style (the shared style is built, the rest isn't approved)

- Built (26.53.93): one bar style for every bar of Flow's, flat or shaded, picked once (`Modules/UI/Bar.lua`).
- You, your target and your party as the same slim bars, the same colours, the same threat picture.
