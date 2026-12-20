# PixelLab prompts: enemy part kit

Parts for the procedural enemy generator. The generator assembles them by seed, mirrors the paired
ones, recolours them for the planet, and redraws the outline and lighting where parts meet. So
**every part has to follow the same rules**, or they won't fit together.

Start with the **pilot** (kit S, 4–6 of each part). I'll build the assembler on those; then we see
whether the results are good before you make the rest.

## 1. Rules for every part

| Rule                                                                                                                               | Why                                                                                                                            |
| ---------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| **Top-down, enemy facing DOWN** (front or nose at the bottom of the image).                                                        | Arkerion's enemies fly down the screen. Flipping later would put the light on the wrong side.                                  |
| **Light from the top-left.**                                                                                                       | Matches Arkerion; parts lit differently look pasted on.                                                                        |
| **Transparent background, one object, centred.**                                                                                   | I cut each part by its pixels.                                                                                                 |
| **Dark 1-pixel outline, hard pixels, no anti-aliasing, no soft glow halos.**                                                       | Half-transparent pixels can't be recoloured or joined cleanly.                                                                 |
| **Colours: dark gunmetal greys + glowing parts in pure CYAN + organic or crystal parts in MAGENTA. No other strong colours.**      | I recolour cyan to the planet's accent and magenta to the second accent. Any other colour would stay as it is on every planet. |
| **Draw at the final size** (the canvas sizes below). Don't upscale or downscale afterwards.                                        | Every part must have the same pixel size, or they won't match.                                                                 |
| **Paired parts (marked L): draw only the LEFT one, with its root (where it joins the body) touching the RIGHT edge of the image.** | I mirror it for the right side and attach it at that edge.                                                                     |
| **Centre parts (marked C): draw them symmetric left-to-right.**                                                                    | They sit on the middle line.                                                                                                   |

**Style reference:** if you use PixelLab's style image, give it one of your Arkerion enemy sprites
(a 64 px regular for kit S, a 128 px elite for kit L). Copy **outline, shading and detail**, but
**not colour**, so the cyan/magenta rule holds.

**If a size isn't allowed** (PixelLab's minimum side is 16 px, and some tools only do squares):
use a square canvas with the larger side. I crop each part to its drawn pixels, so empty space
doesn't matter. What matters is that the _drawn_ part is about the size given.

## 2. Style block (put this in front of every prompt)

> top-down pixel art sprite part for a vertical space shooter enemy, viewed from directly above,
> facing downward with the front at the bottom of the image, light from the top-left, crisp dark
> 1-pixel outline, hard pixels, no anti-aliasing, transparent background, single object, dark
> gunmetal grey metal with panel lines and small rivets, glowing parts in pure cyan, organic and
> crystal parts in magenta, no other colours, no text, no shadow on the ground

## 3. Kit S: parts for the 64 px regular enemies

Canvas sizes are width × height in pixels.

| #   | Part                 | Side | Canvas | Pilot | Full | Prompt (after the style block)                                                                                                                                                                          |
| --- | -------------------- | ---- | ------ | ----- | ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| S1  | Mechanical hull      | C    | 48×56  | 10    | 20   | `armoured spaceship main body, <SHAPE>, front at the bottom, engine end at the top, symmetric, layered hull plates, small cyan light strips`: one shape per batch, see the list below                   |
| S2  | Organic body         | C    | 48×48  | 6     | 16   | `alien creature body seen from above, beetle carapace / jellyfish dome / armoured shell, symmetric, segmented plates, one glowing cyan eye or core` (make some of each kind)                            |
| S3  | Wing                 | L    | 24×32  | 6     | 16   | `left wing of a spaceship, swept back, armoured panels, cyan light strip along the edge, root touching the right edge of the image` (also: delta wing, blade fin, insect wing, crystal wing in magenta) |
| S4  | Engine pod           | L    | 16×24  | 4     | 10   | `small thruster pod, cylinder seen from above, glowing cyan exhaust at the TOP end, metal bands, root touching the right edge`                                                                          |
| S5  | Weapon               | L    | 16×24  | 4     | 10   | `small cannon barrel pointing DOWN, glowing cyan muzzle at the bottom, mounted on a bracket that touches the right edge of the image` (also: twin barrels, plasma emitter, missile pod)                 |
| S6  | Claw / mandible      | L    | 16×24  | 4     | 10   | `alien claw or mandible pointing down and slightly inward, chitin plates, root touching the right edge of the image`                                                                                    |
| S7  | Tentacle             | L    | 16×32  | 4     | 8    | `alien tentacle in magenta curling outward and down, segmented, glowing cyan tip, root touching the right edge of the image`                                                                            |
| S8  | Core / eye / cockpit | C    | 16×16  | 6     | 16   | `round glowing cyan energy core in a metal socket` (also: alien eye, glass cockpit dome, reactor grill)                                                                                                 |
| S9  | Spike / shard        | L    | 16×16  | 4     | 10   | `metal spike pointing outward and down, root touching the right edge` (also: magenta crystal shard)                                                                                                     |
| S10 | Armour plate         | L    | 16×16  | 4     | 10   | `armour shoulder plate, bevelled metal with rivets, root touching the right edge`                                                                                                                       |

**Pilot: 52 parts. Full kit S: about 125.**

**S1 shapes.** The hull is the enemy's silhouette, so it must vary most. Don't run one prompt many
times: PixelLab then makes the same dart again and again. Put one of these in `<SHAPE>` per batch
and make 1–2 of each:

- `wide arrowhead body with short built-in wing roots`
- `hammerhead body with a wide flat bar at the front`
- `forked body with two prongs at the front`
- `round disc body with a short pointed nose`
- `crescent / horseshoe body open toward the front`
- `heavy block body with a thick armoured front`
- `diamond body with sharp side corners`
- `ring body with a pod in the centre`
- `segmented body like an insect thorax, three sections`
- `slim needle body` (what you have now: keep only 2)

The 48×56 canvas is the _largest_ a hull may be. Most should fill 32–48 px wide, so wings and pods
still have room in the 64 px frame.

## 4. Kit L: parts for the 128 px elites and mini-bosses

The same parts, drawn at twice the size with more detail. Don't just upscale kit S: Arkerion's
128 px art has finer pixels, not bigger ones. Use the same prompts with these canvases, adding
`highly detailed, many small panels` to the style block.

| #   | Part                  | Side | Canvas | Full |
| --- | --------------------- | ---- | ------ | ---- |
| L1  | Mechanical hull       | C    | 96×112 | 12   |
| L2  | Organic body          | C    | 96×96  | 12   |
| L3  | Wing                  | L    | 48×64  | 12   |
| L4  | Engine pod            | L    | 24×48  | 8    |
| L5  | Weapon                | L    | 24×48  | 8    |
| L6  | Claw / mandible       | L    | 32×48  | 8    |
| L7  | Tentacle              | L    | 32×64  | 6    |
| L8  | Core / eye / cockpit  | C    | 32×32  | 12   |
| L9  | Spike / shard         | L    | 32×32  | 8    |
| L10 | Armour plate          | L    | 32×32  | 8    |
| L11 | Mini-boss centrepiece | C    | 96×96  | 8    |

L11 prompt: `large boss core body seen from above, symmetric, saucer / armoured sphere / giant
alien creature / carrier hull, many panels, big glowing cyan centre` (two of each kind).

**Full kit L: about 100.**

## 5. Files

Save each part as PNG, named by part number and a running count:

```
part_library/S/S1_hull_01.png
part_library/S/S3_wing_04.png
part_library/L/L11_centre_02.png
```

Keep what PixelLab gives you, even near-misses: I can filter by alpha, colours and size, and
sort out what doesn't fit.
