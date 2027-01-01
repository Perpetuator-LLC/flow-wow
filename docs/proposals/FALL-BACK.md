# When Flow errors, the game comes back

"If we have errors if we can fall back to default game behavior the player can at least keep on when bugs happen."

Everything of Flow's that hides, moves, switches off, replaces or lies over something of the game's, looked at on 31 December 2026 in the
code of 26.53.160, and what came after it up to 26.53.169. The way back is one file, [`Modules/FallBack.lua`](../../Modules/FallBack.lua); the rule and how to use it are in
[ARCHITECTURE.md](../ARCHITECTURE.md), "Falling back to the game". Nothing here has been tried in the game.

## Left the player without something: mended in 26.53.171

| What of Flow's | What of the game's is gone meanwhile | What an error did | Now |
|---|---|---|---|
| Buttons 1 to 4 and Flow Look: their keys | What your own bindings have on those keys | The key did nothing, or what it did last. At the pull: for the whole fight | The key is yours again. At the pull at once (the last moment it can change); else after ten seconds of errors, or three errors for Flow Look |
| Choosing button 1's spell | The same | Nothing on the key, and the error in `/flow rot why` only | The same, when nothing else has a step for the key; on the problems list |
| Windows that wait for a key (Flow Key Bindings, Flow Buttons, Flow Settings, Flow Look's, New Spell) | The whole keyboard | An error, on Escape too, kept it: no walking, no chat | The keyboard is let go of first, then the window closes. It can be opened again |
| Leave junk behind when looting | The game's Auto Loot, switched off | Nothing looted, every item a click, for good, and nothing said | Auto Loot is on again and this corpse is looted |
| The roll window at your spot | The place the game gives it | Its anchors were off: a window nowhere, a roll you couldn't make | On the game's anchors; your spot is kept for after a /reload |
| Combo points, a druid's mana in a form (26.53.245) | The game's own of each, which sit on its target and player frames | New | Just that one back, in a fight too; the unit frame goes on without it |
| How wide Flow's tooltips are (26.53.257) | Nothing but the width, asked of the game's own tooltip | New | The width is given back at once: as narrow as the game makes it |
| Flow Cast Bar (26.53.272) | The game's cast bar | New | In sight at the first error, in a fight too; Flow's goes, and the batch goes on on Flow Crafting Bar under the game's |
| Flow Top Bar | The minimap (in the bar), bag buttons, XP and reputation bars, add-ons' buttons; frames it moved down | Errors swallowed: all of them out of sight with nothing in their place | All back, in a fight too as far as the game allows; the bar is put away |
| Frames kept out of sight (`Modules/Fade.lua`), whoever asks | Those frames | One that couldn't be put back kept the rest away | Each by itself; `ns.fade.Give(key)` brings them back at once, in a fight too, and their mouse after it |
| The Flow Tracker, with the game's quest tracker hidden | The game's quest list | No list at all | The game's shows again beside Flow's |
| Flow's minimap border | The game's border and letters | Neither | The game's |

## Another session's

| What | Where it stands |
|---|---|
| Nameplates | Mended in 26.53.160 in their own way (`O.Slip`, `O.Failed` in `Modules/PlateOwn.lua`): each plate by itself, all off after three slips in a minute. What they move of the game's (an enemy's buffs, and since 26.53.161 a stun or a sheep) is put back one by one. They don't say so in chat yet; `ns.fallBack.Tell` would. Since 26.53.249 that's for the name and the health only: every other part is a `fallBack` of its own (`O.EXTRAS`) |
| Unit frames (a branch of their own) | They hide the game's through `ns.fade` under the key `unitFrames`: a `fallBack` registration with `ns.fade.Give("unitFrames")` first is all they need |

## Nothing lost, or little: left as it is

| What of Flow's | Why it's left |
|---|---|
| The presses of button 1 and 2 (Shift, Ctrl, Alt) | An error there is noted, and they keep what they had; the key goes on |
| Any of the buttons in a fight | The game lets nobody change a key in a fight: it keeps what the pull gave it, and is yours after the fight if it has fallen back |
| The button laid over Flow's own links and crafts (`MapOpen.lua`, `CraftForm.lua`, `ClickOpen.lua`) | An error as the mouse leaves could leave an unseen button on that spot until the mouse is on another link. Small, not seen so far |
| Flow Seller, Flow Banker, Flow Auctions | The game's window stays open beside them |
| Accepting and handing in quests, invites, escorts | The game's window is closed only by the answer itself; an error leaves it up to click |
| Flow Quest Log, Flow Router, Flow Dungeon Map, Flow's buttons on the game's windows | Beside the game's, never in place of them |
| Tooltips, bag marks, the map's and minimap's icons | Lines and marks are added; the game's text and icons stay |
| Flow Buffs, Flow Cooldowns, Flow Meters, cast bars on unit frames and nameplates | They hide nothing of the game's |
| Tab after `/flow` (`TabComplete.lua`) | The game's own Tab runs first; an error only leaves the word unfinished |
| Links in chat (`ChatCopy.lua`) | Guarded already: the line shows as the game wrote it |
| Flow Edit Mode, the menu | They let clicks through; the menu's catcher puts itself away when the menu isn't there |
| Questie's tracker and map icons, switched off in Flow Settings | Another add-on's own setting, chosen by you; its options bring them back |
| The game's settings changed from Flow Setup, the camera, chat, nameplates | Your choice, as if set in the game's options: an error takes nothing away |
| Flow switched off, or not loading at all, with "Leave junk behind" on | The game's Auto Loot stays off, since nothing of Flow's runs to put it back. Turn it on in the game's options |
