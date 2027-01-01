# Decisions

New decisions are appended. An old entry is never edited; if one changes, a new entry says so and
supersedes it. `[proposed]` marks a call the agent made that Autumn has not ruled on yet.

## D1 — Strata is its own repo, not a Rig sandbox

**2026-12-29.** Strata is a standalone public repository (`AutumnsGrove/strata`) at
`~/Documents/Projects/strata`, with its own docs, rules and history. It is a practice ground for
making a game, not a Rig sandbox and not part of Rig. Rig declined voxel terrain on purpose (Rig D44),
so keeping Strata separate stops practice from looking like a proposal.

## D2 — Godot 4.7.2 with GDScript

**2026-12-29.** The voxel testbed is built in Godot 4.7.2 with GDScript. The reasoning:

- The agent loop is already proven on Godot in Rig: text scenes and scripts, `gda` static validation
  and headless preflight, headless `SceneTree` tests, windowed captures.
- GDScript is the path the agent tooling can close a loop on (Rig TECH.md §4). No build step, no C#.
- Everything learned transfers directly back to Rig: scene structure, signals, physics layers, input,
  saving, camera.

Considered and not chosen:

- **Pure Rust** (wgpu or Bevy): the better project if the point were learning renderer/engine
  internals, but weeks of renderer, input, physics and UI work before the first block is placed.
- **Go**: no mature 3D game engine (Ebitengine is 2D, G3N is immature). Genuinely good for a headless
  authoritative server if Strata ever grows multiplayer, but wrong for the client.

## D3 — House repo standards apply; the web-service stages do not

**2026-12-29.** `homelab/docs/project-start.md` is the house standard. Strata keeps its repo rules:
`PLAN.md` as source of truth, decisions log, required docs, Conventional Commits, one branch per piece
with a pull request, commit often, docs in the same commit as code, tests first, public-repo rules,
gitleaks, SHA-pinned actions, pi-review, she/her, `Autumn Brown <autumn@grove.place>`, clean tree.

It skips the stages that exist for a service on the potato: Docker, GHCR, compose, watcher, systemd,
Meridian, health checks, backups, port allocation, Tailscale, Host/Origin guards, SQLite, SvelteKit and
the house web style. Strata has no server, no deploy and no accounts. A future multiplayer server
reopens exposure and identity as a new decision.

## D4 — Headless checks gate; a driven window is the verdict

**2026-12-29.** `[proposed]` Every system gets a headless `SceneTree` test under `tests/`, run by
`make test` / `make check`. gda validate/preflight is an extra local check. But no rung is done on
headless output alone: it is driven windowed, captured at 1:1 into `screenshots/` (gitignored), and
where it answers a look or feel question, Autumn's verdict is the gate. Screenshot baselines never run
in CI.

## D5 — The ladder: S0 to S6

**2026-12-29.** `[proposed]` The ladder in `PLAN.md`: S0 skeleton, S1 one textured block, S2 one chunk
(data + meshing), S3 connected world (seeded generation, seams, break/place), S4 save/load, S5
streaming, S6 one connected system. Each rung leaves a contained environment a test can build. The
rungs and their order are Autumn's to change.

## D6 — World data is pure and seeded

**2026-12-29.** `[proposed]` Chunk data, meshing, generation and the save codec are functions over data
with no node or tree dependency, and generation takes its seed from the caller. Nodes render what they
produce. This is what makes a chunk — or a fixed arena — a contained environment that tests and demos
can construct without a window.

## D7 — The look is native-resolution 3D

**2026-12-29.** Autumn's call from the first Q&A. The world renders at native window resolution with
16×16 pixel textures and nearest filtering — the classic crisp-voxel read, not a low-resolution
integer-scaled canvas. A viewport resolution or pixel scale can be revisited if the look wants it.

## D8 — Creative first, survival after

**2026-12-29.** Autumn's call. Phase one is a creative sandbox: walk and fly toggle, instant break and
place, unlimited blocks. Survival comes after and is meant to be fully featured — mobs, hunger, and
lots of mechanics (her words). Nothing in the creative build may assume survival is absent forever:
world data stays separate from the body and its verbs.

## D9 — Connectivity means seamless chunks first, dimensions later

**2026-12-29.** Autumn's call. The first meaning of "connected world" is clean chunks: they join with
no holes and no doubled faces, and you cross boundaries without noticing. Her addition: the world has
**different dimensions**. They come after the terrain connects; D12 covers their shape.

## D10 — Textures are authored as text grids and baked to PNG

**2026-12-29.** Autumn's call. Each block texture is a readable text grid committed in the repo and
baked to a PNG by a small tool, so an agent or a person can review the tile in a diff and redraw it
without an image editor. It is the same reviewable-pixel method the Rig sandboxes used.

## D11 — The world is an open seeded world

**2026-12-29.** Autumn's call. Chunks generate around the player from a seed and the world can be
roamed and extended. Fixed test worlds (a single chunk, a small arena) are still built in code and in
`tests/` fixtures as contained environments — that is the testing method, not the product world.

## D12 — Two portals first, more dimensions as data later

**2026-12-29.** Autumn's call. The first two dimensions are the overworld and one dark, hazardous
dimension, joined by a portal structure that links matching coordinates. A dimension table grows later:
adding a dimension is a data record plus a generator, not a new engine.

## D13 — The survival wishlist is all five groups

**2026-12-29.** Autumn picked every group as eventual survival scope: mobs, hunger and health,
crafting and tools, world mechanics (water flow, falling blocks, farming, signals/machines), and
day/night, light and weather. The order they arrive in is a later decision, slice by slice; "lots and
lots of mechanics" is the point.

## D14 — Classic earth blocks first

**2026-12-29.** Autumn's call. The first block set is the classic terrain set: grass, dirt, stone,
cobble, sand, wood, leaves and water. Salvage/industrial blocks are not in the first table; they can
join when a slice wants them.

## D15 — Bright classic daylight

**2026-12-29.** Autumn's call. The world's first mood is bright classic daylight: saturated grass
green, blue sky, warm sun, soft shadows. Dusk, weather and darker moods belong to their own slices.

## D16 — Multiplayer is a dedicated server, far out, hosted like Outpost

**2026-12-29.** Autumn's answer, with her note that it comes far out: Strata will eventually have a
dedicated server with a networking client, hosted the way Outpost does it — rent a server per session,
keep the world saved off-box, tear the server down when nobody is playing. Nothing netcode-shaped is
built now. The preparation that costs nothing is D6: world data stays pure and seeded so a headless
world can run without a window.

## D17 — First person by default, with a third-person toggle

**2026-12-29.** Autumn's call. The game opens first person on foot, mouse look, with a fly toggle in
creative. A key (V, as in Rig) toggles a third-person camera behind the body. Both views exist from S1.

## D18 — Rolling hills and caves, with the dramatic terrain as an option

**2026-12-29.** Autumn's call, with her note "options for both 1 and 2". The default generator is
rolling hills, caves, lakes and scattered trees. Cliffs and floating islands exist as a second terrain
option chosen when a world is made — terrain style is a setting on the world, not two code paths that
fight.

## D19 — Day/night starts early

**2026-12-29.** Autumn's call. A moving sun and sky from the creative build onward, so light and
shadow matter while building. Time-of-day control can join later; the cycle itself is not deferred to
survival.

## D20 — The dedicated server is Godot, headless

**2026-12-29.** Autumn's call for the far-out server in D16: the same Godot project runs headless on
the rented box and clients connect to it (ENet or WebSocket). One GDScript world simulation, not a
second implementation in Go or Rust. It stays far out; only the pure world data of D6 is built for it
now.

## D21 — The first neighbour system is water

**2026-12-29.** Autumn's call. The first system that proves blocks affect their neighbours is water
flow: sources, levels, falling and spreading. S6 is scoped by this; falling blocks, signals, machines
and farming follow as later rungs.

## D22 — Survival starts with inventory, crafting and tools

**2026-12-29.** Autumn's call. After the creative build is done, the first survival group is the
classic loop: gather blocks, craft planks, a workbench and tools, then stone tools. It gives every
other survival system something to feed before hunger or mobs arrive.

## D23 — The first mobs are a pair: one passive, one hostile

**2026-12-29.** Autumn's call. The creature system first proves itself with one passive creature
(wanders, eats, drops food) and one hostile (spawns in the dark, chases, hits). A creature type is data
plus a script from the start, so more are added without a new system.

## D24 — Crafting is classic grids with recipe hints

**2026-12-29.** Autumn's call. A 2×2 grid in the inventory and a 3×3 grid at a workbench, with a
recipe hint panel that shows the available shapes. No recipe-menu shortcut by default.

## D25 — Death drops the inventory at the spot; respawn at spawn

**2026-12-29.** Autumn's call. On death, the inventory drops where you fell and can be picked back up;
you respawn at the world spawn. A per-world keep-inventory option exists for gentler worlds.

## D26 — The dark dimension is ruins and salvage

**2026-12-29.** Autumn's call. The other half of D12 is a ruined place: broken structures, metal and
brick, old machines, quiet and wrong. It has no natural daylight.

## D27 — Portals are built frames that are lit

**2026-12-29.** Autumn's call. You build a frame from a set block (dark brick or metal), ignite or
activate the inside, step in, and arrive at the same x/z in the other dimension. The frame can be any
size above a minimum; the dark dimension's ruin structures can also contain one.

## D28 — Worlds are picked and made on a world list screen

**2026-12-29.** Autumn's call. A world list screen creates a world (name, seed, terrain style, mode,
keep inventory), loads or deletes one. Autosave and save on quit. One world folder under `user://worlds/`
per world.

## D29 — Creative block picking is a hotbar plus a palette

**2026-12-29.** Autumn's call. Nine hotbar slots (keys 1–9, mouse wheel cycles) and E opens a searchable
block palette to assign a block to the current slot. Classic and quick.

## D30 — Sound effects and music arrive early; music is written as code

**2026-12-29.** Autumn's call. Positional break/place/step/hit/splash effects and music both arrive
early, not as late polish. The music is written in a music-as-code language and rendered for the game
— which language is a follow-up answer (see D32).

## D31 — The day/night cycle is the classic length

**2026-12-29.** Autumn's call. About 10 minutes of day and 7 minutes of night, roughly a 17-minute full
cycle.

## D32 — Music is written in Strudel

**2026-12-29.** Autumn named it: the music-as-code language for D30 is **Strudel** (the browser
live-coding pattern language, the JavaScript port of TidalCycles). Tracks live as readable `.strudel.js`
source in the repo, so music is edited and reviewed like everything else.

## D33 — Strudel patterns play in-engine through a GDScript port

**2026-12-29.** Autumn's call. The same pattern text plays inside Godot through a pure-GDScript Strudel
port (`godot-strudel` on GitHub is one; it is third-party), so music is generative and can answer
day/night and dimensions live rather than replaying a fixed OGG. It earns a STACK.md row and a vetting
pass before it is added; if the port does not hold up, falling back to rendered OGG is a new decision,
not a silent swap.

## D34 — Sound effects are generated by a small tool

**2026-12-29.** Autumn's call. Break, place, step, hit and splash effects are generated as WAVs by a
small tool from short, readable parameter files. No downloaded packs; reviewable, license-clean, and
regenerable.

## D35 — Bodies are built from boxes

**2026-12-29.** Autumn's call. The player body and every creature are textured boxes — head, body,
arms, legs — classic Minecraft style, using the same text-grid texture pipeline as blocks.

## D36 — Hunger and health are classic gentle

**2026-12-29.** Autumn's call. Ten hearts and ten food. Hunger drains with activity, healing runs when
well fed, and starvation hurts down to half a heart but cannot kill. The per-world keep-inventory
option stands.

## D37 — The HUD is pixel-art classic, in Strata's own palette

**2026-12-29.** Autumn's call. Textured hotbar slots, a row of hearts and hunger bites above it, and a
pixel crosshair, drawn in Strata's palette rather than borrowed from anywhere.

## D38 — Biomes are data records from the start

**2026-12-29.** Autumn's call. Each biome is a record — blocks, height shape, features/trees, colours,
weather — and the generator picks between records by climate noise. Ship a small set, add more by
data plus an optional script. The starting set is settled in D44.

## D39 — Weather is per biome

**2026-12-29.** Autumn's call. Rain in forest and plains, snow in cold biomes, clear in desert,
thunder everywhere but desert. Weather follows the biome record, so a new biome declares its own.

## D40 — View distance defaults to 8 chunks and is configurable

**2026-12-29.** Autumn's call. Eight chunk radius (~128 blocks) by default, fading into fog; a setting
in the options so it can move. D41 registers a far-out wish on top of it.

## D41 — A Distant Horizons-style LOD far terrain is a far-out wish

**2026-12-29.** Autumn's note: she would love something like Minecraft's Distant Horizons mod
(low-detail LOD terrain drawn far past the loaded chunks). Recorded as a later rung, not built now.
What it asks of the design today: chunk and terrain data stay independent of the rendered chunk mesh,
so a second coarse mesh can be generated from the same data later.

## D42 — S1 puts one grass block in the sky

**2026-12-29.** Autumn's call. The first slice shows a single grass block floating against blue sky
with the moving sun, so the tile pipeline, the cube, the light and the cycle are all tested on one
object before any chunk exists.

## D43 — The window remembers its size

**2026-12-29.** Autumn's call. First run opens 1280×720 windowed, resizable and centred; the size and
position are saved in `user://settings` and restored on the next run.

## D44 — The five starting biomes

**2026-12-29.** Autumn's call for D38: plains, forest, desert, snowy tundra and mountains. Each is a
data record — blocks, height shape, features, colours, weather:

| Biome | Ground | Weather |
|---|---|---|
| Plains | grass, gentle hills, flowers | rain |
| Forest | grass, many trees | rain |
| Desert | sand, sandstone, dunes | clear |
| Snowy tundra | snow, ice, frozen water | snow |
| Mountains | stone, steep terrain, snow caps | snow (thunder elsewhere, never desert) |

## D45 — Four classic tool tiers

**2026-12-29.** Autumn's call. Wood → stone → iron → diamond, each tier faster and able to mine the next
material, with the usual hardness gates (stone needs wood or better, iron needs stone or better,
diamond needs iron or better).

## D46 — Worlds are 384 blocks tall, -64 to 319

**2026-12-29.** Autumn's call: the classic vertical range. Bedrock at the bottom (-64), sea level around
64, build ceiling at 319. That is 24 vertical sections of 16 per chunk column.

## D47 — A new player spawns at x=0, z=0 on the surface

**2026-12-29.** Autumn's call. No spawn search: the surface at the origin, whatever the seed puts there.
If that is water, the player starts in or on the water.

## D48 — A block is a unit cube with top, side and bottom surfaces

**2026-12-29.** Technical call for S1. One block is a 1×1×1 cube centred on its origin, built as an
ArrayMesh with three surfaces — top, four upright sides sharing one texture, bottom — and one tile
per face with nearest filtering (D7). The builder (`BlockMesh.build`) is pure data, so a headless test
inspects faces, winding and UVs without a window.

## D49 — The clock starts at sunrise, with a 10:7 day and night split

**2026-12-29.** Technical call for S1 (D31). `DayCycle` holds time in seconds; zero is sunrise, day
runs 0–600 and night 600–1020, and the sun travels a full circle across the cycle with a slight
south tilt so no face is edge-on at noon. Direct daylight and moonlight ramp over the sun's elevation
with `smoothstep`, and callers advance time themselves — nothing reads the wall clock.

## D50 — The player body is six 1.8-unit boxes with three tiles

**2026-12-29.** Technical call for S1 (D35). The player body is head, torso, two arms and two legs
built as BoxMeshes from named proportions, feet at the player origin and head at 1.8 units. Three
text-grid tiles — skin, shirt, pants — are baked by the same tool as blocks and use nearest
filtering. The body is hidden in first person and shown in third.

## D51 — S1 controls, body origin and physics layers

**2026-12-29.** Technical call for S1 (D17). The player's origin is at its feet, with the eye at
1.6 units; the body is on physics layer 2 (`player`) and collides only with layer 1 (`world`).
InputMap actions: WASD move, mouse look, Space jump/ascend, Shift descend, F toggles fly, V toggles
first/third person, Escape releases the mouse and a click recaptures it. On foot gravity and jump
apply; in fly mode movement is camera-relative and ignores gravity.

## D52 — Window settings are a ConfigFile at user://settings

**2026-12-29.** Technical call for S1 (D43). `user://settings` is a `ConfigFile` with a `[window]`
section holding `size` and `position` as `Vector2i`. A missing, corrupt or wrong-typed file falls back
to 1280×720 with no saved position and the caller centres the window; saved sizes below 640×360 clamp
to that minimum, and negative positions are kept for monitors left of the primary. Saving happens on
window close.

## D53 — S1 lighting and sky numbers

**2026-12-29.** Technical call for S1 (D15, D19, D42). The sky is a `ProceduralSkyMaterial` with
top `#3873d9`, horizon `#add6fa` and a blue lower hemisphere (`#6b9ee6` to `#add6fa`); the sun is
warm white at peak energy 1.4 with shadows on and max distance 60, the moon cool blue at 0.55. Ambient
is a colour source `(0.72, 0.78, 0.9)` at 0.65 by day and 0.25 at night, with sky brightness 1.0 and
0.18. The clock starts at 150 s, mid-morning. All of these are exports on the scene's DayNight node so
they can be retuned in the scene file without touching a script.

## D54 — S1 was accepted as-is and merged

**2026-12-29.** Autumn's verdict on the S1 look: "once we are done here.... lets merge in and write a
handoff for next session. we are done coding for today." S1 ships exactly as captured in
`docs/CAPTURES.md`; the ladder moves to S2.

## D55 — A chunk is a 16×16 column of 24 sections

**2026-12-29.** Autumn's call for S2, settling the chunk shape on top of D46. One chunk is a
16×16 column of blocks spanning the full world height (-64 to 319) as 24 sections of 16×16×16.
The section is the data and mesh unit: 4096 block ids, meshed only when it holds something, with
faces culled against its neighbours through a block accessor so S3 can hand it adjacent sections
across the seam. World y maps to section `floor((y + 64) / 16)` and local y `(y + 64) % 16`.

## D56 — The rest of the classic earth tiles, drafted in the S1 palette

**2026-12-29.** For S2, Autumn asked for all six remaining D14 tiles drafted as 16×16 text grids
and baked for review rather than settled hex-by-hex up front. Stone, cobble, sand, wood (bark side
and ring top), leaves and water join grass, dirt and the player tiles in `textures/palette.txt`,
picked to sit beside the S1 greens and browns. Water and leaves are recorded as non-opaque in the
block table so their faces draw; water flow itself is S6.

## D57 — Blocks are byte ids in a table; sections are 4096 bytes

**2026-12-29.** Technical call for S2 (D6, D55). `BlockTable` gives every block a byte id (0 is
air) and a record naming its top, side and bottom tile plus `opaque` (hides the neighbour's face)
and `solid` (collides). `Section` holds one `PackedByteArray` of 4096 ids with out-of-range reads
as air and refused writes; `Chunk` holds 24 sections and maps world y (-64..319) to a section and
local y. All three are pure data with no node or tree dependency, tested headless over known
blocks.

## D58 — The section mesher culls faces through a neighbour accessor

**2026-12-29.** Technical call for S2 (D55). `ChunkMesher.collect` walks the 4096 blocks of a
section and emits a face only when the block in front of it is not opaque. The neighbour comes from
the section when it is inside it and from a callable when it is outside, so the same code culls
across section seams now and chunk seams in S3. Faces keep the winding and UVs of `BlockMesh` (its
six faces are now shared in 0..1 block space), and `build` makes one ArrayMesh surface per tile
that has faces, carrying that tile's material.

## D59 — The S2 chunk is a fixed demo hill around sea level

**2026-12-29.** Technical call for S2 (D6, D11). Until S3 brings seeded generation, the one chunk
the player stands on is `DemoChunk`: a fixed 16×16 column, no seed and no noise, whose surface is
`64 + round(2 * (sin(πx/8) + cos(πz/8)))` — a gentle hill from y 60 to 68. Each column is grass on
top, three dirt under it and stone down to the world floor at -64. The height function and the
layer rule are public so a headless test can check every column against known values.

## D60 — A chunk view renders non-empty sections and collides from their meshes

**2026-12-29.** Technical call for S2 (D6, D55, D58). `ChunkView` is the node layer over the pure
chunk data: it places itself at the column's world origin (chunk position × 16 on x and z), builds
one `MeshInstance3D` per non-empty section from `ChunkMesher` with nearest-filtered materials
loaded from the baked tiles, and puts one `StaticBody3D` on layer 1 (`world`) carrying a trimesh
collision shape per rendered section. Its neighbour lookup reads across section seams in the same
column and treats air past the column's x/z edges until S3 passes adjacent chunks.

## D61 — S2's main scene builds the demo chunk and spawns the player on it

**2026-12-29.** Technical call for S2 (D47, D59, D60). `main.gd` builds `DemoChunk.build()` in
`_ready`, wraps it in a `ChunkView` named `Chunk` at the origin, and puts the player on the surface
of block (0, 0) — position (0.5, height + 1, 0.5), the centre of that block, the closest thing to
D47's "x=0, z=0 on the surface" in a 16×16 column. The S1 `grass_block.tscn` scene and its test
stay as the single-block proof (D48); the main scene no longer instances it.

## D62 — S2 measured limits: chunk, faces, frame budget, test timeout

**2026-12-29.** Technical call for S2, filling in the PLAN.md limits row with measurements on the
M2 laptop (Godot 4.7.2 stable):

- **Chunk dimensions:** 16×16 blocks footprint, 384 tall (24 sections of 16³) — D46 and D55.
- **Faces per chunk:** the demo chunk renders 9 non-empty sections and 12,950 faces: 1,536 per
  full section (sections 0–6), 1,592 for section 7 and 606 for section 8 where the hill breaks the
  surface. A full section culled against opaque neighbours is 1,536 faces (6 × 256 boundary quads).
- **Build cost:** chunk data 33 ms, meshing 0.51 s headless for the 9 sections (about 56 ms per
  section). That is a load-time cost now; S5 streaming will have to stay inside a frame or move off
  the main thread.
- **Frame budget:** 60 fps, vsync-capped, at 1280×720 on Apple M2 — 60 warm-up frames in 0.98 s
  (61 fps) with 16.7 ms per frame. The chunk is built once at load, so the steady state is a
  handful of draw calls.
- **Headless test timeout:** 60 s per test, enforced by `timeout 60` in `make test`
  (`TEST_TIMEOUT`), so a script error that never reaches `quit()` fails instead of hanging.

## D63 — S2 was accepted as-is

**2026-12-29.** Autumn's verdict on the S2 look: "it all looks good!! unique artstyle. i like it".
The demo chunk and the six drafted earth tiles (stone, cobble, sand, wood, leaves, water) ship
exactly as captured in `docs/CAPTURES.md`; the ladder moves to S3.

## D64 — Collision is built from solid blocks only

**2026-12-29.** Fixes a pi-review finding on PR #2, superseding the collision half of D60.
`ChunkView` built its trimesh shapes from the render mesh, which draws every block, so water
(`solid: false`, D57) would have collided once S6 placed it. `ChunkMesher.collision_mesh` now
emits faces of solid blocks only, culled against solid neighbours, and the view builds each
section's collision shape from that — so water renders but does not collide, and a solid block
beside water keeps its face. Covered by tests for water-only, stone beside water, touching stone
and leaves.

## D65 — The S2 face count is 9,056, measured through the seam accessor

**2026-12-29.** Fixes a pi-review finding on PR #2, superseding the face figures in D62. D62
counted faces with `ChunkMesher.face_count(section)` and no neighbour callable, so faces at
section seams were counted as visible. Measured through `ChunkView`'s own accessor the demo chunk
renders **9,056** faces: section 0 has 1,280 (sides and the exposed world-floor bottom), sections
1–6 have 1,024 each (sides only; both ends culled by the sections above and below), section 7 has
1,181 and section 8 has 451 where the hill breaks the surface. The 1,536 figure was a full
section with air on all six sides; a full section walled in by opaque neighbours emits 0 faces, as
the "walled in" test verifies. `chunk_view_test` now pins the demo chunk's rendered face count at
9,056 so the recorded number cannot drift.

## D66 — S3 scope: streaming pulled forward, hills with lakes and trees, full D29 hotbar

**2026-12-30.** Autumn's calls for S3:

- **Streaming is pulled forward.** S3 generates the D40 default radius of 8 chunks around the
  player and loads and unloads chunks as they move. S5 ("Streaming") is absorbed into S3 and stops
  being a separate rung; S4 (save/load) still stands on its own.
- **Terrain is rolling hills, lakes and scattered trees.** Seeded hills around sea level 64,
  water filling low basins, sand at the water's edge and a few simple trees on grass. Caves wait
  for a later rung.
- **Block picking is the full D29 hotbar.** Nine slots, keys 1–9 select, mouse wheel cycles, and
  E opens a searchable palette that assigns a block to the current slot — with simple text labels
  rather than the D37 pixel-art HUD, which still waits for survival.

## D67 — The S3 generator: seeded hills, lakes and trees

**2026-12-30.** Technical call for S3 (D18, D66). `WorldGen` is pure data over a seed: two
`FastNoiseLite` fields — hills at amplitude 26 and frequency 0.008 around base height 68, detail at
amplitude 3 and frequency 0.031 — give heights roughly 50–85 around sea level 64. Columns below
sea level fill with water up to 64; sand covers the shore and lake bed (height ≤ 65) to depth 3,
grass covers dry ground with three dirt under it, and stone runs to the world floor. Trees are
placed by a hash per 5×5 cell (55% of cells) on dry grass only, 4–6 wood tall with the classic
five-layer leaf canopy; wood wins over a neighbouring tree's leaves so overlapping canopies never
hide a trunk. `generate_chunk` stamps trees rooted within leaf reach of the chunk, so a fixed seed
generates byte-identical chunks regardless of order. Caves wait for a later rung (D66).

## D68 — World data caches chunks and edits by world coordinate

**2026-12-30.** Technical call for S3 (D6). `WorldData` wraps a `WorldGen` seed: chunks are
generated on demand and cached by column position, and `get_block`/`set_block` take world
coordinates (including negatives, mapping `-1` to local 15 of chunk `-1`). Break/place edits live
in the cached chunk, so they persist while the chunk is loaded and are lost on unload until S4
saves them. Out-of-range y reads air and writes are refused without generating a chunk.

## D69 — Chunk generation and meshing are fast enough to stream

**2026-12-30.** Technical call for S3 (D66 pulled streaming forward). The S2 numbers — 52 ms to
generate a chunk and 456 ms to mesh its nine non-empty sections — could not fill an 8-chunk radius
(289 columns). Changes:

- **Generator** writes straight into each section's `PackedByteArray` and sets the section counts
  afterwards (trees stamp from their own data, not a world lookup): 52 ms → ~6 ms per chunk.
- **Mesher** reads flat tables indexed by block id, writes packed arrays directly, only walks the
  boundary of a full section, and builds render and collision faces in one walk
  (`build_with_collision`); `collect`/`face_count`/`build`/`collision_mesh` keep their meaning.
- **View** shares the tile materials across all views, and skips a uniform section buried under
  uniform opaque neighbours (render) or uniform solid neighbours (collision) in O(1) via
  `Section.uniform_id()`, which is cached until the section changes.

Measured on the M2 laptop: chunk generation ~6 ms, a chunk view rebuild ~20 ms (2–3 visible
sections, ~2,300 faces — the buried stone sections are skipped), down from ~500 ms.

## D70 — The world streams chunks in a view ring around the player

**2026-12-30.** Technical call for S3 (D40, D66). `World` is the node that owns streaming. Views
cover a circle of `view_distance` chunks (default 8, D40) around the player's column; data covers
every view plus its four neighbours. A view is only built once its chunk and all four neighbour
chunks exist as data, so its seams are always culled against real neighbours and never need
rebuilding when a neighbour streams in. Moving recentres the ring: out-of-range views are freed
and data beyond the neighbour ring is dropped. Streaming is budgeted per frame
(`load_budget_ms`, 8 ms): each step generates one data chunk or builds one view, nearest first;
`prime` loads the chunks under the player synchronously at spawn so nothing falls through, and
`flush` finishes the queue for tests and captures. `World.set_block` changes the data and
rebuilds the chunk's view plus any neighbour whose seam the block touches.

## D71 — The main scene streams seed 2 and spawns on its surface

**2026-12-30.** Technical call for S3 (D47, D70). `main.gd` exports `world_seed`, default 2: its
spawn column is dry grass at height 68, with hills from 52 to 82 and lakes in view. It builds a
`World` node named `World`, spawns the player at (0.5, height + 1, 0.5) — the surface at the
origin, D47 — and primes a 2-chunk radius around them before the first physics frame; `_process`
recentres streaming on the player. The scene's `WorldEnvironment` is renamed `Environment` so
`World` is the streaming node. `DemoChunk` and `grass_block.tscn` stay as the S2/S1 contained
proofs.

## D72 — Break/place targets by a grid-walk raycast

**2026-12-30.** Technical call for S3 (D29, D66). `VoxelRaycast.cast` walks the voxel grid
(Amanatides & Woo) from the camera along its view direction and returns the first solid block, the
face it entered through (pointing back at the ray), the empty voxel in front of that face, and the
distance. It is pure math over a block lookup, so no physics bodies are involved and a headless
test can aim it anywhere; non-solid water is passed through, and the reach is 6 blocks.

## D73 — The hotbar and palette are pure state with a change signal

**2026-12-30.** Technical call for S3 (D29, D66). `Hotbar` is pure state: nine slots, defaulting
to grass, dirt, stone, cobble, sand, wood, leaves, water and one empty slot (air) to fill from the
palette. `select(0..8)` picks a slot, `cycle(step)` wraps around the bar, `assign(block)` puts a
real block (never air) in the current or named slot, and every change emits `changed` for the HUD
to follow. `Hotbar.palette(query)` is the searchable list: every named block whose name contains
the query (case-insensitive, trimmed), in name order.

## D74 — Break on left click, place the selected block on right click

**2026-12-30.** Technical call for S3 (D29, D72). `WorldInteraction` aims from the camera through
`VoxelRaycast` (reach 6 blocks): left click breaks the targeted block, right click places the
hotbar's selected block into the empty cell in front of the hit face. It refuses to place inside
the player's own box (0.6 wide, 1.8 tall at the feet), refuses when aiming from inside a block
(no face), and the empty hotbar slot (air) places nothing. Clicks only act while the mouse is
captured, so the click that recaptures the mouse after Escape does not break a block.

## D75 — The HUD is a text hotbar and a searchable palette

**2026-12-30.** Technical call for S3 (D29, D66). `Hud` is a `CanvasLayer` built in code: a bottom
bar of nine slot labels with the current slot marked ("▸ 3 stone"), keys 1–9 selecting and the
mouse wheel cycling with wrap. `E` (the `open_palette` InputMap action, added to `project.godot`)
opens a centred panel with a search field and one button per matching block; choosing a block
assigns it to the current slot and closes the panel, Escape closes it, and number keys are ignored
while it is open. Opening the palette releases the mouse and closing captures it again. Text
labels on purpose — the D37 pixel-art HUD waits for survival.

## D76 — The main scene wires the HUD and break/place together

**2026-12-30.** Technical call for S3 (D74, D75). `main.gd` creates a `Hud` named `Hud` and a
`WorldInteraction` named `Interaction`, wired to the streaming world, the player's camera, the
player's body (for keeping its space clear) and the HUD's hotbar. The main scene test drives the
whole chain: look straight down, break the surface block, target the block under the hole, place
the selected block back into it.

## D77 — S3 look and stream tuning

**2026-12-30.** Technical calls for S3's look, from the first windowed captures:

- **Trees are scattered, not a forest.** The 5×5-cell chance drops from 0.55 to 0.18: the first
  vista shot showed the hills blanketed, and D18 asks for scattered trees.
- **Lakes draw one clean surface.** Water keeps `opaque: false` (D56) but a water face against
  another water block is culled, so a lake renders as its top, sides and bottom instead of six
  faces per block with heavy overdraw.
- **Spawn faces the lake.** Seed 2's lake is to the south-west of the origin, so the player
  spawns looking that way (yaw 3π/4).
- **Streaming cost, measured on the M2:** the full D40 radius is 197 views and 245 data chunks
  (a circle of 8 chunks plus the neighbour ring). Filling it builds one view per frame, so the
  first ~3 s run at about 19 fps while chunks stream in; the steady state afterwards is 60 fps at
  1280×720. Splitting one view build across frames is the next optimisation if it feels rough.

## D78 — S3's look was accepted, with a held-item preview and smoother streaming asked for

**2026-12-30.** Autumn's verdict on the S3 look: "looks great! very interesting world." She asked
for two follow-ups before the rung closes: a first-person held-item preview — a mini 3D block of
the selected hotbar item in the corner of the view — and smoother streaming, because walking
around during the captures was laggy (D77's one-chunk-per-frame build).

## D79 — The mesher's interior skip applies only to uniform sections

**2026-12-30.** Fixes a pi-review finding on PR #3 (supersedes the "only walks the boundary of a
full section" shortcut in D69). Treating `count() == 4096` as "interior blocks can be skipped" is
wrong for a full but mixed section: a generated lake column fills the y 48..63 section with stone
below and water above, so every block is non-air but the interior lakebed's top faces still need
drawing. The fast path now applies only when `Section.uniform_id()` is a single block that is
opaque (for render) or solid (for collision), which `ChunkView` has already computed via
`uniform_id()`. `chunk_mesher_test` builds a stone-under-water section and checks that all 256
interior lakebed top faces appear in render and all 1,024 lakebed faces in collision.

## D80 — Streaming builds a view a section at a time

**2026-12-30.** Technical call for S3, after Autumn found walking around laggy (D78). Streaming
used to build a whole chunk view in one frame (~35–50 ms with upload and physics shape creation),
so every arriving chunk dropped a frame. Now `ChunkView.begin_build` queues the sections that show
something and `build_step(budget)` builds them while the budget lasts; `World` keeps one view
under construction and each frame spends up to `load_budget_ms` (6 ms) on one data chunk or a
slice of a view build, and registers the view only when its last section is done. The view builds
each section with `ChunkMesher.build_with_collision`, so render and collision come from one walk
(fixing pi-review's second finding on PR #3). `rebuild()` stays synchronous for block edits,
tests and `prime`. Measured on the M2 at 1280×720: initial warm-up 53 fps (was 19), and walking
10 s at 5 m/s averages 56.5 fps with a worst frame of 47 ms while the full 197-view ring fills.

## D81 — The held item is a miniature block in the lower-right corner

**2026-12-30.** Technical call for S3 (D78). `HeldItem` hangs off the player camera and shows a
miniature `BlockMesh` of the hotbar's selected block using the shared nearest-filtered tile
materials: scale 0.15 at camera-local (0.62, −0.46, −0.9), tilted to show top and two sides, no
shadow. It follows `hotbar.changed` (so palette assignment swaps it too), hides for the empty slot
and in third person. The first version (0.2 at 0.34, −0.28, −0.62) was "a bit too much in the UI"
by Autumn's read, so it moved further into the corner and shrank.

## D82 — The held block is tucked into the corner at 0.207 scale

**2026-12-30.** Autumn's tuning on D81: first "move it even further into the corner", then bump
the size ~15% and another ~20%. The miniature block now sits at camera-local (0.94, −0.55, −0.9)
with scale 0.207, so it reads as a hand at the bottom-right edge, partly off-screen, just above
the hotbar.

## D83 — Streaming fixes from pi-review on PR #3

**2026-12-30.** Fixes three findings on the section-at-a-time streaming (D80):

- **No synchronous build on add.** `ChunkView.build_on_ready` is false for streamed views, so
  `add_child` does not run `rebuild()` before `begin_build()`; `_build_view` relies on `_ready`
  and no longer calls `rebuild()` a second time. Streaming is actually incremental now.
- **No duplicate view on recentre.** `_refresh` leaves `_building_pos` out of the rebuilt pending
  list, so a recentre while a view is mid-build cannot queue it again and leak the first view.
- **Edits reach a building view.** `_rebuild_at` rebuilds `_building_view` when the edited chunk
  is the one under construction, so a block placed mid-build shows up in the finished mesh.

`world_test` covers all three: a streamed view starts with no mesh sections, a nearby recentre
keeps the build in flight without re-queuing it or leaving duplicate children, and an edit made
while a chunk builds matches a synchronous reference build.

## D84 — The held block ends up at 0.31 scale, turned toward the viewer

**2026-12-30.** Autumn's tuning pass on the held-item preview (D81, D82): 50% bigger again, angled
"more towards me" (the yaw sign flipped from +0.78 to −0.6 so the front face turns toward the
centre of the view), then "a little more down and to the left". Final: scale 0.31 at camera-local
(0.84, −0.56, −0.9), rotation (−0.35, −0.6, 0).

## D85 — The held block shows a real corner: positive tilt, pulled back from the camera

**2026-12-30.** Autumn's read on D84: "it doesn't even look 3d". Two causes: the negative x tilt
turned the top face away from the viewer (so only the front read), and at z −0.9 the near corner
was clipped by the right screen edge by perspective. Final: scale 0.31 at camera-local
(0.78, −0.58, −1.1), rotation (0.28, −0.6, 0) — top, front and right faces all visible, fully in
frame just above the hotbar.

## D86 — The held block turns another 30° left

**2026-12-30.** Autumn's last angle pass on the held item (D85): "it's still a bit flat looking,
maybe it needs like 30 degrees to the left" — accepted as "that looks better". Rotation is now
(0.32, −1.05, 0) at scale 0.31 and camera-local (0.78, −0.58, −1.1), showing the top, front and
right faces clearly as a 3D block.

## D87 — S4 scope: the full D28 world list, seed plus edits, autosave every 30 s

**2026-12-30.** Autumn's calls for S4:

- **The full D28 world list now.** A world list screen creates a world (name, seed, terrain style,
  mode, keep inventory), loads one or deletes one; autosave and save on quit; one world folder
  under `user://worlds/` per world. Options that depend on later rungs — the cliffs & floating
  islands terrain style and survival mode — are shown disabled as "later" rather than faked;
  keep inventory is stored in the world record for D25.
- **A save is the seed plus the edit list.** The save records the seed and every block the player
  changed; loading regenerates the terrain and replays the edits (D6: terrain stays regenerable).
- **Autosave runs on quit and every 30 seconds** while playing, and only writes when something
  changed.

## D88 — Edits live in the world data, not the chunk cache

**2026-12-30.** Technical call for S4 (D6, D87), superseding the "lost on unload" half of D68.
`WorldData` keeps an edit list: chunk column → {section × 4096 + local index: block id}. Every
`set_block` compares against what the seed generates — an edit that puts the original block back
forgets the entry instead of growing the list. Chunks regenerate with their edits replayed, so an
edit survives an unload, and `load_edits` swaps the list and drops cached chunks.

## D89 — The edit list serialises as a small versioned binary blob

**2026-12-30.** Technical call for S4 (D87). `WorldSave.encode_edits`/`decode_edits` are pure
functions over an edit list: a 10-byte header (`STRA` magic, u16 version, u32 count) followed by
13 bytes per edit (world x, y, z as i32 and block id as u8), little-endian, sorted so the same
edits always produce the same bytes. Decoding is strict — short input, bad magic, wrong version,
a length that disagrees with the count, a y outside the world or an unknown block id all return
`{"ok": false, "error": ...}` instead of a half-loaded save. File access lives in `WorldStore`,
not here.

## D90 — Worlds live in one folder each under the worlds directory

**2026-12-30.** Technical call for S4 (D28, D87). `WorldStore` owns the folders, by default under
`user://worlds/`: one directory per world named from a lowercase hyphenated slug of its name
(collisions get `-2`, `-3`; a name with no letters or digits becomes `world`). `world.json` holds
`version` (1), `name`, `seed`, `terrain`, `mode` and `keep_inventory`; `edits.bin` holds the
`WorldSave` bytes. Ids are restricted to `[a-z0-9_-]` so nothing can escape the root, a missing
`edits.bin` means "no edits yet", a corrupt `edits.bin` is refused with its error, and a broken
world folder is skipped by the list rather than breaking it. Tests point the store at a temporary
folder.

## D91 — The world list screen is a text UI over WorldStore

**2026-12-30.** Technical call for S4 (D28, D87). `WorldList` is a `CanvasLayer` built in code,
matching the palette's simple text look: saved worlds on the left as "name — seed N, mode" rows
with Load and Delete buttons (or "No worlds yet"); on the right a New world form with name,
seed (blank picks a random one, anything non-numeric is refused), terrain style (Rolling hills;
"Cliffs & floating islands (later)" disabled, D18), mode (Creative; "Survival (later)" disabled,
D8), keep inventory (stored for D25), Create, and an inline error line. Loading or creating emits
`world_chosen(meta)` with the world's metadata including its id; deleting removes the folder and
refreshes. Simple labels, not the D37 pixel-art HUD.

## D92 — The main scene opens on the world list and saves on a timer and on quit

**2026-12-30.** Technical call for S4 (D28, D87). `main.gd` no longer builds a world in `_ready`:
it opens on `WorldList` (stored under `world_store_path`, `user://worlds/` by default, injectable
for tests). Choosing or creating a world calls `start_world(meta)`, which closes the list, builds
the `World` from the world's seed, loads its saved edits from `edits.bin` into `WorldData` (a
corrupt file warns and starts from the seed), spawns the player as in D47/D71, and wires the HUD,
held item and break/place. `World` emits `block_changed` on every edit, marking the world dirty;
`_process` saves after 30 seconds of accumulated play while dirty and on window close, together
with the window settings. `save_world()` writes `edits.bin` and clears the dirty flag. Returning
to the list is `show_world_list()` (a pause menu to reach it in-game waits for the HUD slice).

## D93 — S4 was accepted, with the cobblestone redrawn

**2026-12-30.** Autumn's verdict on S4: "these look really good!" — the world list, saving, autosave
and reload all accepted. Her one note: the cobblestone tile "sucks butt right now, it's very square
feeling, feels not like cobble at all", and it should look like the stone reference from Rig's
Microsoft AI image bakeoff (D94).

## D94 — Cobblestone is redrawn after Rig's MAI stone reference

**2026-12-30.** Autumn's call for the S4 look (D14, D93). The old `cobble.txt` was a regular brick
pattern; her reference is Rig's `sandbox/s3-look-and-voice/staging/bakeoff/stone--mai-image-2.7.png`
(Microsoft's MAI image model): irregular stones of mixed size with dark mortar gaps and mottled
greys. `cobble.txt` is redrawn as 16×16 text-grid pixels from that reference — eight stones laid
out as a toroidal Voronoi partition (so the tile wraps and adjacent cobble blocks tile on) with
1-pixel dark mortar between them, each stone lighter at its top-left and darker at its
bottom-right, a per-stone tone shift and a little speckle. Two palette entries join for the depth:
`m` (#3f3f3f, cobble_gap) and `q` (#b6b6b6, cobble_highlight). Autumn's verdict on the redraw:
"thats perfect" / "yeah that looks good".

## D95 — Returning to the list saves first; seeds are stored as strings

**2026-12-30.** Fixes two pi-review findings on PR #4:

- **Returning to the list no longer drops edits.** `show_world_list()` saves the world when it is
  dirty before closing it, so up to 30 s of edits are not lost on the way back to the list.
- **Seeds survive JSON exactly.** `world.json` now writes the seed as a string (JSON numbers are
  floats in Godot and seeds above 2^53 were rounded on load); `load_meta` parses the string with
  `to_int()`, still reads older numeric seeds, and refuses a non-integer. `world_store_test`
  round-trips seed 2^53 + 1 and reads a legacy numeric seed; `main_scene_test` checks the
  save-on-return path.

## D96 — The test gate no longer passes a script that failed to parse

**2026-12-30.** Fixes a gate hole found while fixing D95: Godot exits 0 when a `--script` test
fails to parse, so `make test` printed the parse error and counted the test as passed. The Makefile
test loop now captures each test's output and fails on a non-zero exit or timeout, fails if the
output contains `SCRIPT ERROR`, and requires the test to print its `N passed, 0 failed` line.
Verified by a scratch test with an undeclared identifier, which now fails `make test`.

## D97 — S6 scope: classic water levels, infinite sources, a fixed tick over dirty cells

**2026-12-30.** Autumn's calls for S6 (D21):

- **Classic levels with lowered surfaces.** Water is a source (level 0) plus seven flowing levels
  (1–7); a falling column (water above) renders full height, and a flowing surface renders lower
  for weaker levels — source/falling 8/8, level 1 at 7/8 down to level 7 at 1/8.
- **Classic infinite sources.** Placing water makes a source; two horizontally adjacent sources
  with solid ground below turn flowing water into a new source, and removing a source lets the
  flow recede.
- **Fixed tick over dirty cells.** The water simulation steps at a fixed tick (5 per second) and
  only re-evaluates cells near what changed, so a big lake costs nothing at rest and a flow only
  touches what it reaches.

## D98 — Water levels are block ids 8 to 15

**2026-12-30.** Technical call for S6 (D57, D97). The water source keeps id 8 (`BlockTable.WATER`,
level 0) and the seven flowing levels are ids 9–15 (`WATER_1`..`WATER_7`); falling is not an id
but "there is water directly above". All water ids share the `water` tile, are never opaque, never
solid and never placeable: `BlockTable.water_level`/`water_id` map between ids and levels,
`is_water`/`is_flowing` answer the rest, and `is_placeable` keeps the flowing levels out of the
hotbar palette. Saves accept the flowing ids because `BlockTable.has` knows them.

## D99 — The water simulation: sources, levels, falling, recede and infinite sources

**2026-12-30.** Technical call for S6 (D21, D97, D98). `WaterSim` is pure rules over `WorldData`
with no timer of its own: `mark_dirty` queues a cell and its six neighbours, `step` visits only
what is queued (sorted y, z, x so a tick is deterministic) and returns the cells whose block
changed. A source spreads level 1 to horizontal air neighbours and falls into air below; a
flowing level L spreads L + 1 up to 7; water prefers falling, and a cell with air or water below
does not spread sideways (a falling column stays a column and spreads at level 1 where it lands on
solid ground). A cell fed from above is level 1; a flowing cell takes the strength of its
strongest horizontal feeder or dries to air when it has none, so removing a source recedes the
flow one cell per tick. Two horizontal source neighbours with solid ground below turn flowing
water into a source (classic infinite source); a lone flowing cell dries up.

## D100 — Water renders with a lowered surface per level

**2026-12-30.** Technical call for S6 (D97, D98). `ChunkMesher.water_height` gives a source or a
falling cell (water above) a full block, and a flowing level L a surface at `(8 − L) / 8` —
level 1 at 7/8 down to level 7 at 1/8. Water is meshed apart from the cube walk: the top face
sits at that height with its texture clipped to it (v 0..h), sides stop at the surface (their
texture clipped to match), and where water meets lower water the higher block draws a band
between the two surfaces instead of a full side. Faces are culled against opaque blocks and
equal-or-higher water; the bottom stays against air. Collision never includes water because it is
not a solid block (D64).

## D101 — The world ticks water and rebuilds only the sections it touches

**2026-12-30.** Technical call for S6 (D97, D99, D100). `World` owns a `WaterSim` over its data:
every `set_block` marks the cell and its neighbours dirty, and `_process` advances the sim at five
ticks a second (`WATER_TICK_SECONDS`, at most eight ticks per frame). `tick_water` steps the sim
and, for each changed cell, rebuilds just the affected chunk section — and any section across a
seam or above/below — through `ChunkView.rebuild_section`, which replaces that section's mesh and
collision in place. Each changed cell emits `block_changed`, so main's dirty flag and the autosave
pick up flowing water, and because the sim writes through `WorldData.set_block`, flowing water is
saved in the edit list like any other change and a water that dries back to air forgets its edit.
A quiet sim has nothing queued and costs nothing per frame.

## D102 — Water is translucent and its surface slopes smoothly

**2026-12-30.** Technical call for S6, from Autumn's read of the first captures: water "looks like
blue paint on the wall" and "the levels need to be smooth rather than jagged". Two changes:

- **Translucency.** The shared `water` material gets `TRANSPARENCY_ALPHA` with albedo alpha 0.62
  (the tile texture multiplied by it), so lake beds, cobble and the falling column read through
  the water instead of as flat blue paint. Solid blocks under water still draw their faces
  because water is not an opaque neighbour.
- **Smooth surfaces.** Water heights are now per-face-corner: the surface at a corner is the
  lowest water height among the up-to-four water cells sharing that corner at the same y (a
  corner touching no other water keeps the cell's own height). The top face is a quad through the
  four corner heights with its texture clipped to them, and a side face runs from the neighbour's
  smoothed corner height (or zero against air) up to ours — so one level slopes into the next
  instead of stepping in hard 1/8 slabs, and the higher and lower surfaces meet at the shared
  edge with no wall between them. Faces against opaque blocks and equal-or-higher water stay
  culled.

## D103 — A falling cell keeps its full height at the landing so no gap opens

**2026-12-30.** Fixes what Autumn saw in the waterfall capture: "on the block face that the water
is landing on it looks like the water isn't rendering there". The landing cell (a flowing cell
with water above) had its corners smoothed down to the level-1 pool surface around it, while its
top face was skipped (water above) and the column's bottom face was culled (water below), so no
surface was drawn at the landing cell and the basin floor showed through a hole. Now a cell with
water above keeps its corner heights at full 1.0: it is not pulled down by the water spreading
around it, so its side draws the band from the pool surface up to the column and meets the
column's bottom with no gap. `chunk_mesher_test` checks the full-height side and the closing band
on a landing cell.

## D104 — S6 was accepted

**2026-12-30.** Autumn's verdict on S6 after the translucent, smooth water and the landing fix:
"u fixed it ! nice work" (with "that looks a lot better" on the look pass before it). Water flow
ships as captured in `docs/CAPTURES.md`; the ladder moves to S7.

## D105 — Water fixes from pi-review on PR #5

**2026-12-30.** Fixes four findings on S6:

- **A cell that cannot spread sideways no longer feeds its neighbours.** `WaterSim._strength_at`
  now returns nothing when the cell has air or water below (it falls instead of spreading), so
  digging the ground out from under a source makes the source fall and its old horizontal flow
  recede instead of staying at level 1 for ever. `mark_dirty` also wakes a wider footprint — the
  changed cell, its six face neighbours, and the level/diagonal cells that read a neighbour's
  block beneath it — so the dependants of an undercut source are re-evaluated.
- **Water resumes after a load.** `WorldData` emits `chunk_generated`; `World` listens and wakes
  the water cells of any edits in a newly generated chunk, and `resume_water()` does the same for
  a freshly restored edit list (called by `main.start_world`). A flow saved mid-tick settles on
  load instead of staying frozen.
- **Chunk corners rebuild the diagonal chunk.** Smoothed water corners read the diagonal cell, so
  `_mark_section_dirty` and `World.set_block` now mark the 3×3 of chunk columns around a cell on
  both seams (and the sections above and below at section seams), not just the four cardinals.
- **Falling cells keep full height at a landing.** Already fixed in D103 before this review
  arrived: a cell with water above keeps corner height 1.0 so its side closes the band down to
  the pool surface.

`water_sim_test` and `world_test` cover the undercut source, the wider wake footprint, the
diagonal rebuild (through a `ChunkView.rebuilds` counter) and the resumed flow after loading and
after a chunk regenerates.

## D106 — Two more water fixes from pi-review on PR #5

**2026-12-30.** Fixes the follow-up findings on S6:

- **The wake footprint matches what the rules read.** A cell reads its own block and the blocks
  above and below it, plus each horizontal neighbour's block and the blocks above and below that
  neighbour — so the footprint is the cell, its six face neighbours, `(±1, ±1, 0)` and
  `(0, ±1, ±1)`, not the horizontal diagonals `(±1, 0, ±1)` that no rule reads. A source feeding
  a z-aligned channel now recedes when dug out from under, and `water_sim_test` covers that case
  alongside the x-aligned one.
- **Resuming never generates the save.** `resume_water()` wakes edits only in chunks that are
  already loaded; unloaded edits wait for `chunk_generated` as their chunk streams in, so the
  first water tick cannot pull every saved chunk in synchronously past the streaming budget.
  `world_test` checks that resuming with no chunks loaded generates nothing, that streaming a
  chunk with edits wakes the sim, that resuming wakes loaded chunks, and that regenerating a
  chunk wakes it again.

## D107 — S7 scope: the ruined plain, four new blocks, a 4×5 portal and per-dimension saves

**2026-12-30.** Autumn's calls for S7 (D12, D26, D27) and the technical shape they need:

- **The dark dimension is a ruined plain.** A dark, mostly flat world with gentle broken relief
  and a seeded grid of broken brick and metal ruins, scattered machine blocks and low walls, with
  a rare ruin carrying an unlit 4×5 portal frame. Generated by its own pure generator from the
  same world seed with a dimension seed salt, so the same seed always makes the same ruins and
  chunk seams match.
- **Four new blocks (ids 16–19):** dark brick, dark metal, portal and machine, each with a new
  16×16 tile and palette entries. Brick, metal and machine are opaque and solid; the portal block
  is neither opaque nor solid and is not placeable from the palette — only igniting a frame makes
  it. The plain's ground is the existing stone tile with dark-brick paving patches.
- **A portal is a rectangular ring of dark brick and/or dark metal in one vertical plane, at least
  4×5 outer (2×3 inside), any larger rectangular size valid.** The inside must be clear.
- **Igniting:** right-click the inside of a valid frame while holding dark brick or dark metal.
  The inside fills with portal blocks instead of placing a block. Breaking a frame block (or a
  portal block) puts the rest of that portal out.
- **Arrival finds or builds at the same x/z.** Stepping into a lit portal teleports immediately
  to the same x/z in the other dimension; if a lit portal already stands near there, the player
  lands beside it, otherwise a matching 4×5 frame is built on the destination surface and lit,
  and the player lands in front of it. The portal only fires again once the player has stepped
  clear of any portal block.
- **No natural daylight in the dark dimension.** No sun or moon light and no day/night sky change;
  the dimension record carries its own sky, ambient and fog numbers plus a dim cold fixed glow,
  and the day/night clock keeps ticking for the overworld while lighting is suspended. The HUD
  gets a small dimension name label.
- **Saves move to version 2 with an edit list per dimension.** One `edits.bin` still, each edit
  tagged with its dimension index; version 1 files still load as overworld edits and are written
  back as version 2. `WorldStore` saves and loads a `{dimension id: edits}` map, `World` keeps one
  `WorldData` and `WaterSim` per dimension and switches between them.

## D108 — S7 was accepted; how the dimensions are wired

**2026-12-30.** Autumn's verdict on S7: "theres like a structure and everything! wow! ok so lets
confirm all of these are good shots. its very dark and moody in the dark dimension. big fan of
this." Accepted as-is; all seven S7 captures confirmed good shots (see `docs/CAPTURES.md`).

Technical calls made while building D107, recorded for the next slice:

- **One `WorldData` and one `WaterSim` per dimension** in `World` (`datas`/`waters` keyed by
  dimension id, `data`/`water` pointing at the active one). `switch_dimension(id)` tears down the
  views, clears the old dimension's water queue and unloads its chunks, then reattaches
  `chunk_generated` to the new dimension; the caller re-streams around the arrival point.
  `World.all_edits()` / `load_edits(saved)` move a `{dimension id: edits}` map.
- **Save version 2** keeps one `edits.bin`: each edit is now 14 bytes, tagged with the dimension
  index from the table; version 1 files still decode as overworld edits and are written back as
  version 2. Unknown dimension indices are refused like unknown block ids.
- **Portals (`Portal`)** are pure over `WorldData`: `find_frame` looks for a rectangular ring of
  dark brick/metal in either vertical plane around a clear inside (portal blocks count as clear
  so a lit portal still reads as a frame); `light` fills the opening; `sweep` puts a portal out
  when a ring block or a portal block is broken, while a block broken beside an intact frame
  leaves it lit. Landing places are chosen beside the frame over solid, clear ground, preparing
  a side if both are boxed in.
- **Arrival walking (`main`)** checks the player's box against portal blocks each frame and
  teleports on overlap once armed; it only re-arms after the player is clear of every portal
  block, so there is no bounce-back and no timer. `Portal.build_portal` builds a 4×5 frame on the
  surface at the same x/z with the opening bottom row at foot level, corners in dark metal, and a
  cleared landing cell in front.
- **Dark dimension atmosphere** lives in `DimensionTable`: sky colours near-black, ambient colour
  (0.42, 0.45, 0.62) at 0.5, sky energy 0.6, depth fog (0.09, 0.08, 0.14) at 0.012, and a fixed
  cold `DarkGlow` directional light at 0.3 (exported on `scenes/main.tscn`, hidden in daylight).
  `DayNight.override_lighting` keeps the clock ticking in the dark while leaving the sun, moon and
  ambient untouched. The HUD shows the dimension name top-left. The portal tile's material has
  emission (0.3, 0.12, 0.6) at 0.8 so it glows without washing out its swirl.
- **Structure placement today:** `RuinGen` is a per-cell hash placer — each 24×24 cell rolls for
  a ruin from the seed and cell alone and stamps a broken ring, floor, machine and sometimes an
  unlit portal frame, all kept inside its own cell so chunk seams always match. It is not a
  general structure/template system yet; Autumn's note that "we could develop villages later"
  is a future rung idea that can grow from this placement rule.

## D109 — The app icon is drawn from the game's own tiles

`tools/make_icon.py` projects the text-grid block tiles onto isometric voxels, so the icon uses the
game's pixels and palette and needs nothing installed. `design/icon/` holds three full-bleed masters
in the house style (flat fills, opaque background): **island** (layers, tree, pond, lit portal),
**strata** (a sliced chunk) and **portal** (the dark doorway). `design/.gdignore` keeps them out of
Godot's import.

- **The island is wired in as the provisional pick**, awaiting Autumn's verdict; changing `CHOSEN`
  in the script and running `make icon` swaps it.
- **The Dock art is rounded and inset** (`icon/strata.png`, `icon/strata.icns`) while the masters
  stay square, because macOS does not mask an icon set this way.
- **The icon applies to the running game only.** The editor keeps Godot's icon, and the Dock name
  stays "Godot" until there is an exported app, which D3 does not ask for.

## D110 — The icon is the sliced chunk, with no portal

Autumn picked **strata** over the provisional island of D109: "i like the secnd one WITHOUT the
portal. it doesnt need to be a focused thing on it". The portal is not part of the icon.

## D111 — S8 is structures and villages: a template system, ruins on it, villages in the overworld

**2026-12-31.** With S7 merged, Autumn picked **structures and villages** over the survival pass as
the next slice, and chose to **add new tiles** for villages rather than reuse existing blocks only.

- **Ladder reorder:** structures and villages becomes S8; the survival pass moves to S9. The ladder
  is hers to reorder (D5).
- **Scope:** a `Structure` record (named, rotatable block template authored as text layers like the
  textures) and a deterministic cell-grid placer; S7's dark-dimension ruins are converted to
  templates on it, still carrying machines and rare unlit portal frames; and villages appear in the
  overworld in the same slice.
- **New village blocks:** two new 16×16 text-grid tiles — planks (id 20) for house walls and roofs,
  and path (id 21) for village lanes — baked the usual way.
- **Judgement calls made while scoping (flag if you disagree):**
  - Templates are authored as bottom-to-top layers of text grids (`. ` air/clear, ` ` leave, a
    legend char per block), so a structure diffs as plainly as a texture.
  - Rotation is quarter turns; a placement computes its rotated footprint and stays one block
    inside its own cell so chunk seams always match.
  - A village is a small deterministic set of houses (and a path lane, and a well) inside one
    larger cell, only on dry grass with each building's own footing levelled by its foundation.
  - Trees never cut through a structure footprint.

## D112 — S8 grows swimming and an underwater look; villages get another pass

**2026-12-31.** Autumn walked the S8 village seed 7 windowed. Her verdict on the slice so far:
the world "feels alright" and she found a village, but the village "feels mid", and the water has
no feeling: "u cant... like... swim! and when youre IN THE WATER - its like you just sink to the
bottom. and it looks like regular sky. theres no feeling or visual of being underwater".

- **Swimming and underwater look land now in S8** rather than waiting for a separate slice: a
  water state on the player (wading, buoyant swimming, rising with jump, sinking slowly, getting
  out on land) and an underwater camera/environment treatment (blue-green tint and fog when the
  camera is below the water surface), with the player reading the active dimension's water.
- **Villages get another pass in the same slice**, both halves: the house templates redesigned
  (less plain boxes, better roofs/openings/detail) and a denser layout than one straight lane
  (more buildings, a cross-lane or little square, details like a well/lamps/gardens).
- The S8 verdict is still open until the recaptured villages and water are shown.


## D113 — S8 accepted: structures, villages, swimming and the underwater look

**2026-12-31.** Autumn's verdict on the recaptured S8 look pass: "looks good looks good" —
accepted across the redesigned village, the open well, the underwater look and the converted dark
ruins, after she walked the first village pass and asked for both a village redesign and real water
feel (D112).

- **Structure templates (`Structure`, `StructureTable`, `StructurePlacer`):** named rotatable
  block templates authored as bottom-to-top text layers like the textures (`.` explicit air, space
  leave, legend chars for block ids); quarter-turn rotation; `has_footing`/`is_grounded` allow a
  roof eave overhanging untouched ground with no foundation under it. `StructurePlacer` is the
  deterministic cell-grid placer: placements stay one block inside their cell, floors sit at the
  highest ground under the footprint, a foundation fills below footing columns, and chunk stamping
  matches `block_at`. `RuinGen` and `WorldGen` both use it; hashes moved to `TerrainGen`.
- **Dark ruins on templates:** three ruin templates (room, room with a stacked machine, room with
  an unlit 4×5 portal frame) rolled per 24×24 cell and rotated, dark brick foundation, dark look
  kept as approved in D108.
- **Villages (`VillagePlacer`):** 96×96 cells at 0.45 chance; two 2-wide 46-block path lanes
  crossing in a plus, a 5×5 path plaza with an open 3×3 cobble well (water source in the middle),
  and 3–6 gabled houses in the four quadrants — one long or two small per quadrant, cobble bases,
  plank walls with tall windows, wood corner posts, stepped plank gable roofs with wood ridge caps
  and one-block eaves overhanging the lanes, and cobble chimneys. Only dry grass builds; each
  footprint checks relief (5 for houses, 2 for the well); path only on dry grass and never under a
  footing (eaves fine); no two buildings overlap; trees never root in a footprint.
- **New blocks (D111):** planks (id 20) and path (id 21), 16×16 text-grid tiles with six new
  palette chars; placeable from the palette.
- **Water feel (D112):** `Player` reads a `water_probe` callable wired by `main` to the active
  dimension. Shallow water (feet wet, chest dry) is wading at 0.6 walk speed; deeper water swims
  at 3.2 speed: jump rises at 3.5, descend dives at 3.5, no input sinks gently at 1.2 with 18
  drag, and leaving the water at the surface puts the player on land. Flying ignores water.
- **Underwater look:** while the active camera sits in a water block, `main` applies fog
  (0.06, 0.27, 0.34) at 0.12 density, fog-sky 1.0, ambient colour (0.32, 0.52, 0.58) and shows a
  screen tint ColorRect (0.05, 0.35, 0.45, 0.28); surfacing re-runs `apply_dimension()` to restore
  the dimension's own atmosphere (so it works in both dimensions).

## D114 — S8 review fixes: swim speed and fog-sky ownership

Two findings from pi-review on PR #8, both fixed with tests:

- **Swimming now actually uses `swim_speed`.** The horizontal speed pick used `walk_speed` in
  deep water (`wading` is false while swimming); it now chooses `swim_speed` when swimming, the
  wade factor when wading, else `walk_speed`. `player_test` adds a horizontal-velocity assertion
  in deep water.
- **`fog_sky_affect` belongs to the dimension record.** Each dimension record now carries a
  `fog_sky_affect` (overworld 0.0, The Dark 1.0), `apply_dimension()` always restores it, and
  the underwater override still sets 1.0 while submerged. `underwater_test` checks the restore on
  surfacing and `dimension_table_test` checks the records own the field.

## D115 — S9 survival scope: inventory and mode switch first; HUD, sound and weather ride along

**2026-12-31.** Autumn answered the S9 gate questions by Q&A.

- **First slice is inventory and the mode switch:** an item-stack inventory in the world, plus the
  creative/survival mode switch the world metadata already stores.
- **Item model:** one item table built over the existing blocks — each item has an id, a name, an
  icon tile and a stack size; every block is also an item, and tools and food are added later as
  non-block items. No separate item registry from day one.
- **Rides along inside S9:** the pixel-art HUD (D37), sound effects (D30, D34) and weather (D39)
  are S9 pieces rather than separate rungs. Music (D31–D33) does not ride along.
- **Still open:** the order of the slices after the first (hunger and health, crafting and tools,
  mobs — D22–D25, D36 — are settled in shape but not yet ordered or sliced); settled as each slice
  starts.

## D116 — The first survival slice: items, a stack inventory and the mode switch

**2026-12-31.** Shape of the S9 first slice (D115), settled before code as usual.

- **Item table over blocks.** `ItemTable` gives every placeable block an item record — id, name,
  icon tile (the block's top tile), a stack size of 64 and the block it places. Block items keep
  their block id as the item id; non-block items (tools, food) will start at 100 when they arrive.
  The creative palette becomes `ItemTable.blocks(query)`.
- **Inventory.** `Inventory` replaces `Hotbar`: 36 stacks — slots 0–8 are the hotbar, 9–35 the
  pack — with one selected hotbar slot. `add` fills matching stacks then empty slots, `consume`
  takes from the selected slot, `move` merges or swaps two slots. A creative world starts with the
  classic hotbar (the eight earth blocks and an empty slot), count one each; a survival world
  starts empty. The inventory is the same object across a mode switch; counts only bind in
  survival, and the palette sets a creative slot to one of the chosen item.
- **Modes.** `ModeTable` holds `creative` and `survival`. The world list now offers Survival
  instead of "(later)". `M` toggles the mode in a running world; flying is creative-only (`Player`
  turns flying off and refuses the toggle when it is not allowed), and the mode is saved into
  `world.json` at once.
- **Survival rules this slice.** Breaking a block adds its item to the inventory; placing consumes
  one of the selected stack (refused when the stack is empty); igniting a portal frame consumes
  nothing. Creative is unchanged: infinite placement and palette assignment.
- **HUD.** `E` stays the one screen key: the palette in creative, an inventory panel in survival
  whose pack slots swap with the selected hotbar slot and whose hotbar slots select. Slot labels
  show stack counts in survival, and a mode label sits beside the dimension label. The text HUD
  stays until the pixel-art HUD slice (D37).
- **Saved state.** `world.json` gains an optional `inventory` record (`selected` plus 36 slots,
  `null` for empty). Old worlds without it load with their mode's default inventory.

## D117 — The survival inventory panel is drawn Minecraft-style

**2027-01-01.** Autumn saw the first S9 inventory panel — a grey box of text buttons — and asked
for it to look more like Minecraft's ("i'd prefer if the inventory looked more like minecraft"),
pointing me at Minecraft's inventory screens.

- **`InventoryPanel`** (`scripts/inventory_panel.gd`) replaces the text-button panel with the
  classic Java survival shape, at a 2× GUI scale: a light-grey beveled panel (#c6c6c6, white
  top/left bevels, #555 shadow bevels, dark outline) holding a 9×3 pack grid over a gap and the
  9-slot hotbar row, each slot an inset dark-grey square with dark top/left and white bottom/right
  bevels.
- **Icons and counts:** each filled slot draws the item's top-tile texture at 2× with nearest
  filtering (16 px → 32 px), and the stack count in white with a dark shadow in the bottom-right
  corner only when the stack holds more than one — single items show no number, like Minecraft.
- **Interaction:** unchanged rules — clicking a hotbar slot selects it, a filled pack slot swaps
  with the selected hotbar slot, an empty pack slot takes the selected stack. The selected hotbar
  slot is framed in white; the hovered slot lifts lighter and shows a dark purple-bordered name
  tooltip.
- **HUD:** the bottom text hotbar bar hides while the inventory panel is open (the panel carries
  the hotbar row itself, as Minecraft does) and returns when it closes; a small hint line sits
  under the panel. The bottom bar stays text until the D37 pixel-art HUD; crafting grid, player
  preview and armor/offhand slots wait for the crafting slice (D22, D24).

## D118 — Escape opens a pause screen with a game menu

**2027-01-01.** Testing the branch windowed, Autumn found there was no way out of a running world:
"there is no... escape screen! there is no way to get out of a game once you are in the game!"
Escape only released the mouse, so the only exit was closing the window.

- **`PauseMenu`** (`scripts/pause_menu.gd`, CanvasLayer, `PROCESS_MODE_ALWAYS`) is added to every
  running world. Escape in a running world pauses the scene tree and shows a Minecraft-flavoured
  **Game Menu** over a 55% black dim: **Back to Game**, **Save and Return to World List**, and
  **Quit to Desktop**, on grey beveled buttons under white outlined title text.
- **What each choice does:** Escape again or Back to Game unpauses and recaptures the mouse; Save
  and Return closes the menu, saves edits/mode/inventory through `show_world_list()` and returns to
  the world list; Quit to Desktop saves the window settings and the world, then quits. While the
  menu is open the scene tree is paused, so the player, water, day/night clock, chunk streaming and
  autosave all freeze. `_close_world()` unpauses and drops the menu, so no paused tree can leak
  into the world list or the next world.
- **Input order:** the player's old "Escape releases the mouse" branch is removed — Escape is the
  pause key now. The HUD still gets Escape first when the palette or inventory panel is open, so
  Escape closes those screens before a second Escape opens the pause menu.
- **Captured** `s9-pause.png`; `pause_menu_test` covers open/close/Escape and each button, and
  `main_scene_test` covers Escape pausing/resuming and the Save and Return path saving an edit.

## D119 — A jump clears a one-block step

**2027-01-01.** Also while testing, Autumn said jumping up steps was "super fucking annoying".
The numbers said why: `jump_velocity` was 5.5 with `gravity` 18, an apex of 5.5² / 36 = **0.84
blocks**, so a single block of terrain could not be jumped onto at all — the jump fell short and
you had to build your way up or walk around.

- **`Player.jump_velocity`** is raised from 5.5 to **6.8**, giving an apex of about 1.28 blocks
  (Minecraft's jump reaches about 1.25), so one-block steps are jumped cleanly with a little
  margin. Gravity, walk speed and swimming are untouched.
- No auto-step is added: the classic jump is the way up a block, as in Minecraft.
- `player_test` now checks the apex clears a block with margin and drives the player at a real
  one-block step (forward + jump) until it stands on top.

## D120 — The UI scales with the window

**2027-01-01.** Playing fullscreen, Autumn found the UI too small: "ive been full screening the
app, and the UI looks really small there. can we make the UI scale with window size?"

- **Canvas stretch at the design size.** `project.godot` sets `display/window/stretch/mode =
  "canvas_items"` and `display/window/stretch/aspect = "expand"` on the existing 1280×720
  viewport. The 3D world keeps rendering at the window's native resolution; every CanvasLayer UI
  — the HUD, inventory panel, pause menu and world list — is laid out in 1280×720 design pixels
  and scaled by the window: 1.5× at 1920×1080, 2× at 2560×1440, 1.36× on a fullscreen 1512×982
  laptop panel. Aspect expand gives wider or taller windows extra room instead of shrinking the
  UI; the 640×360 minimum still scales down to 0.5×.
- **Crisp icons stay crisp:** `InventoryPanel` keeps nearest filtering, so block icons stay
  pixel-sharp at any scale.
- `ui_scale_test` asserts the stretch settings and the root window's content scale; checked
  windowed with a 1920×1080 capture pass (HUD, inventory panel, pause menu and world list all
  scale together).

## D121 — Pause feature work; focus on performance hill-climbing next

**2027-01-01.** With the first S9 slice accepted ("yes this looks good! properly scales, jumping
feels better"), Autumn called the next direction: once this PR is done, pause active development
feature work and instead "focus on hill climbing performance as much as we can."

- **The plan:** after PR #9 merges, no new survival features for now. The next piece of work is a
  performance hill-climbing pass on the game as it stands: measure a baseline first (frame time
  and fps around spawn, chunk streaming and mesh building, view-distance 8 chunk load cost,
  headless test/capture times as the repeatable gate), then make one measured change at a time,
  keep only what actually improves it, and record each kept step's numbers in a decision as it
  lands. A change that does not measure better is dropped rather than kept for looking tidy.
- **What does not change:** the gate stays `make check` green with tests passing and a windowed
  capture for anything a player sees; feature slices (hunger and health, crafting and tools,
  mobs; D115) wait until the pass is done or Autumn calls otherwise.

## D122 — S9 review fix: mouse look reads the raw screen delta

**2027-01-01.** pi-review found a real regression from D120's `canvas_items` stretch: Godot
transforms `InputEventMouseMotion.relative` into the scaled UI space, so passing it to `look()` made
mouse sensitivity vary with window size (about 0.67× at 1920×1080, 0.5× at 2560×1440, 2× at the
640×360 minimum). `ui_scale_test` never fed a mouse event so it did not see it.

- **Fix:** `Player.look_motion(event)` reads `screen_relative`, the raw screen-pixel delta, and
  `_unhandled_input` routes mouse motion through it. Sensitivity is back to 1× at every window
  size.
- **Test:** `player_test` feeds a motion event whose `relative` (100) and `screen_relative` (150)
  differ and asserts the yaw follows the screen delta, plus an empty-motion no-op.

## D123 — Performance baseline and benchmark harness

**2027-01-01.** D121's first step. `make bench DISTANCE=n` drives the real main scene windowed
through fill, stand, walk (5 m/s) and fly (30 m/s, y=110) on seed 2, and reports frame
percentiles, phase timers (`Perf`), the worst frame's breakdown and render counters.

Baseline on the M2, Godot 4.7.2, 1280×720, `load_budget_ms` 6, window focused:

| radius | fill | stand fps / p99 ms | walk fps / p99 ms | fly: views not yet built | static MB |
|---|---|---|---|---|---|
| 8 | 13.0 s | 60 / 18.4 | 56.9 / 47.2 | 113 | 149 |
| 16 | 53.5 s | 60 / 17.8 | 59.5 / 28.7 | 418 | 426 |
| 32 | over 180 s (2,409 of 3,209) | 39 / 47.5 | 38 / 54.4 | 1,415 | 1,158 |

Per unit: generation 5.7 ms a chunk, meshing 9 ms a section, collision shape 6 ms a section. The
worst frames are a single section's mesh, up to 60 ms. Standing at 32 was still streaming.

Reading the numbers:

- **A focused window is held at 60 fps** even with vsync disabled, so at 8 and 16 the standing
  frame rate shows no headroom. Use phase costs and fill time there.
- **An unfocused window reads differently** (standing 104–145 fps). The bench counts unfocused
  frames and says so; do not compare such a run.
- **GPU render time reads 0** on this Metal build, so GPU cost is not measured yet.
- **Noise:** two radius 8 runs agreed within about 2% on fill and walk p99.

## D124 — Only chunks near the player carry collision

**2027-01-01.** A view builds collision shapes only within `World.collision_distance` (4 chunks) of
the player. It gains them as it comes near and drops them when left behind; `prime` gives them at
once. Only the body and the camera arm use physics, and block targeting reads voxel data.

Measured against D123, same machine and path:

| radius | fill s | walk p99 ms | static MB | fly: views not yet built |
|---|---|---|---|---|
| 8 | 13.0 → 10.8 | 47.2 → 43.1 | 149 → 110 | 113 → 126 |
| 16 | 53.5 → 46.0 | 28.7 → 26.2 | 426 → 218 | 418 → 512 |
| 32 | 2,409 → 2,902 views in 180 s | 54.4 → 51.1 | 1,158 → 595 | 1,415 → 1,325 |

- **Kept, with a known cost:** fast flight at 8 and 16 falls further behind, because a chunk built
  outside the ring needs a second walk over its blocks when it comes in. Meshing off the main
  thread is the next step and should absorb it.
- **A ring of 2 was tried and dropped:** fill and walk matched 4, flight was mixed (145 unbuilt at
  radius 8, 463 at 16), and it leaves less solid ground.
- **Unfocused frames:** the radius 8 fill (118 frames) and radius 32 standing (75) phases of the
  ring 4 run were flagged. The radius 8 fill figure is therefore indicative only.
