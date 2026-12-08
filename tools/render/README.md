# Software-render harness for the look

Not game content: `tools/` carries a `.gdignore`, so Godot never imports this folder and the game
never loads it. It exists so a desktop/CI machine without a GPU can render real frames of the look
package (shaders, materials, textures, post pass) and save them as PNGs.

`render_look.gd` is a `SceneTree` script. It builds a small test room from the material library
(`assets/materials/*.tres`): a 6 x 6 m room with a 24 m corridor, props, debris and cobweb quads,
window glass, a lit bulb and a row of material cubes. It renders into a 640 x 360 `SubViewport`, which
a `SubViewportContainer` (stretch shrink 2, nearest filter) draws through `post_retro.tres`, the way
`Main` does. It sets the environment and lights by tech.md section 8 and level_art B2.2/B2.4/B2.5
(ambient #1A2230 at 0.10, exponential fog 0.045, torch #FFF1D0 at 3.0, 24 degrees, attenuation 0.7,
range 16, player glow #5A6A82 at 0.12). For each shot it saves the final 1280 x 720 window image and
the 640 x 360 internal image (`*_internal.png`, before the post pass).

| Shot | What it is for |
|---|---|
| 01 / 02 | Torch-lit room with and without the post pass (colour depth, dither) |
| 03 | The same view, torch off |
| 04 | Room under a warm flood light (textures, world UVs, grime) |
| 05 | Row of material cubes under a flood light (box UV mode, palette) |
| 06 / 07 / 08 | One close-up with vertex snap at 180 rows, off, and at 60 rows (wobble check) |
| 09 / 10 | level_art B2.4 T1: plaster wall 1 m away and furniture about 2.8 m away, torch off |
| 11 / 12 | T3: plaster panel at 3 m; doors at 12 m and 18 m down the corridor |

## Packages it needed (Ubuntu 24.04 container)

`xvfb` (provides `xvfb-run`) and `mesa-vulkan-drivers` (lavapipe, the Vulkan software rasteriser).
`libgl1-mesa-dri` was already present. Install:

```
apt-get update && apt-get install -y xvfb mesa-vulkan-drivers
```

## How to run (from the repo root)

Run `--import` once first if textures changed. Then:

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path projects/not-a-sound \
    --rendering-driver vulkan --rendering-method mobile --resolution 1280x720 --audio-driver Dummy \
    -s res://tools/render/render_look.gd -- --out=/tmp/look_shots
```

The first lines printed must say `Vulkan ... - Forward Mobile - ... llvmpipe`: that is the game's own
`mobile` renderer running on lavapipe. Without `--rendering-method mobile` Godot picks Forward+ for a
`-s` script run. The run prints one `render_look: saved ...` line per shot and quits by itself (about
30 s on a CPU). With several agents in one checkout, wrap the command in the shared `flock` and a
`timeout`.

The harness turns off the project's `canvas_items` stretch on its own window
(`content_scale_mode = DISABLED`); with it on, the 2x view is rescaled and cropped.

## What the first run showed (December 2026, Godot 4.4.1, Mesa 25.2.8 lavapipe)

- All six surface shaders and the post shader compile and draw on the Vulkan `mobile` renderer; no
  `SHADER ERROR`.
- Post pass: the output holds only multiples of 255/31 (32 levels per channel); the 4 x 4 Bayer pattern
  is visible on gradients and locked to the 2 x 2 screen pixels of one internal pixel; the mean
  brightness with and without the pass is the same (4.22 vs 4.23).
- Vertex snap: 180 rows changes ~3,800 internal pixels against snap off (edges step on a 2-pixel grid,
  small cracks open at T-junctions); 60 rows gives obvious staircase edges. `VERTEX` lighting and fog
  are unaffected.
- Box UV mode puts one texture per `BoxMesh` face; world UV mode tiles walls, floors and ceilings.
- Darkness: torch off, a plaster wall 1 m away peaks at #16191C internal (T1 asks for about #14171C or
  darker); at 3 m and beyond the frame is black. Furniture at about 2.8 m is black, not "dark grey" -
  that is ambient / player-glow tuning (LookSettings and the player), not a look-package value.
- T3: torch hot spot on plaster at 3 m is about #BEB36E, not clipped. The door at 12 m is lit; the door
  at 18 m is still faintly visible (T3 wants nothing at 18 m) - torch / fog tuning, again outside look.

## render_game.gd: frames of the whole game

`render_game.gd` runs the real `scenes/main.tscn` (with the project's own stretch, so Main composes
the 640 x 360 world view, post pass, HUD and screens as on the phone). It drives the game only
through its API (Game, Controls, PlayerBase, StalkerBase, DoorBase, LightBase) and the tech.md 7
debug starts (`after_breakout`, `armed`, `finale`). It saves 38 numbered moments: title, the start
room with the torch off and on, the eleven rooms, the interactions, hiding, the stalker at 6 m and
2 m, the attack, the pistol and the muzzle flash, the cellar and nest, the front door, the death and
escape screens, pause, options and the play HUD at 1920 x 1080 and 1920 x 1440. For 3D frames it
also saves the world view before the post pass, in `internal/`. Two harness liberties: the player is
placed with `warp_to` instead of walking, and the stalker is frozen (process_mode DISABLED) while
it is posed or parked out of the way. It takes about 4 to 5 minutes on lavapipe.

```
xvfb-run -a -s "-screen 0 1920x1440x24" godot --path projects/not-a-sound \
    --rendering-driver vulkan --rendering-method mobile --resolution 1920x1080 --audio-driver Dummy \
    --fixed-fps 60 -s res://tools/render/render_game.gd -- --out=/tmp/game_shots
```
