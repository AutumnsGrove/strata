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

## S4 — Put it away

**2026-12-30, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded). The capture run uses
its own throwaway worlds folder (`user://capture_worlds`) and settings file, and wipes them at the
end, so real saves are never touched. Also checked: `make check` green, `make validate` valid and
clean, warm-up 60 frames in 0.98 s (61 fps). The capture log printed `reloaded 6 edits` when
"Strata Demo" was loaded back from the list.

| Shot | What it shows |
|---|---|
| `s4-new-world.png` | The world list at launch: "Strata — worlds" title, the empty list message "No worlds yet — create one on the right.", and the New world form filled in — Name "Strata Demo", Seed 2, Terrain Rolling hills, Mode Creative, Keep inventory unchecked, Create world. |
| `s4-spawn.png` | The created world at spawn, facing the lake, with the hotbar and the held grass block in the corner — the same seed 2 world as S3, now loaded from its folder. |
| `s4-edits.png` | Edits in the world: a cobble-and-wood stack with a sand block beside spawn and a hole broken into the hillside; cobble selected and shown in hand. Re-captured after the cobblestone redraw (D94): the stack and the held block show irregular grey stones with dark mortar gaps instead of the old brick pattern. |
| `s4-world-list.png` | The list after saving: two rows, "Quarry — seed 7, creative" and "Strata Demo — seed 2, creative", each with Load and Delete, and the form cleared for the next world. |
| `s4-reloaded.png` | "Strata Demo" loaded back from the list: the cobble stack, wood and the broken hole are still there, replayed from the six edits in `edits.bin` (and the player back at spawn with the default hotbar). |

**Verdict (2026-12-30, D93):** "these look really good!" — accepted, with the cobblestone
redrawn after Rig's MAI stone reference (D94) and re-captured.

## S6 — One connected system (water)

**2026-12-30, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded, own throwaway worlds
folder). The capture creates a "Water Works" world (seed 2), builds a cobble gutter and a walled
basin in the sky and a cobble channel, places a water source in each, and runs the water
simulation to rest with `World.tick_water()`. Also checked: `make check` green, `make validate`
valid and clean. The capture script selects the water slot so the held-item preview shows water.

| Shot | What it shows |
|---|---|
| `s6-waterfall.png` | A cobble gutter high in the sky pouring a translucent blue column into a walled cobble basin over the lake; you can see the cobble rim and the water surface stepped down inside the basin, with the terrain and lake behind. Re-captured after D103: the column meets the pool at the landing with no gap on the cobble floor. |
| `s6-levels.png` | A 12-block cobble channel seen from above: the water surface runs along the trough and slopes down level by level from the source end to the dry end. |
| `s6-flow.png` | First person at the foot of the waterfall inside the basin: the translucent falling column, the water spreading across the cobble floor with smooth slopes at the edges, and a water block in hand. |

**Verdict (2026-12-30, D104):** "u fixed it ! nice work" — accepted after the look pass (D102)
and the landing fix (D103).

## S7 — Dimensions

**2026-12-30, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded, own throwaway worlds
folder, view distance 4 for the capture). The capture creates a "Ruin Walk" world (seed 2), puts a
board of the four new tiles on the hill near spawn, builds an unlit 4×5 portal frame by hand near
spawn, ignites it through `WorldInteraction.place_selected()` with dark brick selected, steps into
the portal and arrives in the dark dimension at the same x/z, then flies to a ruined plain cell
12×13 with a portal frame and a machine. Also checked: `make check` green (30 tests),
`make validate` valid and clean.

| Shot | What it shows |
|---|---|
| `s7-tiles.png` | The four new tiles in daylight on the grass slope: dark brick with mortar courses, dark metal riveted plates, the glowing violet swirl of the portal block, and the machine casing with amber lights. |
| `s7-portal-unlit.png` | A hand-built 4×5 frame standing on the hill near spawn with dark metal corner blocks and a clear 2×3 opening, dark brick in hand, HUD reading "Overworld". |
| `s7-portal-lit.png` | The same frame after right-clicking inside while holding dark brick: the opening is filled with the glowing portal swirl. |
| `s7-dark-arrival.png` | First person after stepping through: The Dark at the same x/z, standing in front of the auto-built arrival frame (brick ring, metal corners, lit portal), dark plain and distant ruins under the dim cold glow and fog, HUD reading "The Dark". |
| `s7-dark-ruins.png` | A ruin of the dark plain from outside: broken roofless walls of dark brick with metal bands and pillars, a standing unlit 4×5 frame, gently rolling stone and paving under a near-black sky. |
| `s7-dark-room.png` | Inside the ruin: the unlit portal frame on the wall and a machine block with its amber lights in the foreground, more broken walls and pillars in the fog behind. |
| `s7-dark-machine.png` | A closer look at the machine stack in the dark ruins, amber lights reading against the dark casing, statuesque broken walls around it. |

**Verdict (2026-12-30, D108):** "theres like a structure and everything! wow! ok so lets confirm
all of these are good shots. its very dark and moody in the dark dimension. big fan of this."
Accepted as-is; she also flagged the idea of developing villages on a structure system later.

## S8 — Structures and villages

**2026-12-31, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded, own throwaway worlds
folder, view distance 4 for the capture; warm-up 60 frames in 1.0 s at ~59 fps). The capture creates
a "Village Walk" world (seed 7): a board of the two new village tiles near spawn, the nearest
crossroads village (cell 0, 1) photographed down the path lane, from the air, at one of its houses
and at the open well; then the camera dips below the lake surface for the underwater look; then a
portal near spawn is ignited and stepped through to The Dark to show the template-built ruins.
Also checked: `make check` green (35 tests), `make validate` valid and clean.

| Shot | What it shows |
|---|---|
| `s8-tiles.png` | The two new village tiles on a board in daylight: planks (staggered warm boards) and path (packed tan dirt) beside cobble and wood for context. |
| `s8-village-lane.png` | Eye level down the 2-wide path lane toward a crossroads village: cobble-based houses with plank walls, wood corner posts, tall window openings and plank gable roofs with one-block eaves and cobble chimneys, the lane running under the eaves. |
| `s8-village-overview.png` | From the air above the crossroads: the two 2-wide path lanes crossing in a plus, the 5×5 path plaza with its open cobble well, four-quadrant houses with stepped gable roofs and chimneys, coast and trees around. |
| `s8-house.png` | A house from above: the stepped plank gable roof with its wood ridge cap and the cobble chimney standing above it, eaves overhanging the walls. |
| `s8-well.png` | The open village well: a 3×3 cobble basin with a visible water source in the middle, standing in its path plaza off the cross lane. |
| `s8-underwater.png` | The camera below the lake surface: the whole view fogs to blue-green with the screen tint, the lakebed and slopes fading into teal, no blue sky. |
| `s8-dark-arrival.png` | Stepping through a built portal into The Dark at the same x/z: the arrival frame and the dark ruined plain as before. |
| `s8-dark-ruins.png` | A template-built portal ruin of the dark plain from outside: dark brick and metal walls with broken tops and pillars, the unlit 4×5 frame standing inside. |
| `s8-dark-room.png` | Inside that ruin, facing the unlit portal frame close up in the dim cold glow. |
| `s8-dark-machine.png` | Inside a machine ruin: the stacked machine's amber lights against the dark casing, broken walls around. |

**Verdict (2026-12-31, D113):** "looks good looks good" — accepted: the redesigned village,
the open well, the swimming/underwater look and the template-built dark ruins all confirmed.

## S9 — Survival pass, first slice: items, inventory and the mode switch

**2026-12-31, 1280×720, Godot 4.7.2 Metal Forward+ on Apple M2.**

Command: `godot --path . --script res://tools/capture.gd` (windowed, bounded, own throwaway worlds
folder, view distance 4). The capture sets Mode to Survival on the world list, creates the world
as creative, takes the creative HUD at spawn, toggles to survival with M, adds trees of stacks to
the inventory, looks down, breaks a grass block through `WorldInteraction.break_targeted()` (the
drop lands as `grass x13`), selects the dirt slot, captures the survival HUD, places the grass
back through `place_selected()` (the stack drops back to `x12`), opens the inventory panel with E,
closes it and presses Escape for the pause screen, resumes, toggles back to creative and runs the S8
village, water and dark-dimension shots unchanged.
Also checked: `make check` green (37 test files, up from 35 with the three new item, inventory and
mode tests and the retired hotbar test), `make validate` valid and clean.

| Shot | What it shows |
|---|---|
| `s9-world-list.png` | The New world form with Mode set to Survival (the option that was "(later)" is now a real choice) beside the still-disabled Cliffs terrain. |
| `s9-creative.png` | Creative at spawn: the mode label reads "Creative" under "Overworld", the hotbar shows the nine classic slots by name with no counts, and the held grass block sits lower right. |
| `s9-survival.png` | After M switches to survival and a grass block is broken: the label reads "Survival", every hotbar slot shows its stack (`grass x13`, `dirt x1`, `cobble x7`, `sand x41`, `planks x34`), the broken block is gone from the ground and slot 2 dirt is selected with its held block. |
| `s9-inventory.png` | E in survival opens the Minecraft-style inventory panel (D117): a beveled light-grey panel with three rows of inset dark-grey pack slots (`10 path x20`, `11 machine x3`, counts only above one) over a gap and the nine-slot hotbar row holding the 16×16 block icons and counts, the selected grass slot framed in white, and the bottom HUD bar hidden behind the panel. |
| `s9-pause.png` | Escape in the running survival world opens the Game Menu (D118): the world dimmed behind a centered "Game Menu" title and three grey beveled buttons — Back to Game, Save and Return to World List, Quit to Desktop — with the scene tree paused. |

**Verdict (2027-01-01, D118–D120):** after the Minecraft-style inventory panel, the Escape pause
screen, the raised jump and UI scaling she said "yes this looks good! properly scales, jumping
feels better." Accepted — inventory, mode switch, pause screen, jump and fullscreen UI scaling
all confirmed in her own hands.
