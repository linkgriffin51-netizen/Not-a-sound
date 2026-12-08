# QA 1 - Art Director's review of the joined game

Reviewed against `docs/specs/level_art.md`. Evidence: the 47 frames of the game renderer
(`shots/game/`, with their 640 x 360 internal frames), the package frames (`shots/look`, `shots/stalker`,
`shots/player`, `shots/gun`), the renderer's `shots.json` (15 faults), the build notes, and the scenes,
scripts, materials and textures named in each finding. Frames were measured with `lum.py` and small
throwaway scripts; nothing in the game was changed.

## Verdict

The house, the torch, the screens and the retro look are built to the spec and read well wherever a
light is on. **The game is not ready for the owner's first play-test**, for three reasons, and two of
them are faults of my own spec, not of the build:

1. **Torch off, nothing can be seen.** Six frames are 96-99 % black. The player glow I specified
   (energy 0.12, range 3.2, attenuation 1.5) gives values the 10-bit buffer and the 32-level pass crush to
   zero. The spec's own test T1 cannot be met with the spec's own numbers. ART-01, ART-02.
2. **The stalker does not read.** Its head was built as a double cone 0.42 m deep, the seam is buried
   inside it, the face points at the floor whenever it runs or grabs, and its "pale" parts are not pale.
   From a closet it cannot be found at 1.5 m. ART-04 to ART-09.
3. **The hiding masks are lighter than the dark they mask** (my spec said Ink; the world's black is
   blacker), and the HUD shows through the pause, options and note screens. ART-03, ART-10.

Requirements checked against evidence: **73. Met: 47.** By part: level content 8 of 15 (the 7 misses are
unbuilt P1 dressing), art bible 4 of 4, rendering and light 11 of 16, stalker 5 of 11, effects 3 of 5,
viewmodels 5 of 6, UI 11 of 16.

Not judged here (no evidence possible on this machine): the look on the phone's screen, frame rate,
touch feel, sound. See "For the owner".

## Findings

| Id | Severity | Package | Title | Fix now |
|---|---|---|---|---|
| ART-01 | blocker | look | Torch-off darkness: the player glow is too weak to pass T1 | yes |
| ART-02 | blocker | player | Glow falloff and the halving in hiding spots | yes |
| ART-03 | major | ui | Hiding masks are lighter than the world's black | yes |
| ART-04 | blocker | stalker | The head is a double cone 0.42 m deep, not an ovoid | yes |
| ART-05 | major | stalker | The face seam is buried and never shows | yes |
| ART-06 | blocker | stalker | The face points at the floor when it walks, runs and grabs | yes |
| ART-07 | major | stalker | The pale hands, shins and feet are not pale | yes |
| ART-08 | major | stalker | Attack: the hands never frame the camera | yes |
| ART-09 | major | stalker | Death camera aims at a fixed marker, so the face slides out of frame | yes |
| ART-10 | major | ui | HUD shows through pause, options and the open note | yes |
| ART-11 | minor | look | Beam dust: grey squares floating outside the cone | yes |
| ART-12 | minor | tests_tools | Renderer frames 23 and 25 do not show what their names say; T2 has no frame | yes |
| ART-13 | minor | gun | The pistol is a slab: hand and grip are below the frame | no |
| ART-14 | minor | ui | Ammo text must move when the pistol pose changes | no |
| ART-15 | minor | ui | The two key icons cannot be told apart | no |
| ART-16 | minor | level | P1 dressing never built: what waits and in what order | no |
| ART-17 | polish | look | Cellar brick: whitewash flecks read as confetti | no |
| ART-18 | polish | ui | Note paper has straight edges and no stain | no |

## The renderer's 15 faults, ruled

| # | Fault | Ruling |
|---|---|---|
| 0 | Stalker invisible from the closet (25) | Confirmed. Causes: ART-01, 02, 03, 06, 07. Note the stalker stood 1.5 m from the hidden camera, not in the far doorway |
| 1 | No seam slit (24, 26) | Confirmed. ART-05 (cause in ART-04) |
| 2 | Attack lacks hands, face drifts down (26) | Confirmed. ART-06, 08, 09 |
| 3 | T1 darkness (02, 14, 16, 21, 29) | Confirmed, and it is the spec's fault. ART-01, 02 |
| 4 | TouchControls passes a freed node | Dismissed: already fixed. `scripts/ui/touch_controls.gd` lines 304-308 now test `is_instance_valid(target)` alone. Not an art matter |
| 5 | HUD text through pause and options (35, 36) | Confirmed. ART-10 |
| 6 | Note close hint under the tutorial pill; paper chunky (19) | Hint: confirmed, ART-10. Paper: corrected. It reads as paper and the text is clear; the missing ragged edge is polish, ART-18 |
| 7 | Ammo text over the muzzle flash; flash one frame late (28) | Dismissed. The flash sprite lasts 0.05 s (3 frames, f2-f4, as specified) and the text is clear before and after. The one-frame delay is the harness pressing FIRE between frames. The text moves anyway under ART-14 |
| 8 | "Tap for light" shown while the torch is on (11) | Not an art ruling: tutorial triggers belong to the Game Director. The pill itself is drawn to spec |
| 9 | Beam dust outside the cone (03, 04, 10, 29) | Confirmed for 03, 04, 10, 32: ART-11. Corrected for 29: the torch is dead there and the dust is off; those specks are whitewash flecks of `wall_brick` caught by the glow, ART-17 |
| 10 | Window slats float in black (06, 16) | Dismissed as a fault of the windows. The night gaps render as specified (`flat_night`, #0E131A, unshaded). They float because the wall round them is black: ART-01. The boards' wide gaps are my spec's arithmetic and are accepted as built (appendix R9). Beyond 4 m, blue slits in black are the landmark the spec wants |
| 11 | Pistol is a slab with no hand; torch viewmodel large (27, 31, 37) | Pistol: confirmed, the spec's rest pose hides the hand, ART-13. Torch: dismissed. Lens at 31 % across, 87 % down as specified; in lit frames (`shots/player/02_lit_torch_on`) it reads as a fist on a yellow torch, and it sits under the left thumb |
| 12 | Stalker arms bend outward (23) | Corrected. Frame 23 shows the run pose (arms straight out in front), because the forced patrol saw the torch and chased. The walk pose is right: `shots/stalker/walk_front.png`. Harness: ART-12 |
| 13 | Stray yellow and red object in the bathroom (09) | Dismissed. It is the player's own torch (yellow body, B5.2) at the bottom-left of every play frame |
| 14 | The two key icons are identical (31, 37) | Confirmed. ART-15 |

## Findings in full

### ART-01 - Torch-off darkness: the player glow is too weak to pass T1 (blocker, look, fix now)

**Where.** `assets/look/look.tres` (`glow_energy`, `glow_range`); spec B2.4 glow row and T1.

**Evidence.** `lum.py` share of pixels under 5 % luma: 02 97.7 %, 14 96.7 %, 16 97.2 %, 21 98.0 %,
25 98.6 %, 29 97.1 %. Internal frame 02: the washing machine front 2.2 m away (box x 262-338, y 272-292)
has mean luma 4.7 of 255; the wall above it 0.0. Internal 16: the wall beside the window 0.0. The look
package's own `09_t1_dark_wall_1m_internal.png` shows plaster at 1 m at luma 8.6, and
`10_t1_furniture_internal.png` is 100 % black. `look.tres` holds exactly the spec's values, so the build is
right and the spec is wrong: 0.12 at attenuation 1.5 puts everything past 1 m under the smallest step the
renderer keeps (display levels go 0, 6, 13, 18 ... before the 32-level pass).

**Ruling.** In `look.tres`: `glow_energy` 0.12 -> **0.6**; `glow_range` 3.2 -> **5.0**. Colour stays
#5A6A82. `ambient_energy` stays 0.10, `ambient_color` #1A2230, fog 0.045, torch 3.0: do not touch them.
With ART-02 this must give, at brightness 1.0, on a plaster wall facing the camera: about luma 31 at 1 m,
20 at 2.5 m, 17 at 3 m, 8 at 4 m, black from 5 m. Dark wood and the red rug stay near black and show as
silhouettes against the walls: that is intended. The brightness slider keeps its range 0.5-2.0 and keeps
multiplying exactly three things: ambient energy, player glow energy, title glow energy. The title glow
(0.5, range 4.5, attenuation 1.5) does not change. T1 is rewritten in the spec (appendix R1).

**Acceptance.** (a) `tools/render/render_look.gd`: in `09_t1_dark_wall_1m_internal.png` the box
x 260-380, y 140-220 has mean luma between 24 and 40 (today 8.6), and `10_t1_furniture_internal.png` has
less than 90 % of its pixels under luma 13 (today 100 %). (b) `tools/render/render_game.gd`: `lum.py`
share under 5 % for `02_start_torch_off` and `16_dark_room_torch_off` lies between 45 % and 92 % (today
97.7 and 97.2); in internal 02 the box x 262-338, y 272-292 has mean luma 18-50 (today 4.7); in internal
16 the box x 300-420, y 60-140 has mean luma 4-30 (today 0.0). If a value falls outside its range, move
`glow_energy` only, 0.1 at a time, and measure again.

### ART-02 - Glow falloff and the halving in hiding spots (blocker, player, fix now)

**Where.** `scenes/player/player.tscn` node `Head/Camera/Glow` (`omni_attenuation` 1.5);
`scripts/player/player.gd` `glow_hiding_factor` 0.5; `scripts/test/test_player.gd` line 774.

**Evidence.** As ART-01. Attenuation 1.5 also makes the glow a lamp: it is 6 times stronger at 0.3 m
than at 1 m, so any value that reaches 2.5 m whites out a wall the player leans on. Frame 25: with the
glow halved in the closet nothing at all shows between the slats, at 1.5 m (frame centre max luma 17).

**Ruling.** `Head/Camera/Glow.omni_attenuation` = **0.5** (the scene's stored energy and range follow
`look.tres`, as the script already sets them). `glow_hiding_factor` = **1.0**: the glow is no longer
halved inside hiding spots; the mask is what restricts the view. No other light changes.

**Acceptance.** A test in `test_player.gd` that fails today: `Glow.omni_attenuation` is 0.5, and while
hiding `get_glow_energy()` equals `look.glow_energy x Settings.brightness` (line 774 expects x 0.5 today).
Then the frame checks of ART-01.

### ART-03 - Hiding masks are lighter than the world's black (major, ui, fix now)

**Where.** `assets/ui/overlays/ui_slats_closet.png`, `ui_slats_locker.png`, `ui_underbed.png`; spec B6.6.

**Evidence.** Composed frame 21: the bed's underside (box x 300-1500, y 100-400) is (4.9, 5.8, 7.7) and
the open gap below it is (0, 0, 0). Frame 25: slat rows (2.9, 3.8, 4.8), gaps (0, 0, 0). The picture is
inverted: the mask glows and the room is the hole. The textures are Ink (5, 6, 8) as my spec asked.

**Ruling.** Every texel of the three masks that is not fully clear has RGB **(0, 0, 0)**; alpha is
unchanged. The two "faint board lines" of `ui_underbed` become #0A0C10. Nothing else in the UI changes
colour.

**Acceptance.** A check that every texel with alpha above 0 in the three PNGs is (0, 0, 0) or #0A0C10
(today (5, 6, 8)). Re-render 21 and 25: no mask pixel is lighter than the darkest pixel seen in a gap.

### ART-04 - The head is a double cone 0.42 m deep, not an ovoid (blocker, stalker, fix now)

**Where.** `scenes/stalker/stalker.tscn`: `SphereMesh_face`, `SphereMesh_back` (radius 0.085,
height 0.21, radial_segments 8, rings 2, is_hemisphere) on nodes `Face` and `BackOfHead`.

**Evidence.** For a hemisphere Godot's `height` is the dome's own depth, and with 2 rings the widest ring
is 0.866 of the radius. Each dome is therefore 0.21 deep and 0.147 wide: a head 0.147 x 0.242 x 0.42 m
against the spec's 0.17 x 0.28 x 0.21. Frames 24 and 26: the face is a white kite with a point, not an
egg. `shots/stalker/attack_grab_side.png` shows the long cone.

**Ruling.** Both domes: `radius` 0.085, `height` **0.105**. `Face`: `radial_segments` 10, `rings` 5.
`BackOfHead`: `radial_segments` 10, `rings` 3 (odd ring counts put one ring exactly on the join). Node
transforms stay as they are (vertical scale 1.647). Result: 0.17 wide, 0.28 high, 0.21 deep, front apex at
Head-local (0, 0, -0.105). The stalker's triangle budget rises from 450 to **560**.

**Acceptance.** A test in `test_stalker.gd`: the joint bounding box of `Face` and `BackOfHead` in Head
space is 0.17 x 0.28 x 0.21 within 0.01 on each axis (today 0.147 x 0.242 x 0.42). Re-render
`tools/render/render_stalker.gd`: `lit_close_face.png` shows an egg with no point.

### ART-05 - The face seam is buried and never shows (major, stalker, fix now)

**Where.** `scenes/stalker/stalker.tscn` node `Seam` (box 0.004 x 0.16 x 0.02 at Head-local
(0, -0.03, -0.103)); `scripts/stalker/stalker_visual.gd` `_apply_seam()`, `seam_widths`.

**Evidence.** The seam's front face is at z -0.113; the face cone's surface on that line is at up to
z -0.21. The script does widen it (0.03 in `run`, 0.05 in `attack_grab` and `tear_open`), but in frames 24
(2 m, where 3 cm is 4 pixels) and 26 (0.5 m, where 5 cm is 27 pixels) the white face is unbroken.

**Ruling.** After ART-04. `Seam` becomes a plain Node3D at Head-local (0, 0, 0); the script goes on
scaling its x (rest width 0.004, so scale = width / 0.004). It holds two `flat_ink` boxes, each
0.004 x 0.072 x 0.012 (width x length x depth), lying along the face's centre ridge:
`SeamUpper` centre (0, 0.0344, -0.0950), rotated +11.4 degrees about X; `SeamLower` centre
(0, -0.0344, -0.0950), rotated -11.4 degrees about X. Their outer faces then stand 3 mm proud of the face
along the whole 0.14 m. Widths stay: 0.004 at rest, 0.03 in `run`, 0.05 in `attack_grab` and `tear_open`,
and the change is instant (a snap, not a tween). The seam is 0.14 long and centred on the face (the spec
said 0.16, lower two thirds).

**Acceptance.** A test: a ray cast from 0.5 m in front of the head along Head +Z at heights y -0.06,
-0.03, 0.03 and 0.06 meets a seam box before the face mesh (today it meets the face). Re-render internal
`24_stalker_2m_chase.png`: inside the bright face (luma 90 or more) there is a dark vertical slit (luma 30
or less) 3-5 px wide and at least 14 px tall (today none). `26_attack_0.5s`: the slit is at least 20 px wide.

### ART-06 - The face points at the floor when it walks, runs and grabs (blocker, stalker, fix now)

**Where.** `scripts/stalker/stalker_visual.gd` `_apply_head()` (sets yaw and roll only) and the pose
tables (`_pose`, `_gait`, `_grab_keys`); rest pitches Chest -12, Neck -13, Head +10 in `stalker.tscn`.

**Evidence.** The head inherits every trunk pitch. Summed, the face looks 21 degrees below level in
`stand`, 27 in `walk`, about 50 in `run` and more at the last `attack_grab` key. Frame 24: at 2 m the
camera sees the top of the head and the hunched back. Frames 26: the face tips down and away during the
grab. Frame 25: the prowling stalker 1.5 m away shows the closet only the dark back of its skull. Where
the pose throws the head back it reads at once: `28_muzzle_flash_f2` (stagger), a clear pale face at 3.5 m.

**Ruling.** The Head pivot's pitch is set every step so that the face's forward axis (Head -Z), measured
in the world, points:

| Animation | Where the face points |
|---|---|
| `run`, `attack_grab` | Straight at the player's camera (yaw and pitch), within 8 degrees |
| `tear_open`, `inspect_bend` | Straight at the hidden camera of the spot it is at, within 8 degrees (`inspect_bend` keeps its slow smooth move) |
| `listen`, `breakout_stand`, `inspect_stand`, `shove_door` | Level (0 degrees), with the usual ticking yaw |
| `stand`, `walk`, `walk_alert`, `prowl`, `nest_paw` | 10 degrees below level, with the usual ticking yaw |
| `flee`, `stagger`, `cower`, `sleep_curl` | As keyed now (no correction) |

The neck may bend up to 70 degrees back from the chest line to do it; beyond that it holds 70. Trunk and
limb keys do not change.

**Acceptance.** A test in `test_stalker.gd`, failing today: with a target 1.5 m in front of the root at
height 1.6, after `run` and after the last key of `attack_grab` the angle between Head's world -Z and the
line from the Head pivot to the target is 8 degrees or less (today about 50); in `walk` and `stand` the
face's forward axis is 10 +/- 5 degrees below level (today 27 and 21). Re-render `24`: the ART-05 slit
check passes, which it cannot while the face looks down.

### ART-07 - The pale hands, shins and feet are not pale (major, stalker, fix now)

**Where.** `assets/materials/stalker_skin_pale.tres` (texture `stalker_skin`, tint (1.8, 1.8, 1.8)).

**Evidence.** The `stalker_skin` texture averages (19, 21, 24); times 1.8 that is about (34, 38, 43), a
dark grey no lighter than the shadows. The face texture averages (195, 190, 174). Frames 23-26: no hand,
shin or foot can be found, lit or unlit. These parts exist to be seen from under a bed and round a door.

**Ruling.** `stalker_skin_pale.tres` uses the **`stalker_face` texture** with tint
**Color(0.63, 0.63, 0.63)**: a dirty bone of about #7A766B in full light, half the brightness of the
face. No new texture. It stays lit (`psx_lit`), never unshaded: the stalker must not glow. How it reads in
the dark is carried by three things only: the bone face, these pale ends, and its black body against
walls the glow now reaches (ART-01). Under the glow alone: head faintly pale to 3 m, gone by 5 m (T5).

**Acceptance.** A check: mean of the material's texture times its tint has luma between 100 and 135
(today about 38). Re-render `tools/render/render_stalker.gd` `walk_front.png`: hands and shins are at
least 3 times the luma of the chest (today under 2 times).

### ART-08 - Attack: the hands never frame the camera (major, stalker, fix now)

**Where.** `scripts/stalker/stalker_visual.gd` `_grab_keys()`: `_pose(-15, _arms(80, 20))` x 2,
`_pose(-22, _arms(115, 5))` x 3, `_pose(-30, _arms(135, 0))` x 1.

**Evidence.** Internal frames `26_attack_0.2s` to `0.6s`: no pixel of luma 40 or more in the side bands
(x 90-210 and x 430-550, rows 40-280) in any of them. The straight arms end level, 0.16 m below the
camera and 0.4 m behind it: the hands pass the player's ears unseen.

**Ruling.** The grab, for a standing victim whose camera is 1.0 m in front of the root at 1.6 m: six
keys of 0.1 s each, filling ATTACK_S (0.6, unchanged):

| Time | Picture |
|---|---|
| 0.0 s | Seam snaps to 5 cm. Face locks on the camera (ART-06) |
| 0.0-0.2 s (keys 1-2) | Trunk 15 degrees forward. Arms reach straight at the victim at chest height (`_arms(80, 20)` as now) |
| 0.2-0.3 s (key 3) | Trunk 22 degrees. Elbows fold: forearms swing up (start from `_arms(90, 70)`) |
| 0.3-0.6 s (keys 4-6) | Trunk 30 degrees. Final pose, held: upper arms hang forward 34 degrees from straight down (world), elbows bent 131 degrees, so both forearms stand upright 0.30-0.35 m in front of the lens, 0.21 m left and right of it, palms at lens height, fingers up and splayed (start from `_arms(76, 131)`). The front of the face is 0.35-0.45 m from the lens |
| 0.6 s | The player dies. The pose holds |
| 0.6-0.9 s | The camera is wrenched onto the face (ART-09) |
| 0.9-1.5 s | Held: face centred, 45-60 % of the screen height, seam a black gap down its middle, one forearm and hand standing in each outer quarter of the frame. Then the cut to black |

**Acceptance.** Re-render internal `26_attack_0.5s.png`: each side band (x 90-210 and x 430-550, rows
40-280) holds at least 300 px of luma 40 or more (today 0 and 0), and the bright face lies between x 200
and x 440.

### ART-09 - Death camera aims at a fixed marker, so the face slides out of frame (major, stalker, fix now)

**Where.** `scripts/stalker/stalker.gd` `get_head_position()` (returns the root's `Head` Marker3D at
y 1.85); used by `scripts/player/player_death.gd` for the wrench.

**Evidence.** In `attack_grab` the head pivot is about 0.5 m forward of the root and at 1.55 m; the
marker stays at 1.85 m over the root. Frames 26: the bright face's centre is at (286, 261) of 640 x 360 at
0.5 s and still sinking, so the wrench turns the camera to empty air above it.

**Ruling.** `get_head_position()` returns the world position of the visual head: the animated `Head`
pivot (the centre of the ovoid), in every state. The marker may stay for other uses.

**Acceptance.** A test: at the last key of `attack_grab`, and in `run`, `get_head_position()` is within
0.02 m of the visual Head pivot's global position (today 0.3 m or more away). A new renderer frame
`26_attack_0.9s` (ART-12): the centre of the bright face is within 32 px of (320, 180).

### ART-10 - HUD shows through pause, options and the open note (major, ui, fix now)

**Where.** `scripts/ui/hud.gd` line 10 (`visible_states` includes `paused` and `reading`) and
`_on_state_changed`; `scenes/ui/screens.tscn` (Pause dim 0.7, Note dim 0.6, `Note/Hint`).

**Evidence.** Frame 35: battery, keys, objective, "Open / hold: quietly" (printed across the OPTIONS
button), "2 / 2" and the tutorial pill all show through the dim; each of those boxes has max luma 72.9.
Frame 36: the same round the options panel. Frame 19: "tap to close" is printed on top of the tutorial
pill and cannot be read.

**Ruling.** In states `paused` and `reading` every HUD element is hidden: status panel (battery, keys),
objective line, prompt, reticle, ammo text, thought line, tutorial pill, stamina arc, breath ring. The
hiding mask and the vignette stay, because they are part of the frozen picture. The dims stay 70 % and
60 % Ink. Nothing moves: with the pill gone the note's hint at y 980 is clear.

**Acceptance.** Re-render `35_pause`, `36_options`, `19_note_open`. In composed 35 the boxes
x 90-260 / y 60-180, x 760-1160 / y 50-100, x 800-1120 / y 940-990 and x 1200-1300 / y 795-845 each have
max luma 55 or less (today 72.9 each); the first three likewise in 36. In 19 the band y 950-1000 holds one
line of text, "tap to close".

### ART-11 - Beam dust: grey squares floating outside the cone (minor, look, fix now)

**Where.** `scenes/fx/beam_dust.tscn` (speck box 0.015 m, 12 emission points with x to +/-0.45 at
depths from 0.5 m, unshaded `flat_speck`).

**Evidence.** Frames 03, 04, 10, 32: grey squares hang in unlit black beside the beam; in 32 two of them
are about 10 x 6 internal pixels. At 0.5 m a 0.015 m box is 8 px; the spec asks 2-3 px, within the cone.
At 0.5 m the cone is only 0.22 m in radius, so half the points start outside it.

**Ruling.** Speck box **0.008 m**. The 12 emission points become: (0.10, 0.05, -1.0), (-0.15, 0.10, -1.2),
(0.20, -0.12, -1.4), (-0.05, -0.25, -1.6), (0.30, 0.15, -1.8), (-0.35, -0.05, -2.0), (0.05, 0.40, -2.2),
(-0.25, 0.30, -2.4), (0.45, -0.20, -2.6), (-0.40, -0.35, -2.8), (0.15, -0.45, -2.9), (-0.10, 0.20, -3.0).
Amount, lifetime, speed and colour stay. It stays hidden whenever the torch gives no light, as now.

**Acceptance.** `test_look.gd`: the speck mesh is 0.008 m and every emission point satisfies
sqrt(x^2 + y^2) <= 0.30 x |z| with |z| >= 1.0 (today 7 of 12 fail). Re-render 03, 04, 10, 32: no speck is
larger than 3 x 3 internal px and none lies outside the lit cone.

### ART-12 - Renderer frames 23 and 25 do not show what their names say; T2 has no frame (minor, tests_tools, fix now)

**Where.** `tools/render/render_game.gd` `_stalker_views()`, `_death()`, `_armed_views()`.

**Evidence.** 23 ("6 m hallway, walking") shows the run pose: the forced `patrol` saw the torch and
chased. 25 ("doorway from closet") has the stalker at (9.8, 0, 6.35), 1.5 m from the hidden camera, in
`search`. No frame is taken after the death wrench, none looks from the cellar at the stair opening.

**Ruling.** 23: the stalker at (11.7, 0, 3.7) frozen in the `walk` pose, facing the player. 25 stays as
it is and is renamed `25_stalker_1.5m_from_closet`; a new `25b_stalker_3m_from_closet` has it 3.0 m from
the hidden camera on the same line, standing (`inspect_stand`). New `26_attack_0.9s` (after the wrench)
and `26_attack_1.2s`. New `29b_cellar_stair_slot`: torch dead, from the middle of the cellar's east half
looking at the stair opening.

**Acceptance.** The six frames exist; 23 shows hanging arms; in internal `25` the head shows between the
slats as at least 60 px of luma 25 or more (today the frame centre's max is 17), and in `25b` as at least
20 px of luma 13 or more.

### ART-13 - The pistol is a slab: hand and grip are below the frame (minor, gun, after the first play-test)

**Where.** `scenes/gun/pistol.tscn` rest pose; spec B5.1 (muzzle at (0.07, -0.10, 0.24), toe-in 3).

**Evidence.** Frames 27, 37, `shots/gun/02_lit_drawn`: a grey bar from 60 % across, 77 % down to the
bottom edge. The back of the slide sits 0.125 m from the lens and 0.10 below it, which is off the bottom
of the screen; the gun notes say the same. The build follows the spec; the spec's pose is wrong.

**Ruling.** Rest pose: muzzle at **(0.07, -0.06, 0.28)** (right, up, forward), toed in **10** degrees,
rolled 4 degrees inward, level. On screen: muzzle about 60 % across, 66 % down; back of the slide about
70 % across, 73 % down; the fist from 86 % down to the bottom edge. Draw, holster, fire, reload and sprint
keep their offsets from the new rest pose. The 0.30 m rule holds (muzzle 0.295 m).

**Acceptance.** Re-render `27_pistol_lit_room`: skin-grey fist pixels (the `viewmodel_atlas` hand cell)
are on screen below the gun (today none), and the gun's top edge is above 70 % of the screen height
(today 76 %).

### ART-14 - Ammo text must move when the pistol pose changes (minor, ui, with ART-13)

**Where.** `scenes/ui/hud.tscn` ammo label; spec B6 (right edge x 1290, centre y 820).

**Evidence.** With the ART-13 pose the slide runs under x 1160-1340, y 710-930: the present text would be
printed on the gun.

**Ruling.** Together with ART-13, not before: the ammo text is centred on **(1400, 700)**, above the
FIRE ring, same size and colours.

**Acceptance.** Re-render `37_play_hud` after ART-13: "2 / 2" is centred on (1400, 700) and no gun pixel
lies under it.

### ART-15 - The two key icons cannot be told apart (minor, ui, after the first play-test)

**Where.** `assets/ui/icons/ui_icon_key_study.png`, `ui_icon_key_front_door.png` (64 x 64).

**Evidence.** The two files differ in 117 of 4096 pixels: a small shape at the top of the bow. Frames 31
and 37: at HUD size the two are the same key.

**Ruling.** Shape, not colour. `ui_icon_key_study`: as now (open ring bow), plus a ribbon of two strokes
4 px wide and 20 px long hanging from the bow. `ui_icon_key_front_door`: the bow is a **solid square
22 x 22 px** with no hole, and the bit has two teeth.

**Acceptance.** The two icons differ in at least 600 pixels (today 117); in `37_play_hud` one bow is a
ring and the other a filled square.

### ART-16 - P1 dressing never built: what waits and in what order (minor, level, after the first play-test)

**Where.** Build notes of level and stalker; `scripts/tools/house_layout_items.gd`, `house_builder.gd`.

**Evidence.** Not built: deco quads and boxes, porch roof, posts and steps, V2 scratch decals, skirting
and door-face trims, kitchen tile band, window reveals, rain streaks on `window_utility`, the stalker's
doorway head dip, the P2 dazzle. Frames 04-12 and 32 read as rooms and as "outside" without them.

**Ruling.** None of these is needed for the first play-test. After it, in this order: (1) V2 scratch
decals; (2) skirting and door-face trims; (3) the stalker's doorway head dip; (4) deco; (5) porch roof,
posts and steps; (6) tile band, window reveals, rain streaks. The dazzle (B5.3) is withdrawn: with the new
glow it would black the screen after every shot.

**Acceptance.** After the play-test: `Rooms/kitchen` holds the V2 scratch decals from `door_cellar`
toward `door_kitchen_hall` once S2 has played (today none).

### ART-17 - Cellar brick: whitewash flecks read as confetti (polish, look)

**Where.** `assets/textures/wall_brick.png` (0.73 % of texels above luma 140, up to (211, 205, 184), on
a brick that averages (67, 44, 37)).

**Evidence.** Frame 29: about 300 px of blue-grey flecks hang in a black frame. `28_muzzle_flash_f2`,
30: the walls look sprinkled.

**Ruling.** No fleck brighter than **#8C8578**, none larger than 2 x 2 texels.

**Acceptance.** No texel of `wall_brick.png` has luma above 140 (today 0.73 %).

### ART-18 - Note paper has straight edges and no stain (polish, ui)

**Where.** `assets/ui/overlays/ui_paper.png`; spec B6 (ragged edge, one stain).

**Evidence.** Frame 19: a clean rectangle with two fold lines.

**Ruling.** A ragged alpha edge on all four sides (notches 2-6 px deep at the texture's size) and one
tea-ring stain in the lower right quarter, no darker than 85 % of the paper colour so the text stays clear.

**Acceptance.** `ui_paper.png` has clear texels inside its outer 6 px on every side (today none).

## For the owner

Things only the phone can show, most important first.

1. **How dark is dark.** Stand in the living room with the torch off. Good: you can make out the walls,
   the door frame and the sofa as a black shape out to about two and a half metres, and nothing at five.
   Too dark or too bright: Options, Brightness. If the middle of the slider is wrong, change
   `glow_energy` in `assets/look/look.tres` (0.6; try 0.4 or 0.8).
2. **The stalker in the dark.** From a closet, watch it search. Good: a black shape with a faintly pale
   head and hands at two to three metres, nothing at five; it never looks lit from inside. If you cannot
   find it: `glow_energy` up. If it looks like a lamp: lower the tint in
   `assets/materials/stalker_skin_pale.tres` (0.63) or `stalker_face.tres`.
3. **The grab.** Get caught with the torch on and with it off. Good: one beat of hands coming up either
   side, then its face filling the middle of the screen with the black seam open, then black. If the face
   is a blank white blob under the torch: lower the tint in `assets/materials/stalker_face.tres`.
4. **The cellar.** The torch is dead there by design. Good: you can always see the furnace's red and walk
   to it; shapes near you are faint. If you are lost at the foot of the stairs: raise `light_energy` of
   `Rooms/cellar/Lights/FurnaceGlow` (0.7; try 1.4) and its `omni_range` (5.5; try 8).
5. **The torch.** Good: a cream spot with a soft ring, the end of the hallway clearly lit, the edges of
   the screen dark. Washed out: lower `flashlight_energy` in `look.tres` (3.0). If the ring looks like a
   printed pattern: remove the projector texture on `Flashlight` in `player.tscn` and set its
   `spot_angle_attenuation` to 1.2.
6. **Pixel and dither.** Good: chunky but steady; the dot pattern does not crawl when you stand still.
   If it swims: `dither_enabled` off in `look.tres`. If distant things flicker: `snap_rows` 180 -> 240.
7. **Hiding views.** Closet and under the bed. Good: the slats and the bed are the blackest thing on
   screen and what you see between them is dim but there.
8. **Frame rate** in the hallway with the bulb on and the torch on. If it stutters, say so: the first
   thing to give is the torch's shadow.
