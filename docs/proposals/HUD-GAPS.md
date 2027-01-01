# What Flow puts on the screen, and what was missing

"Are there any other features like this we are missing?" (1 January 2027, after the bar of a batch, which had no handle.) Everything Flow shows while you
play that isn't a window you open, read in the code of 26.53.292. Nothing here has been tried in the game. The full list, by frame, is
[`Modules/Tests/ScreenPieces.lua`](../../Modules/Tests/ScreenPieces.lua): a new piece without a line there fails lint, one without the handle it claims fails a self-test.

## Closed in 26.53.293

| What | Was | Now |
|---|---|---|
| A new spell (Flow Spells) | Moved with Ctrl, not kept | Handle, place kept |
| A zone you haven't picked | Ctrl only, not in Flow Edit Mode | Handle |
| Flow Dungeon Reminder | Ctrl only, no size | Handle, size |
| Flow Boss Drops | Fixed | Handle, size |
| Profession reminder | Fixed | Handle, size |
| A party route shared, and "join them?" | Fixed | Handle, size |
| Flow Meters | No handle while alone | They stand in Flow Edit Mode while they're on |
| Flow Tracker | Dragged by its handle, the place wasn't kept | Kept |
| Flow Tracker, arrow, meters, the seven cards | No way back | "Back to its first place" in Flow HUD |

## Has all it needs

Buttons 1 to 4, Flow Cooldowns, Flow Buffs, Flow Cast Bar, Flow Crafting Bar, Flow Unit Frames: a handle, and a tab in Flow HUD. Flow Top Bar: a handle while it's free and unlocked.

## Left, with a recommendation

| What | Missing | Recommendation |
|---|---|---|
| The arrow | No sample: without a step there is no handle | Show a made-up step in Flow Edit Mode. Its own small change: many things read the arrow's step |
| Flow Look's button | No sample, no way back to its first place | Add both. It's a secure button, so only out of a fight |
| Flow Cooldowns | No "Back to its first place" | Add it to its tab |
| The two party cards | No switch | One tick, "Ask about a party's route", on the Flow Tracker's menu |
| Status icons above button 1 | Follow the button; no size of their own | Leave |
| A quicker route, the dungeon badge, quest items | Hang on the Flow Tracker or the arrow | Leave: they go where it goes |
| "Share what Flow learns?" | Fixed | Leave: asked once |
| On the minimap's rim, on a game window, at the mouse, gone in a moment | No handle | Leave: they belong where they are |
