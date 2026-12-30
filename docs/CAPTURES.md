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
