# Captures

Captures are evidence that a rung was driven windowed, not just tested headless. The PNGs live in
`screenshots/` (gitignored) and are never compared in CI; this file records what was run and what it
looked like on the machine that drew it.

## S1 — One textured block

**2026-12-29, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded — quits after the last
shot). Also checked: `make check` green, `make validate` valid and clean, `godot --path . --quit-after 3`
boots the real main scene with no errors.

| Shot | What it shows |
|---|---|
| `s1-first-person.png` | One grass block floating in clear blue sky, viewed from a flying first-person camera. The 16×16 tiles are crisp under nearest filtering: bright green top with a ragged green fringe over brown dirt sides. Shaded faces stay readable brown, not black. |
| `s1-third-person.png` | Third-person camera behind the box body standing on the block at spawn: skin-toned head, blue shirt, dark trousers, a soft shadow at the feet on the grass top. Pale horizon band between blue sky and blue lower hemisphere. |
| `s1-sun.png` | Low first-person view looking up at the block with the sun disc over it: warm bright daylight, saturated grass green, readable dirt sides. |
| `s1-night.png` | The same view at midnight: dark blue sky, no sun, the block still readable under moon and night ambient light. |

**Verdict (2026-12-29, D54):** accepted as-is — "once we are done here.... lets merge in and write a handoff for next session. we are done coding for today."

## S2 — One chunk

**2026-12-29, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded — quits after the last
shot). Also checked: `make check` green, `make validate` valid and clean, and a warm-up of 60
frames in 0.98 s (61 fps) before the shots. The tile board in `s2-tiles.png` is a capture-only prop
built by the capture script; it is not in the scene.

| Shot | What it shows |
|---|---|
| `s2-spawn.png` | First person at spawn on the hill: crisp grass tops stepping up toward the peak, grass_side fringes over brown dirt cliffs, soft sun shadows on the grass, blue sky. The column edge falls away into sky on the right — one chunk alone. |
| `s2-third-person.png` | Third-person camera behind the box body standing on the hill edge, hill and sky behind. |
| `s2-edge.png` | The column from outside: a 16×16 pillar of speckled grey stone from the world floor, three dirt layers and a grass cap stepping over the hill. Reads as one honest chunk column. |
| `s2-tiles.png` | The six new tiles on a floating board over the hill: blue water with light ripples, speckled green leaves, brown bark streaks on wood, pale sand, grey cobble with dark mortar lines, speckled stone. |
| `s2-night.png` | The same hill at midnight: dark blue sky, readable greens and browns under moon and night ambient light. |

**Verdict (2026-12-29, D63):** accepted as-is — "it all looks good!! unique artstyle. i like it".

## S3 — A world that connects

**2026-12-30, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded — quits after the last
shot). Also checked: `make check` green, `make validate` valid and clean. Seed 2, view distance 8
(D40): 197 views and 245 data chunks once streamed in. Re-captured after D80/D81: warm-up 60 frames
in 1.18 s (51 fps) with views built a section at a time, and walking 10 s at 5 m/s averaged 56.5 fps
with a worst frame of 47 ms. The cobble/wood/sand stack in `s3-edit.png` is placed by the capture
script through `World.set_block`.

| Shot | What it shows |
|---|---|
| `s3-spawn.png` | First person at spawn facing the lake: grass underfoot, a tree-shaded hillside on the left, sand shore and blue lake ahead, small sandy islands with trees, terraced green hills on the far shore, the hotbar along the bottom with slot 1 marked. |
| `s3-vista.png` | Flying above the hills looking out over rolling green terraces, scattered oak-style trees, a lake with a sand rim on the right and blue sky to the horizon — the seeded world reads as connected terrain with no chunk seams. |
| `s3-lake.png` | Standing on the sand shore looking across the lake: flat blue water surface, pale sand beach and terraced grass hills behind. |
| `s3-tree.png` | The hillside above the lake: scattered trees with brown trunks and dark green canopies, stepped grass and dirt terraces, sand shore and water with small islands on the right. |
| `s3-edit.png` | Edits in the world: a hole broken into the hillside and a cobble-and-wood stack with a sand block placed beside spawn; the hotbar shows slot 4 (cobble) selected. |
| `s3-palette.png` | The palette open over the same view: "Block palette — Esc to close", the search field with "sto", a single "stone" button, and the hotbar behind it. |
| `s3-held.png` | First person with cobble selected: the held-item preview, a small cobble cube in the lower-right corner just above the hotbar, tilted to show its top and two sides. |
| `s3-night.png` | The same hills at midnight: dark blue sky, greens and browns still readable under moon and night ambient light, the placed stack visible. |

**Verdict (2026-12-30, D78):** "looks great! very interesting world." — accepted, with the
held-item preview (D81) and smoother streaming (D80) added on her ask and re-captured.
