# Slim nameplates: three steps

Agreed 2026-12-30. The player, a tank or a cat in five-player dungeons: the plates stood too tall and lay over each other, and "I want to see how much
threat the tank has on each mob, so I know which one I can hit."

**All three are built: step 1 (26.53.87), step 2 (26.53.99; on for everyone since 26.53.147, with plain signs at the left since 26.53.153) and step 3, the unit frames (26.53.148;
off until ticked).** Step 2 has been used outdoors, not yet in a dungeon; step 3 hasn't been seen in the game.

## Step 1: slim bars on the game's own plates (built)

- One threat bar, no words: a gray band, the other player's threat (the tank's, or while you tank the closest one's), and a thinner coloured line through
  its middle, yours (26.53.276). Green, yellow from 75%, red from 90% or when it's on somebody it shouldn't be on.
- **The lengths are a race** (26.53.300): "the mob that has the highest amount of threat from the tank is what we were going for. So that we could pick the target I
  wanted to attack." Whoever has the mob sets the length, by how much threat they have, on one scale for every mob; the other is as far along it as they've come,
  and where the two ends meet it turns. 26.53.276 had whoever has it at the full width, so that three mobs looked alike.
- The scale, from ten dungeon visits in the combat logs: the first 59% of the bar for up to 1 x level x level of threat, the rest up to 8 x. The numbers are in the heading of
  `Modules/PlateThreatBar.lua`.
- Before that the tank's threat was a blue bar to one scale for every mob, with yours in front in four shades, a tinted track, a red edge and flashing: too
  much to learn. What went with it, until 26.53.300: the longest was the mob the tank had most on.
- From the moment anyone in the group is on a mob's list, not only once you are.
- Combo points as small dots under your target's bar, green when a finisher could be cast now.
- While a mob casts, the bar stands inside the health bar's lower edge: the cast bar is left alone and the plate doesn't grow.

**What it can't do.** Dungeons hide the amounts from add-ons. A bar can be filled with a hidden amount, but no two can be compared. The game's own
share, where 100 is the mob turning, needs no comparing.

**Telling the game a plate's real size: looked at, left out.**
- `C_NamePlate.SetNamePlateSize` is marked as restricted, holds for every plate at once, and the game sets it again itself whenever its plate options change.
- `SetStackingBoundsFrame` on a plate isn't marked as restricted, but the game's own code never calls it, what it does isn't written down, and it can't be
  undone (it takes no nil). One try in a fight could leave the plates wrong until a `/reload`.
- It isn't needed: the game keeps 18 units under a health bar for the cast bar, and the bar with its dots takes 16. The diagnostics ("threat") say what the size is.

## Step 2: Flow's own plates (built, on unless switched off)

"3 on the health, 2 on the threat, 1 on the combo, and then if they start casting, I think it should be 2 pixels tall."

- Name, health, threat, combo points: thin lines, no borders, whole pixels. Sizes 3 2 1, 4 3 2 or 6 4 2; combo points as dashes or dots.
- A cast takes the name's line (the spell, the seconds left) with a line of 2 under it. The other layout, bars tall enough for the words, was the big size (26.53.153). Since 26.53.223 it is how they come, with the numbers in the bars, for everybody alike; these thin lines are "Above, thin bars".
- The game's plate is made see-through part by part (alpha only), never hidden: it's still what you click. Read in the game's own UI source; blocked actions are to be watched for in the game.
- Debuffs are left to the game's own row, as it is.
- Players and friends kept the game's plates until 26.53.188: they have the same look now, or the game's with "Enemies only". Special bosses did too until 26.53.147: they have the skull now.
- Sizes 4 3 2, dashes and numbers on all enemies are the start (26.53.147); only who chose otherwise has otherwise.
- Numbers (26.53.101): none, my target or all enemies (the start). Your target's health at the right end of the name's line, its threat outside beside the threat bar, the others' health in percent, a cast's seconds always.
  Health at the left end was drawn too: names then start further in on your target than on the others and jump when you change target.
- In dungeons a hidden threat number can be written only when there's one player to write it for: several can't be compared. Hidden health is written by the game itself.
- **Signs at the left** (26.53.153). 26.53.147 drew them in a dark square: "very blocky and nasty, tacky". Now nothing is dark but a soft shadow. Each has its place, seen from the bars: the level, the dragon or star over it, then the raid mark, then what a
  quest wants with its count and the (o) over that. Only the level's room is always kept; the plate never moves. Three looks: plain number (the start), soft circle, in the name.
- **Two signs of Flow's at most** (26.53.153): what to do, and the (o) if it's for the step you're on. Flow's own plain pictures: a skull, a diamond or a star would pass for a raid mark there.
- **Health stays where it is during a cast** (26.53.153): it used to make way for the seconds just when you want to know whether a finishing blow works. That place has a thin line of its own on your target (Execute, Hammer of Wrath).
- **Five choices, no more** (26.53.153): "We don't want to overdo it." Level, Gap (clear, black, none), Size, Picture, Numbers, and one tick for bigger elites and bosses. One more row since 26.53.156, beside Numbers:
- **Words in the bars** (26.53.223): the thin lines had their words over and beside them, and the big size was one more thing to choose. Three ways now: above, the numbers in the bars, or everything in the bars; the letters' size says how high the bars are. The threat bars stay as they were, "just to have a number in there". Auto, Both and Split became one list, as the unit frames'.
- **Health as** (26.53.156): "Sometimes you need to see the percent, sometimes you need to see the health." Amount, percent, both in one, or split: over the bar and in it, and a cast's words the same way. Auto keeps what there was.
- **A cast grows in every frame** (26.53.156), told from its own start; from the time itself a status bar goes in jumps once the computer has been on for days.
- **A sample for each look that needs a choice** (26.53.156): one that can't be seen without a click isn't found.
- **Your target's picture** (26.53.147): none (the start), still, moving. Beyond the signs, so none is under it; since 26.53.153 the still one is round, in the game's own dragon frame. The moving one is square since 26.53.202 (the game can't cut a model round). It's the game's model, for one target, started
  once for each change of target; where the game hides who it is, the still one.
- The raid mark is Flow's own drawing, the game's is see-through. Where its number is hidden it's cut out of the game's sheet by the hidden number; should the game refuse that, its own mark is left to show.
- The enemy's own buffs stood where the signs are: they hang beyond them, the one thing of the game's that moves. The game lets nothing of a nameplate be measured, so Flow goes by what it drew itself; if it refuses that too, the signs stand under the plate.
- Not built: your interrupt's cooldown beside a cast. In a fight the game hides cooldown times: the seconds could be written, but not whether they're fewer than the cast's.
- Not built: energy and the global cooldown on your target.

## Step 3: unit frames in the same style (built, off until ticked)

- Built (26.53.93): one bar style for every bar of Flow's, picked once (`Modules/UI/Bar.lua`); nine fills in a dropdown, and nameplates and unit frames can have one of their own (26.53.252).
- Built (26.53.148): you, your target, its target, your pet and your party are the nameplates' own drawing (`S.New` with a line for power), 1.1 to 1.5 times as large, with the same signs and your target's picture.
- The second line is the unit's mana, rage or energy, where a nameplate has its threat. Combo points and threat stay on the nameplates: once each.
- Its size says how much is in it (26.53.153): each has its own, and from 125% on the words stand in its bars, the amount and the percent. Your target starts at 130%.
- Health in numbers at the end of the name's line, or percent, or none; the small ones have room for the percent only. "Dead", "Ghost" and "Offline" stand there too.
- A cast of yours or your target's takes the name's line. The cast bar under the frame is gone.
- One window for both, Flow Unit Frames (`/flow frames`), which was Flow Threat Bars. Sizes, points, pictures and bar style hold for both.
- Off until ticked: they stand in for the game's frames, and the look hasn't been seen yet.
- Not built: the threat picture on the unit frames.
