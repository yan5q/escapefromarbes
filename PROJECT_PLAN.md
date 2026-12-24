# Prague House — Project Plan for Cursor

## 0. Overview

First-person atmospheric horror/escape game set in a single Prague apartment
building, PS1/Silent Hill visual style. Five floors, night setting, flashlight
as primary light source. Target: native macOS + Linux builds (Windows
optional). Textures are handmade and will be dropped in later — for now every
surface is addressed by a `material_id` string so art can be swapped without
touching layout code.

**Engine:** Godot 4.x, GDScript. Chosen because scenes/scripts are plain text
(works well with an AI coding assistant), native Linux/macOS export is
first-class, and the renderer is cheap enough that a PS1-era asset budget will
run extremely well.

**Renderer:** use the **Forward Mobile** rendering method (Project Settings →
Rendering → Renderer) rather than Forward+. It's lighter-weight and this
game's lighting (a handful of lights, mostly baked/faked darkness) doesn't
need Forward+'s clustered features. This is what gets us the "really good
performance" requirement basically for free.

## 1. Floors

| Floor | Data file | Status | Notes |
|---|---|---|---|
| Ground floor | `floor0_ground.json` | ✅ provided | Courtyard, kitchen, storefronts/workshops, ground-level rooms |
| Floor 1 | `floor_repeat.json` | ⏳ to be provided | |
| Floor 2 | `floor_repeat.json` (same file) | ⏳ to be provided | |
| Floor 3 | `floor_repeat.json` (same file) | ⏳ to be provided | |
| Floor 4 | `floor4_top.json` | ⏳ to be provided | Likely attic/top floor, different layout |

Floors stack vertically at a fixed `floor_height` (default 3.2m). Floors
1–3 reuse the *same* JSON file three times — `LevelBuilder` just instances it
at three different Y offsets, so it's one blockout to maintain for all three
identical stories.

**Until floor_repeat.json and floor4_top.json exist:** temporarily point all
five `floor_files` entries at `floor0_ground.json` so the vertical stack and
stair alignment can be tested end-to-end, then swap in the real files as they
arrive.

## 2. Data schema (already established)

Each floor JSON has:
- `meta`: floor index, name, building footprint
- `rooms[]`: `id`, `x`, `z`, `width`, `depth`, `material_id` (top-left origin,
  x = east, z = south, meters)
- `doors[]`: `{ "rooms": [a, b] }` — pairs of adjacent rooms connected by a
  doorway (or `["room", "exterior"]` for an outside entrance)
- `windows[]`: `{ "room": id, "wall": "north"/"south"/"east"/"west" }`

## 3. Repo structure

```
prague_house/
  data/
    floor0_ground.json
    floor_repeat.json
    floor4_top.json
  scripts/
    level_builder.gd
    player_controller.gd
    flashlight.gd
    flicker_light.gd
    material_registry.gd      (optional split-out of the color/texture map)
  scenes/
    Main.tscn
    Player.tscn
  shaders/
    ps1_snap.gdshader
  materials/
  textures/                    (handmade art drops in here later)
  audio/
  export_presets.cfg
```

## 4. Phased task list

### Phase 1 — Geometry & collision (done, attached)
`level_builder.gd` reads the floor JSON files, builds walls/floor/ceiling as
`BoxMesh` + `StaticBody3D`/`BoxShape3D` per room, cuts door and window gaps
based on the `doors`/`windows` arrays, and stacks floors using `floor_height`.
Rooms tagged `material_id: "stairs"` get a simple stepped placeholder mesh
connecting to the floor above. Materials are placeholder flat colors keyed by
`material_id` — swap them for real textures later without touching this
script (see §6).

**Cursor task:** create `Main.tscn` with a `Node3D` root, attach
`level_builder.gd`, set `floor_files` to the five paths above, run, and
confirm you can see all five stacked floors and walk the collision mesh looks
sane (no floating rooms, no gaps at seams).

### Phase 2 — Player controller
First-person `CharacterBody3D`:
- Mouse-look (capture mouse, clamp pitch), WASD movement, sprint (shift),
  crouch (ctrl, lowers camera + collision capsule)
- Walk speed ~1.8 m/s, sprint ~3.5 m/s — deliberately slow/heavy, this is
  horror pacing not an FPS
- Camera bob (subtle, toggleable)
- Footstep sound hook (leave as a stub `_play_footstep(surface_material_id)`
  for later — surface id can come from a raycast down onto the floor mesh)
- Interact raycast (short range, ~1.5m) for doors/items later

### Phase 3 — Lighting & atmosphere
- `WorldEnvironment`: very low ambient light, near-black background, fog
  enabled (short-medium range) — the fog does double duty as atmosphere *and*
  a cheap way to hide draw distance, which also helps performance
- Flashlight: `SpotLight3D` parented to camera, modest range, slight
  flicker script (`flicker_light.gd` — small random intensity jitter, avoid
  anything seizure-inducing: keep flicker frequency low and amplitude subtle)
- A handful of fixed weak lights (broken bulb, streetlight through a window)
  — keep total dynamic light count low, this is both the horror look and the
  performance strategy
- Courtyard room (`courtyard_exterior`) should get simulated moonlight/night
  sky ambiance since it's open-air

### Phase 4 — PS1 rendering pipeline
- `SubViewport` rendering at low internal resolution (e.g. 480×270 or lower),
  displayed via a `TextureRect`/upscale with **nearest-neighbor** filtering
- `ps1_snap.gdshader`: vertex shader that quantizes clip-space vertex
  positions to a grid (the classic PS1 "wobble")
- Force per-vertex (not per-pixel) lighting look — either via the shader or
  by keeping the `StandardMaterial3D.diffuse_mode` low-fidelity as already
  set in `level_builder.gd`
- Optional dithering pass on the final composite

### Phase 5 — Art pass
- Replace `_placeholder_colors` in `level_builder.gd`'s material step with
  real `StandardMaterial3D` / `ORMMaterial3D` assigned via the same
  `material_id` keys — no layout code changes needed
- Furniture: add a `props[]` array to the room JSON schema (type, position,
  rotation) and a small prop-spawning pass in `LevelBuilder`, same
  registry-by-id pattern as materials

### Phase 6 — Export & performance pass
- Export presets: macOS, Linux/X11 (Windows optional, add if time allows)
- Profile with Godot's built-in profiler; given the geometry budget here
  (boxes + low-poly props) frame time should be dominated by fog/post
  shaders, not geometry — check that first if performance dips
- Bake static lighting (LightmapGI) for anything that isn't the flashlight

## 5. Known simplifications in the current script (flag for later refinement)

- Shared walls between adjacent rooms are each built independently (both
  rooms draw their own wall on the shared edge). They overlap almost
  exactly, which is harmless for both collision and performance at this
  geometry budget, but is worth merging into single wall pieces later if you
  ever want to do wall-mounted detail props that need a single clean surface.
- Door/window gaps are centered independently per room, based on that room's
  own wall length. If two adjoining rooms have slightly different wall
  lengths (they will, since the source floorplan wasn't pixel-perfect), the
  gap may not line up exactly between the two sides. Fine for blockout;
  worth a manual pass once real dimensions are locked in.
- Staircases are placeholder stepped boxes, not modeled stairs — enough to
  block out vertical flow and get collision right, swap for real geometry in
  the art pass.

## 6. Material/texture pipeline contract

`material_id` is the stable contract between layout data and art. Current ids
in use: `generic_room`, `corridor`, `kitchen`, `bathroom`, `storage`,
`stairs`, `entrance_hall`, `courtyard_exterior`. When handmade textures are
ready, only `_get_material()` in `level_builder.gd` needs to change (or split
it into `material_registry.gd` per the folder structure above) — nothing in
the room/door/window data needs to be touched.
