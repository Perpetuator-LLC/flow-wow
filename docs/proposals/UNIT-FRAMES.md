# Flow Unit Frames: real frames, one style, and what you can act on

Started 2026-12-31. Asked for: unit frames that can replace the game's own (you, target, focus, party, raid), not nameplates in
another place; one style for all of Flow's bars; buffs and debuffs in two areas, each your pick; on party and raid only what you
can act on. All of it stays off until it's ticked.

## What the client allows

Read from the game's own interface files for the installed build (1.60.1.71619) and the player's combat logs. **"Papers" means
that's where it's from: it hasn't been tried in the game.** "--- unit frames" in the diagnostics says what the game really did.

| Question | Answer | From |
|---|---|---|
| Make, move, size, show a secure button in a fight | No. All of it waits for the fight to end. | known |
| Someone joins, leaves or changes group in a fight | The game's secure group header does it, one header for each group of five. Its buttons are made ahead, so nothing of Flow's has to be made in a fight. | papers |
| Party | Fixed buttons for `party1` to `party4`, shown by the game's own rule ("in a party, not a raid"). | papers |
| Health, power | May be hidden. Handed to bars and texts, never compared. | known |
| Dead, ghost, offline, out of sight, level | Readable. | papers |
| In range? | Hidden, but a frame's alpha takes the hidden answer (`SetAlphaFromBoolean`). | papers |
| Name and class | Readable for players and your group, hidden for some others. Handed on. | papers |
| Read someone's buffs in a fight | **No.** What's hidden comes back as nothing, which looks like "hasn't got it". | papers |
| Show someone's buffs in a fight | **Yes.** The game has an aura container for add-ons: Flow says which ones and how they look, the game fills it, in a fight too. Flow is never told what's in it. | papers |
| Only some spells, by number | Yes, for buffs on your group. So every rank's number is needed. | papers; the numbers from the logs |
| Only curses, poisons, and so on | Yes, by kind, in a fight too. | papers |

**"Missing" in a fight, without being told.** The missing sign is drawn first. Over it lies the container's slot for that buff,
which the game fills when they have it, and its icon covers the sign. Nobody has to know which of the two you see. Out of sight,
offline or dead the game says nothing at all about their buffs, so neither is drawn: a grey question mark stands there instead.

**What the game refuses, for good:** a button that appears for somebody who has a curse (showing one is secure); sorting a raid
by what it needs; a sound when somebody's buff runs out in a fight; counting who lacks a buff in a fight.

## What you can choose

One style for everything, nameplates too: the bars' texture, the gap, the font, the health colour, how an amount is written.
On top of that, each frame has its own. In sight: look (full or slim), width, height, picture, where the words stand, and for
debuffs and buffs each where they are and how big. Under More: numbers, power, cast bar, how many, which ones, fading out of range.

| Frame | At first |
|---|---|
| You | picture, debuffs big and above, no buffs (Flow Buffs has those) |
| Target | picture with the game's dragon, cast bar, debuffs above, buffs below |
| Focus | as your target, smaller, debuffs only |
| Target's target, focus's target, pet | name, health and power |
| Party | name, health and power, your group buffs there or missing, a big icon for what you can remove |
| Raid | the same, smaller, in groups of five, without power |
| Bosses | name, health, cast |

"Slim" is the nameplate's drawing from 26.53.148, kept as a look.

## Stages

Each is a version of its own.

- **a.** (26.53.174) The shared style; you, target, target's target, focus, focus's target and pet with the full look; the two areas; the page in
  Flow Unit Frames.
- **b.** (26.53.175) Party and raid, with what you can act on. Every class, by the spells it knows.
- **c.** (26.53.176) Copying one frame's choices to another, boss frames, party pets (off at first), the level on or off for each.

## How it's built

- `Modules/UI/Style.lua` (`ns.style`): the shared choices. The nameplates' drawing asks it too.
- `Modules/Frames/Choices.lua` (`ns.frameChoices`): every choice, its first value for each frame, and the saved ones.
- `Modules/Frames/Draw.lua` (`ns.frameDraw`): the full look. It is a nameplate's drawing (`PlateSlim.lua`) with a layout of its own, so
  health, cast, numbers, level and picture are one code.
- `Modules/Frames/Auras.lua` (`ns.auraArea`): one area of buffs or debuffs, filled by the game; made-up ones for samples.
- `Modules/Frames/Acts.lua` (`ns.frameActs`): what you can do for somebody, from the class's own `groupBuffs` and `dispels`.
- `Modules/Frames/Signs.lua` (`ns.groupSigns`): the buffs you give, there, missing or not known. Flow's red sign lies under, and the game's own icon covers it while the buff is there.
- `Modules/Frames/Raid.lua` (`ns.raidFrames`): the groups of five, in the game's own secure group headers, made a group a turn.
- `Modules/Frames/Back.lua` (`ns.frameBack`): an error in one of them brings the game's own back (below), with the add-on's shared way for it (`Modules/FallBack.lua`, `ns.fade.Give`).
- `Modules/Frames/Sample.lua` (`ns.frameSample`): made-up people, for the page and Flow Edit Mode.
- `Modules/Frames/Page.lua`: the page with the samples and the choices.
- `Modules/UnitFrames.lua` stays the one that makes the buttons, listens and hides the game's own.

**When one breaks** (26.53.177). One kind of frame goes back to the game, the rest stay: first the game's own, then Flow's away, then it's told, each step by itself. In a
fight both are there: the game's in sight at once (Flow only ever changed its alpha, and the game's own list of functions doesn't have `SetAlpha` and
`SetIgnoreParentAlpha` among the protected ones), its mouse after the fight; Flow's button, which nobody may hide then, with a plain bar on it that can be clicked.

**Cost.** A frame listens only to its own unit and only while it's shown. Flow does nothing for auras: the game fills the
containers. "--- unit frames" has the time all frames took.
