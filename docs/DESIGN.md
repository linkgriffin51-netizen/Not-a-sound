# Not a Sound - design summary

Chapter One: The Coyle House. A first-person horror game for a phone held sideways (landscape, 1920 x 1080),
Godot 4.4, GDScript, made and play-tested in Xogot. One level, one enemy, 10-15 minutes on a first run.
No music: sound effects only.

**Logline.** Trapped in a rotting house where every way out has been nailed shut from the inside, you must
creep, hide and scavenge your way to the front door while something that hunts by sound and light walks
the floors with you.

This is the short version. The full plan is in `docs/specs/`: `brief.md` (rules, numbers), `tech.md` (code),
`level_art.md` (floor plan, look), `sound.md` + `sfx_manifest.json` (every sound). The specs win over this page.

## The escape chain

1. `utility_room`: you climbed in through the window and it dropped shut. Read `note_01`.
2. `kitchen`: read `note_02`, take the first battery, rattle the padlocked cellar door. Something below stirs.
3. `foyer`: the front door is boarded (3 boards) and deadbolted. You need a crowbar and a key.
4. `child_bedroom`: smash the piggy bank (hold 0.8 s, heard everywhere) for `key_study`. The thing breaks
   out of the cellar: three blows, the door bursts, the kitchen and hallway lights die.
5. Hide. It searches the room; hold your breath while it stands at your hiding spot.
6. `study` (unlock with `key_study`): pistol with 2 rounds, `key_front_door`, `note_04`.
7. `cellar` (no light works down there; the torch dies on the third stair): take the crowbar and ammo.
   Taking it sends the thing back down to its nest - get past it in the dark. Steps 6 and 7 in either order.
8. `foyer`: pry three boards (3 s each), turn the deadbolt (1.5 s), drag the door open (2 s). Every board
   that comes free is heard everywhere; it comes, you hide in the foyer closet, it leaves, you go on.
9. Step over the threshold. Escape. (Dying at any point restarts the level: there are no checkpoints.)

## Rooms

Ground floor at y 0, cellar floor at y -2.6. About 205 m2 in all.

| Room id | Size (m) | Floor | What it is for | Hiding spots |
|---|---|---|---|---|
| `utility_room` | 3.0 x 3.5 | tile | start, safe tutorial pocket | locker |
| `kitchen` | 5.0 x 4.5 | tile | hub; the cellar door is here | - |
| `living_room` | 6.0 x 5.0 | carpet rug, creaky wood border | quiet way round the hallway | - |
| `foyer` | 3.5 x 3.5 | wood | the front door; the finale | closet |
| `hallway` | 11.0 x 1.6 | wood | the spine; too narrow to let it pass | closet |
| `bathroom` | 2.6 x 3.0 | tile | dead end with a battery | - |
| `child_bedroom` | 3.5 x 4.0 | carpet | the bank; the first hide | under bed, closet |
| `master_bedroom` | 4.5 x 4.5 | wood, carpet rug | optional supplies, best lure room | under bed, wardrobe |
| `study` | 3.5 x 4.0 | wood | locked reward room | - |
| `cellar_stairs` | 12 treads + landing | stairs | only link between levels; treads 3, 6, 10 creak | - |
| `cellar` | 10.0 x 5.0 | concrete | the nest; forced darkness; crowbar on the tool wall | - |

Loop for getting round it: `kitchen` - `hallway` - `foyer` - `living_room` - `kitchen`. In the house: 8 doors,
9 drawers and a cabinet, 7 ceiling lights, 7 hiding spots, 4 batteries, 2 ammo pickups, 5 notes, 10 creaky
boards, 3 debris patches.

## Controls (two thumbs)

- Left side of the screen: floating move stick. Direction is analog, speed is not - quietness is chosen
  by crouching or sprinting, never by stick pressure.
- Right side: drag to look.
- INTERACT: tap = quick and loud, hold = slow and quiet (doors, drawers). Hold to pry, unlock, smash.
- CROUCH and SPRINT toggle. FLASHLIGHT: tap on / off, hold 0.5 s to change the battery. PISTOL draws /
  holsters (after it is found); FIRE and RELOAD show only while it is drawn. PAUSE is top right.
- Inside a hiding spot the buttons change to PEEK (hold), HOLD BREATH (hold) and EXIT.
- Keyboard and mouse work on a desktop for testing (`emulate_touch_from_mouse` stays on).

## Player rules

| Thing | Numbers |
|---|---|
| Walk / sprint / crouch | 2.2 / 4.6 / 1.1 m/s; footstep loudness x1.0 / x2.4 / x0.3 |
| Stamina | 5 s of sprint; refills in 8 s after a 1 s wait; run dry and you pant loudly for 4 s |
| Floors, quiet to loud (walking) | carpet 0.08, concrete 0.14, wood 0.16, tile 0.18, stairs 0.22, debris 0.36 |
| Reach | 1.8 m. A tap shorter than 0.3 s is "quick" |
| Doors | quick 0.35 s (loudness 0.45, slam 0.55); slow 1.8 s (0.10) |
| Drawers | quick 0.25 s (0.30); slow 1.2 s (0.06) |
| Flashlight | 150 s per battery; carry 3 spares; swap takes 2 s; weak below 20 %; flickers when it is within 7 m |
| Pistol | magazine 4, found with 2, 6 rounds in the whole level; 18 m range; a shot is heard everywhere |
| Health | none: one touch kills. No jumping, no leaning |

## Stalker rules

It is tall, thin and has no eyes. It cannot be killed and never teleports: it is always somewhere in the house.

- **States:** `dormant` (in the cellar until the bank breaks), `breakout`, `patrol`, `investigate`, `search`,
  `chase`, `attack`, `stagger`, `retreat`. In `patrol` it may stop to `listen`; in `search` it walks up to
  hiding spots and stands at them (`inspect`).
- **Hearing:** radius = 30 m x loudness x wall factor (same room 1.0, other room 0.8, other floor 0.5)
  x its hearing (1.0 / 1.15 / 1.3 by menace). Loudness 0.85 or more is heard through the whole house.
  A faint noise makes it stop and listen for 2 s; a second noise, or one clear noise, brings it over.
- **Sight:** it senses light. Torch on: 14 m. In a lit room: 9 m. In the dark: 3 m standing, 1.5 m
  crouched. It needs a line of sight and 0.5-1.0 s to notice. Ceiling bulbs within 4 m of it burst.
  Switching a light on while it patrols lures it to that room once.
- **Menace** only goes up: 1 when the bank is smashed, 2 when you first hold the crowbar or the front door
  key, 3 when the first board comes off. Patrol 1.5 / 1.8 / 2.1 m/s; chase 4.2 / 4.2 / 4.4 (you sprint at
  4.6); it searches for 20 / 30 / 40 s and checks 1 / 2 / 3 hiding spots for 3 / 4 / 5 s each.
- **Hiding:** getting in takes 0.6-1.4 s and makes a little noise. If it sensed you going in, it tears the
  spot open. While it stands at your spot, 1 s of breathing in total gives you away (2 s the first
  time): hold your breath - you have 7 s of air, and running out makes you gasp. Peeking while it can
  see you for 0.7 s is fatal.
- **Getting caught:** within 1.2 m it grabs (0.6 s) and you die.
- **The gun:** a hit makes it reel for 2.5 s and flee for 25 / 20 / 15 / 10 s (1st to 4th hit). Any
  house-wide noise brings it straight back. A miss just tells it where you are.
- **Finale:** at menace 3 it paces `hallway` - `kitchen` - `living_room`. When it hears the front door
  being worked it stops and "answers" for 3 s before it comes - that pause is your time to hide.

## Sound and noise

Sound is the game. Every sound goes through one autoload, `Sfx`, and every sound is one entry in
`assets/audio/sfx_manifest.json` (150 clips in 116 groups; a group is a set of variations, picked without
repeats). Each entry has a `noise_loudness`. When the player causes a sound, `Sfx.play_noise` plays it and
also sends a noise event to `NoiseBus`; the stalker hears it with the formula above, and the HUD draws a
ring whose size is the loudness. So what you hear yourself do is exactly what it hears (0.10 carries 3 m,
0.30 9 m, 0.50 15 m). The stalker's own sounds and the ambience have loudness 0.

- Code never names a sound file. Components have exported `sfx_*` properties holding a group name; the
  defaults are listed in `sound.md` Appendix A. To swap a sound, replace the file or edit the manifest.
- Files are made with ElevenLabs sound effects: one-shots are mono 44.1 kHz 16-bit `.wav`, loops are
  `.ogg`, under `assets/audio/sfx/<category>/`. A missing file is not an error: the group falls back or
  stays silent, and its noise event still fires.
- Rooms shape the sound: three reverb sizes; a sound behind a wall or closed door is dulled, on the other
  floor it is only a thump, and it opens up the moment a door swings. Inside a hiding spot the world is
  muffled; your own breath and heartbeat are not.
- Each room has its own bed and placed sources (rain on the window, fridge, tap, chimney, shutter,
  furnace). Tension is two drones that follow the stalker's state. Death cuts to 2 s of silence.
- You track the stalker by ear: slow heavy steps = patrol, steps stop = it is listening, brisk = it is
  coming to look, pounding = run.

## Code layout (`projects/not-a-sound/`)

| Folder | What is in it |
|---|---|
| `autoload/` | seven singletons, loaded in this order: `Settings`, `Controls`, `Inventory`, `NoiseBus`, `Level`, `Sfx`, `Game` |
| `scripts/core/` | shared ids (`Ids`), shared numbers (`Balance`), all text (`GameText`), look settings, and the base classes other code builds on (doors, lights, hiding spots, rooms, player, stalker) |
| `scripts/audio/`, `scenes/audio/` | playback pools, bus mixer, room ambience, tension, heartbeat, thunder |
| `scripts/player/`, `scenes/player/` | movement, footsteps, interaction, flashlight, hiding, breath, death |
| `scripts/gun/`, `scenes/gun/` | the pistol |
| `scripts/interactables/`, `scenes/interactables/` | doors, drawers, pickups, notes, lights, hiding spots, the bank |
| `scripts/stalker/`, `scenes/stalker/` | senses, brain (one script per state in `states/`), movement, audio, body |
| `scripts/level/`, `scenes/level/` | `house.tscn` (the whole house, editable in Xogot) and its props |
| `scripts/ui/`, `scenes/ui/` | HUD, touch controls, title / pause / note / death / escape screens |
| `scripts/tools/`, `scenes/tools/` | one-off builders: audio bus layout, textures, the house, the sound audit |
| `scripts/test/`, `scenes/test/` | one headless test scene per package, plus an integration run |
| `assets/` | shaders, materials, generated textures, UI images, `look/look.tres`, the sound manifest and files |

- The house scene is generated once by `scenes/tools/build_house.tscn`, then edited by hand in Xogot. The
  navigation mesh is baked when the level loads, so moved walls and furniture just work.
- The retro look (low-resolution picture, vertex snap, dither) is tuned in `assets/look/look.tres`.
  Everything visible is built from boxes and generated textures.
- Checks before pushing: `gdformat projects templates`, `gdlint projects templates`, and
  `godot --headless --fixed-fps 60 --path projects/not-a-sound res://scenes/test/test_<package>.tscn`.

## Out of scope for this first level

Checkpoints or saves, a second level, difficulty settings, an inventory screen, a map, health, jumping,
leaning outside hiding spots, throwable distractions, more than one enemy, any spoken voice, any music,
downloaded models or art, gyro aiming, controller support.
