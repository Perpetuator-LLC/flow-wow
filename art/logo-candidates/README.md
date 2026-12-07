# Flow logo candidates (not loaded by the game)

**Picked (0.35.827): 4, three currents.** It's `Modules\Nav\Art\FlowLogo.tga` (the middle 88%
cropped, shrunk to 64x64), used through `ns.theme.LOGO`.

Four AI-made candidates for a Flow logo, made 2026-12-07 for the round Flow button on the world
map (0.35.816). Nothing here is listed in `Flow.toc` and `tools\package.ps1` doesn't pack `art/`,
so the game never sees these files. `preview.png` shows each one cropped to a circle in a gold ring
at 64, 32 and 24 px (the map button is about 28 px).

| File | Idea | At 32 px |
|---|---|---|
| `1-golden-path.png` | A golden S-shaped path ending in an arrow | Reads, but the arrowhead is cut by the circle |
| `2-gold-river.png` | A river of molten gold ending in an arrow | Busy: the splashes turn to noise |
| `3-compass-arrow.png` | A brass compass rose with a curved gold arrow | Reads as a compass; the arrow gets lost |
| `4-three-currents.png` | Three flowing ribbons meeting in one arrow | The clearest small; fits inside the ring |

## The prompts (generic, nothing about any player)

1. A square fantasy video game ability icon, painted in the style of classic 2000s MMORPG inventory
   icons: hand-painted, rich texture, dramatic lighting. Subject: a single bold flowing golden path
   that sweeps in an S-curve from the lower left to the upper right and ends in a sharp arrowhead,
   like a glowing trail across dark parchment. Warm gold and amber-orange glow on a deep dark-brown to
   black background. Simple, strong silhouette with high contrast, so it still reads clearly when
   shrunk to 32 pixels and cropped to a circle. Centered composition, the motif fills about 70% of
   the frame. No text, no letters, no border, no frame.
2. The same style, a stylised river of liquid molten gold flowing in a smooth curve, its leading end
   an arrow pointing up and to the right, sparkles along the current; gold, orange and amber on
   near-black blue-grey.
3. The same style, a brass compass rose seen from above, its north needle replaced by a bold curved
   golden arrow glowing orange at its tip; gold, bronze and orange on dark charcoal.
4. A minimal square emblem in the same style: three parallel flowing ribbons of light (gold, amber,
   orange) curving together like wind or water currents and converging into a single sharp arrow
   point at the upper right, on a dark deep-brown background with a faint warm glow. Very bold
   shapes, few details. No text, no border, no frame.

For a better small icon from any image AI, add: "flat background, at most two shapes, the arrow
well inside the middle 70% so a circular crop keeps it".

## From a picked image to Flow's texture

1. Crop it square, the motif inside the middle 70% (the ring covers the edge), and shrink it to
   **64x64** (a power of two, as WoW needs).
2. Save it as a 32-bit **`.tga` with alpha** (uncompressed, origin bottom left), for example
   `Modules\Nav\Art\FlowLogo.tga` beside `ArrowBody.tga`. `tools\make-*-art.py` show how Flow's other
   textures are written; Paint.NET or GIMP also export TGA.
3. Use it as `"Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\FlowLogo"` (doubled backslashes, no
   extension; run `tools\check-paths.ps1`):
   - the world map's Flow button: `ns.mapButton.ICON` in `Modules\Nav\MapButton.lua` (one line);
   - the minimap button (Flow Improvements' spyglass, `Modules\Advisor\Advisor.lua`);
   - title bars: the icon argument of `ns.theme:TitleBar(...)` for the Flow Tracker and Flow Router
     (the other views keep their own icons);
   - the add-on list: `## IconTexture:` in `Flow.toc`.
4. `/reload` loads a new texture file too.
