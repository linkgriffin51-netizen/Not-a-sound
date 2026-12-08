# NOT A SOUND - Creative Brief (v1.1 - revised after review, see section 12; locked, see section 13)

Author: Game Director. This document owns mechanics, numbers, level beats and the canonical vocabulary.
If another spec disagrees with a number or an id in here, this document wins. Floor plan and looks belong to
the Level/Art Director, code structure to the Technical Director, individual sounds and mix to the Sound
Director - where this brief touches their ground it states a gameplay requirement, not a design.

Priority tags used below: **P0** = the level is not done without it, **P1** = should have, **P2** = cut first.
Anything untagged is P0.

---

## 1. Identity

| Field | Value |
|---|---|
| Title | **Not a Sound** |
| Chapter name (shown on title screen) | Chapter One: The Coyle House |
| Folder | `projects/not-a-sound/` |
| `config/name` | `Not a Sound` |
| Orientation / reference canvas | Landscape, 1920 x 1080 |
| Target first playthrough | 10-15 minutes (expert run 5-6 minutes) |

**Logline.** Trapped in a rotting house where every way out has been nailed shut from the inside, you must
creep, hide and scavenge your way to the front door while something that hunts by sound and light walks the
floors with you.

**Premise.** You climbed through the back window of old man Coyle's house to strip the copper out of it, and
the rotten sash dropped shut behind you. Every other door and window is nailed up from the inside - not to
keep people out but to keep something in: a tall, eyeless thing that sleeps under the kitchen for as long as
the house stays quiet and dark. To leave you need the pry bar and the deadbolt key, and you cannot reach
either without making the one noise that wakes it.

**Tone.** Slow, quiet, tactile dread. The player should be afraid of their own feet. One real shock (the
thing breaking out of the cellar); everything else is anticipation, listening and held breath. No gore, no
jump-scare spam, no speech, no music - the house itself is the instrument: boards, hinges, drawers, rain,
breath. PS1-era look: low poly, chunky pixels, deep blacks, a small cone of torchlight. In all on-screen
text the creature is only ever "it" / "It". In code and specs it is `stalker`.

---

## 2. The escape

### 2.1 Goal chain (the whole level)

| # | Goal | Room | Requires | Player gets | What it sets off |
|---|---|---|---|---|---|
| 1 | Arrive, read Coyle's warning | `utility_room` | - | `note_01`, control tutorial | Stalker is `dormant` in the cellar; loud noises make it stir (harmless) |
| 2 | Learn the goals | `kitchen` | - | `note_02`, `battery_01` | Player rattles the padlocked `door_cellar`; something answers from below |
| 3 | See the exit | `foyer` | - | Objective: pry bar + key | Front door = 3 nailed boards + deadbolt |
| 4 | Smash the boy's bank | `child_bedroom` | - (hold 0.8 s) | `key_study` | **Forced noise.** Stalker breaks out of the cellar (sequence S2). `door_cellar` is destroyed, so the cellar is now open |
| 5 | Survive the first search | `child_bedroom` | a hiding spot | - | **Hiding is the only option** (no weapon yet, dead-end room, it is coming down the only hallway, and it follows anyone who runs - S2) |
| 6 | Unlock the study | `study` (off `foyer`) | `key_study` | `pistol` (2 rounds), `key_front_door`, `note_04` | Menace level rises to 2 when the first of `key_front_door` / `crowbar` is taken |
| 7 | Fetch the pry bar | `cellar` | cellar open (step 4) | `crowbar`, `ammo_02` | **Forced darkness.** Torch dies on the third stair. Lifting the crowbar calls the stalker back to its nest (S6) |
| 8 | Open the front door | `foyer` | `crowbar` + `key_front_door` | - | **Forced noise x3.** Each board shrieks. Menace level 3. Pry, hide, pry, hide - or spend bullets |
| 9 | Step outside | threshold of `door_front` | door open | Escape screen | Level complete |

Steps 6 and 7 may be done in either order. Optional side rooms: `master_bedroom` (ammo, battery, `note_05`),
`bathroom` (battery), `living_room` (battery). Nothing in the chain can be skipped: the bank is the only
source of `key_study`, and the only thing that opens the cellar.

### 2.2 The three required moments

| Requirement | Where | Why it is truly forced |
|---|---|---|
| Player must make noise | Step 4 (bank, loudness 1.0) and step 8 (three boards, 0.9 each) | No silent alternative exists for either; both are deliberate hold-to-confirm actions, so the player chooses the moment and dreads it |
| Player must be in darkness | Step 7, whole of `cellar` | `dark_zone`: the flashlight cannot stay lit below the third stair, regardless of battery. Only the furnace glow, a grey slit from the stair top, and muzzle flash |
| Hiding is the only option | Step 5 | No pistol exists yet; `child_bedroom` is a dead end; the only route out (the hallway) is the route it arrives by; and anything fast enough to get clear of it (sprinting, shoving doors) is loud enough to be remembered and followed to where the player went (S2, "First target") |

### 2.3 Item placement (canonical; Level/Art Director fixes exact positions)

| Item id | Count / amount | Where |
|---|---|---|
| `flashlight` | 1 | In hand at start, ON, 100 % charge |
| `battery_01` | 1 battery | `kitchen`, `drawer_kitchen_2` |
| `battery_02` | 1 battery | `bathroom`, `cabinet_bathroom` |
| `battery_03` | 1 battery | `living_room`, `drawer_living_room` |
| `battery_04` | 1 battery | `master_bedroom`, `drawer_master_nightstand_l` |
| `pistol` | 1, magazine holds 2 of 4 | `study`, `drawer_study_desk_r` |
| `ammo_01` | 2 rounds | `master_bedroom`, `drawer_master_nightstand_r` |
| `ammo_02` | 2 rounds | `cellar`, on the workbench under the tool wall (inside the furnace glow) |
| `key_study` | 1 | Inside `piggy_bank`, on a shelf in `child_bedroom`; lands on the floor when the bank is smashed |
| `key_front_door` | 1 | `study`, `drawer_study_desk_l` |
| `crowbar` | 1 | `cellar`, hanging on the tool wall |
| `note_01` | 1 | `utility_room`, on the washing machine, first thing the torch falls on |
| `note_02` | 1 | `kitchen`, on the table |
| `note_03` | 1 | `child_bedroom`, taped to the wall above the bed |
| `note_04` | 1 | `study`, on the desk top |
| `note_05` | 1 | `master_bedroom`, on the pillow |

Other drawers (`drawer_kitchen_1`, `drawer_kitchen_3`, `drawer_child_dresser`) are empty: opening them
costs noise and gives nothing. That is intentional.

### 2.4 Note texts (final copy; shown as an overlay, world paused while reading)

| Id | Text |
|---|---|
| `note_01` | To whoever got in: Every way out is nailed shut and I'm the one who nailed it. Not to keep you in. To keep IT in. It sleeps under the kitchen as long as the house is quiet and dark. So walk soft. Keep your light low. - A. Coyle |
| `note_02` | The front door is boarded and deadbolted. The deadbolt key is in my desk. The study is locked. The study key is in the boy's bank, on his shelf. You will have to break it. I wanted it to cost something. The pry bar is down cellar, with it. I padlocked that door and I am not going back for it. |
| `note_03` | (A child's crayon drawing. A tall thin figure stands at the foot of a bed. Every lamp in the picture has been scribbled out in black.) |
| `note_04` | Six shots I put in it. It fell down. It got up. Bullets hurt it; they don't stop it. It runs off and it comes back worse. Hide where it hasn't seen you go. When it comes close, don't breathe. And nothing burns down cellar. My lantern died on the third step. |
| `note_05` | It comes to light like a moth, and then the light dies. I left the lamp on in the far room once and slipped past it the other way. It worked once. |

### 2.5 Objective and thought lines (text only, no voice)

| Id | Shown when | Text |
|---|---|---|
| `obj_start` | Level start | Find a way out. |
| `obj_front_door` | First inspection of `door_front` | Front door: boarded and deadbolted. Find a pry bar and the key. |
| `obj_chain` | `note_02` closed | Study key: the boy's bank. Deadbolt key: the study. Pry bar: the cellar. |
| `obj_hide` | 6.0 s after the bank smash | HIDE. |
| `obj_study` | End of the first search | Get to the study. The cellar door is open now. |
| `obj_need_crowbar` | Has `key_front_door`, no `crowbar` | The pry bar is in the cellar. |
| `obj_need_key` | Has `crowbar`, no `key_front_door` | The deadbolt key is in the study. |
| `obj_exit` | Has both | Get out. Front door. |
| `think_window` | Inspect `window_utility` | Jammed solid. Not going back that way. |
| `think_back_door` | Inspect `back_door_utility` | Nailed shut. From the inside. |
| `think_cellar_padlock` | Interact `door_cellar` while padlocked | Padlocked. From this side. |
| `think_study_locked` | Interact `door_study` without key | Locked. |
| `think_boards` | Interact `door_front` without `crowbar` | I can't pull these off by hand. |
| `think_deadbolt` | Boards gone, no `key_front_door` | Deadbolted. Needs the key. |
| `think_dark_zone` | First time the torch dies on the stair | Light's dead. It isn't the battery. |

### 2.6 Scripted sequences (everything else is systemic)

**S1 - Dormant stirs (from 0:00 until the bank is smashed).** The stalker lies at `nest_point` in the
cellar and cannot leave. Any player noise with loudness >= 0.30 makes it stir: one heavy thump / drag /
groan from under the kitchen floor plus a rattle of the padlock hasp, positioned at `door_cellar`. Cooldown
10 s. No gameplay effect - it teaches "noise is answered". First stir is also forced by script when
`note_01` is closed.

**S2 - Breakout (t = seconds after the bank shatters).**

| t (s) | Event |
|---|---|
| 0.0 | Bank shatters (loudness 1.0). `key_study` lies on the floor as a pickup. All ambience ducks to near silence within 0.3 s |
| 0.0-2.5 | Deliberate silence |
| 2.5 | First blow on `door_cellar` from inside |
| 4.0 | Second blow; wood splits |
| 5.5 | Third blow; the door bursts off its hinges, the padlock skitters across tile. `door_cellar` is now permanently `broken`. A `debris` patch (1.5 x 1.0 m of splinters) appears on the kitchen floor in front of the doorway. `light_kitchen` starts flickering |
| 6.0 | `obj_hide` shown for 3 s |
| 6.5 | `light_kitchen` bursts |
| 7.0 | Stalker stands in the cellar doorway, gives its first sound (long rattling inhale), enters `investigate` toward its first target (see below) at 2.6 m/s. Menace level = 1 |
| ~10-11 | (When the target is the bank.) It passes under `light_hallway`, which flickers and bursts (the strip of light under the bedroom door goes dark) |
| >= 12 | (When the target is the bank.) It reaches `door_child_bedroom` (shoves it open if closed, +1.0 s), then `search` for 20 s |

Geometry requirement: walking path from `door_cellar` to `door_child_bedroom` >= 13 m, so arrival is never
before t = 12 s.

**First target (this is what makes hiding the only option).** During the breakout the stalker does not act
on what it hears, but it remembers. It records the loudest player-made noise of loudness >= 0.30 emitted
after the smash and up to t = 7.0, wherever in the house it was made (no radius, occlusion or thunder test;
the smash itself does not count; a tie goes to the most recent). At t = 7.0:

| Player during t 0-7.0 | Its first target | Then |
|---|---|---|
| Made no noise >= 0.30 (crouched or walked to a hiding spot and got in; `carpet` never reaches 0.30, even at a sprint) | The bank position | The timeline above; first `search` in `child_bedroom` |
| Made one or more (a sprint step on `wood` 0.384 or `tile` 0.432, a `quick` door 0.45, a slam 0.55, a creaky board at a walk 0.30, a `quick` drawer 0.30, a gasp 0.35 ...) | The exact position of the loudest one | It walks there at 2.6 m/s and runs its first `search` in that room - so it arrives where the runner went, usually well before t = 12 |

From t = 7.0 on it hears normally (6.2), so any later noise re-targets it as usual. S3 applies to its first
search wherever that is. Running therefore brings it straight to the runner; creeping to a hiding spot is
the only safe choice.

**S3 - First-search guarantee (the breath lesson).** Applies once per run: to the first `search` during
which the player is inside a hiding spot of the room being searched. For that one search:

| Rule | Value |
|---|---|
| Order | It inspects the player's spot first. It goes straight to that spot from where it enters the room (it does not walk to the noise position first; if the search is already under way when the player gets in unseen, the spot is its next move), then inspects for the normal time of its menace level (3 s at menace 1) |
| Prompt | The one-time prompt "Hold to hold your breath" appears and the HOLD BREATH button starts pulsing at the moment it enters the player's room and is within 6 m of the spot (if it is already in that room: when the search starts). Never earlier. Both stop when that inspection ends |
| Found meter | 2.0 s for this inspection instead of 1.0 s (6.7), and it does not fill during the 2.0 s after a gasp in which breath cannot be held |
| Gasp | Lethal only while it is actively inspecting the player's spot. At any other moment of this search a gasp is not lethal: it stops, `listen`s toward the spot for 2.0 s, then carries on with what it was doing (it never inspects the spot a second time) |
| Afterwards | From the next search on, every value is the normal one (6.7, section 7) |

A player who presses HOLD BREATH when the prompt appears needs 4-5 s of breath (its walk to the spot plus
the 3 s inspection) out of 7.0. Being seen going in (6.7) is still fatal in this search.

**S4 - Breathing room.** When the first search ends, the stalker's first patrol destination is the patrol
point farthest from the player, and for 25 s it will not choose a destination within 10 m of the player.
Noise and light still attract it as normal.

**S5 - Dark zone.** A volume covering `cellar` and `cellar_stairs` from the third tread (counted from the
top) downward. Inside it the flashlight is forced off: if on, it gutters for 0.6 s and dies; pressing the
button gives a click and a 0.15 s feeble glimmer; the battery does not drain. Leaving the volume relights
it automatically if it was on when the player entered. The pistol's muzzle flash still works.

**S6 - Nest return.** Trigger: `crowbar` is picked up (one time only). If the stalker is in `patrol`,
`investigate` or `search`, it is ordered to walk to `nest_point` in `investigate` at 2.6 m/s; if it is in
`chase`, `stagger` or `retreat` the order waits until it next enters `patrol`. It never starts down the
stairs sooner than 6 s after the pickup. It pauses 3 s at the top of the stairs (silence), descends (the
player hears every tread), walks to the nest, runs `search` for 12 s restricted to 3.5 m around
`nest_point`, then climbs out and resumes `patrol`. While under this order it ignores light lures; a noise
it hears diverts it as normal, after which it resumes the order. Outside this sequence the stalker enters
the cellar only when investigating a noise, when chasing, or when retreating to `retreat_point_3`
(= `nest_point`).

**S7 - Finale.** `door_front` is worked in a fixed order: 3 boards (each: hold 3.0 s), then deadbolt (hold
1.5 s), then drag the swollen door open (hold 2.0 s). Minimum total 12.5 s. When the first board comes
free, menace level = 3 for the rest of the level.

| Rule | Value |
|---|---|
| Board progress | Kept when the player lets go and never decays, so a board may be pried in parts. The deadbolt and the drag start again from zero if released |
| Pry begins | Loudness 0.30, emitted once per board: only when the first hold on that board starts (progress 0). Resuming a part-pried board emits no noise event |
| Board comes free | Loudness 0.90 (house-wide), once per board |
| Deadbolt, drag | 0.20 and 0.50, at the start of each hold (again on every restart) |
| The answer | When a `door_front` noise (pry begins, board free, deadbolt, drag) would send the stalker from `patrol` (including `listen`) to `investigate`, it does not set off at once. It stops dead where it is, turns to face `door_front` and holds the `listen` pose for 3.0 s (feet silent, head turned, one long inhale - the player hears where it is), and only then investigates the door, at the speed 6.2 gives (alert for a board or the drag). A door noise that 6.2 calls faint, and that is the first one, gets only the ordinary 2.0 s `listen` |
| No answer | In `investigate` or `search` a door noise re-targets it at once, as in 6.2. In `chase`, 6.2 applies |
| If it has been shot | `retreat`: a board coming free (like any noise >= 0.85) ends the retreat at once (6.1); it comes straight back at alert speed, with no answer. `stagger`: deaf, with one exception - a board that comes free during the stagger is acted on the moment the stagger ends: it skips `retreat` and investigates the door (alert speed, no answer). So one hit is worth about one board, never the whole door |
| Where it patrols | At menace 3 it paces the horseshoe (6.5, 3.2) and comes into `foyer` only when a noise or a sighting brings it |

Intended rhythm: listen until it is on the far part of its beat; pry (in one go or in parts); the board
shrieks; it answers from wherever it is; get into `hide_foyer_closet`; it arrives, searches `foyer` and
inspects the closet (hold breath); it leaves; come out; next board. After the third board the player either
hides once more, or gambles on turning the bolt and dragging the door while it is still coming.

Timing these numbers must give. The player's side: about 2.2 s from a board coming free to being inside the
closet (0.4 s to react, 1.0 s to turn and walk, 0.8 s to enter); about 4.4 s to turn the bolt, drag the
door and step out. With the 3.0 s answer and the menace-3 alert speed of 3.8 m/s:

| Case | Result |
|---|---|
| Hide after a board, torch off, it was anywhere on the horseshoe | It does not move for 3.0 s, so the player is inside before it can reach the foyer. Always possible |
| Bolt-and-drag straight after the third board, torch off, it was at a pause point of the horseshoe (>= 6 m of path) or farther | Its earliest kill at the door is about 4.8 s after the board (3.0 s answer, 0.8 s to come within 3 m, 0.25 s to notice, 0.2 s to close, 0.6 s grab): the player is out first. If it was nearer (walking past the foyer's hallway side) the gamble fails - the player can hear that, and should hide |
| Drag begun while it is on patrol (after a third hide) | Always succeeds: 3.0 s answer plus travel against 2.0 s of drag plus 0.4 s to step out |
| Pry begun while it is close enough to hear it clearly | It answers for 3.0 s first: time to let go (progress is kept) and hide |

**S8 - Escape.** Crossing the threshold of the open `door_front` ends the level even if the stalker is mid
chase. Input off; 0.5 s fade to black; rain at full volume; escape screen (section 9.4).

---

## 3. Rooms

Nine rooms plus one hallway and one staircase. Two levels: ground floor and cellar. Suggested sizes total
about 202 m2 (limit 250 m2). Level/Art Director finalises shapes and surfaces but must keep the
connectivity and distance requirements in 3.2.

### 3.1 Room list

| Room id | Size (m) | Area (m2) | Main surface | Purpose | What the player does there | Hiding spots | Working light |
|---|---|---|---|---|---|---|---|
| `utility_room` | 3.0 x 3.5 | 10.5 | `tile` | Start. Safe tutorial pocket; later a refuge next to the cellar route | Learns move/look/torch/crouch, reads `note_01`, tries the jammed window and nailed back door, first door | `hide_utility_locker` (locker) | none |
| `kitchen` | 5.0 x 4.5 | 22.5 | `tile` | Hub. The cellar door is here; the thing sleeps directly below | Reads `note_02`, opens drawers (first battery), rattles the padlock; after the breakout crosses splinter debris to reach the stairs | none | `light_kitchen` (ON at start) |
| `living_room` | 6.0 x 5.0 | 30.0 | `carpet` rug with a 0.8 m `wood` border | Second leg of the loop; quiet centre vs creaky edges | Crosses it to avoid the hallway, takes `battery_03`, can use its lamp as a lure | none | `light_living_room` |
| `foyer` | 3.5 x 3.5 | 12.25 | `wood` | The exit and the finale | Inspects the door early; at the end pries, hides, pries | `hide_foyer_closet` (closet) | none |
| `hallway` | 1.6 x 11.0 | 17.6 | `wood` | The spine; the killing floor - too narrow to let it pass | Sneaks past creaky boards and a glass patch; cannot share it with the stalker | `hide_hall_closet` (closet) | `light_hallway` (ON at start) |
| `bathroom` | 2.5 x 3.0 | 7.5 | `tile` | Small dead end with a reward and no place to hide | Takes `battery_02` from the mirror cabinet; a trap if lingered in | none | `light_bathroom` |
| `child_bedroom` | 3.5 x 4.0 | 14.0 | `carpet` | The bank; first hide | Smashes the bank, takes `key_study`, hides, holds breath | `hide_child_bed` (under_bed), `hide_child_closet` (closet) | `light_child_bedroom` |
| `master_bedroom` | 4.5 x 4.5 | 20.25 | `wood` with a 2 x 3 m `carpet` rug | Optional supply room at the far end; best lure room | Takes `ammo_01`, `battery_04`, reads `note_05` | `hide_master_bed` (under_bed), `hide_master_wardrobe` (closet) | `light_master_bedroom` |
| `study` | 3.5 x 4.0 | 14.0 | `wood` | Locked reward room | Unlocks it, takes `pistol` and `key_front_door`, reads `note_04` | none | `light_study` |
| `cellar_stairs` | 1.1 x 4.0 | 4.4 | `stairs` | The only link between levels; it announces whoever uses it | Descends into the dark, listens to it descend | none | none |
| `cellar` | 7.0 x 7.0 | 49.0 | `concrete` | The nest; forced darkness | Finds the crowbar by furnace glow, slips round the stalker in the dark | none | none (nothing electric stays lit) |

Sonic identity each room must have (requirement for the Sound Director; all are ambience with
`noise_loudness` 0): `utility_room` rain hard on the window, water heater ticking; `kitchen` fridge
compressor hum and shudder, dripping tap; `living_room` wind moaning in the chimney; `foyer` wind through
the door boards, rain on the porch roof; `hallway` the house settling, close and dry; `bathroom` tap drip,
pipes knocking; `child_bedroom` near silence; `master_bedroom` a loose shutter knocking outside; `study`
dead quiet, thick; `cellar` furnace ticking and pilot hiss (an audio beacon for the tool wall), slow water
drip (near the stair foot), and everything upstairs heard through the floor.

### 3.2 Layout requirements

| Requirement | Value |
|---|---|
| Connections with doors | `utility_room`-`kitchen` (`door_utility`), `kitchen`-`hallway` (`door_kitchen_hall`), `kitchen`-`cellar_stairs` (`door_cellar`), `hallway`-`bathroom` (`door_bathroom`), `hallway`-`child_bedroom` (`door_child_bedroom`), `hallway`-`master_bedroom` (`door_master_bedroom`), `foyer`-`study` (`door_study`), `foyer`-outside (`door_front`) |
| Open connections (no door) | `kitchen`-`living_room` (archway), `living_room`-`foyer` (archway), `foyer`-`hallway` |
| The loop | `kitchen` - `hallway` - `foyer` - `living_room` - `kitchen` must be a closed circuit so the player can always go round the stalker |
| Dead ends | `utility_room`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar` |
| `child_bedroom` | At the end of the hallway farthest from the kitchen; path `door_cellar` -> `door_child_bedroom` >= 13 m |
| `study` | Opens off `foyer`, i.e. at the opposite end of the house from the bedrooms |
| `foyer` | `hide_foyer_closet` is 2-3 m from `door_front` |
| `cellar` | A central island (furnace + shelving, at least 2.5 x 1.5 m) gives two routes, each >= 1.4 m wide, between the stair foot and the tool wall. `nest_point` is the corner farthest from the stairs. Tool wall and workbench are 3-4 m from `nest_point` and inside the furnace glow. Walk from stair foot to tool wall >= 9 m |
| `cellar_stairs` | 12 treads, straight. Treads 3, 6 and 10 (from the top) are creaky |
| Metrics | Door clear width 0.9 m, door height 2.05 m, hallway width 1.6 m, ceiling 2.6 m (cellar 2.2 m) |
| Door states at start | Closed: `door_utility`, `door_kitchen_hall`, `door_child_bedroom`. Open: `door_bathroom`, `door_master_bedroom`. Locked: `door_study`. Padlocked: `door_cellar`. Boarded + deadbolted: `door_front` |
| Creaky boards | 10 fixed `creaky_board` spots: `hallway` 4, `foyer` 2, `living_room` border 2, `study` 1, `master_bedroom` 1. Each about 0.6 x 1.0 m, visibly paler/warped so an attentive player can step round them |
| Debris patches | 3: `hallway` mid-way (broken picture glass, covers 60 % of the width so it can be skirted against one wall); `foyer` in front of `door_front` (fallen plaster, 1.2 x 1.0 m, with a 0.5 m clear strip on one side); `kitchen` in front of `door_cellar` (appears in S2) |
| Inspect-only props | `window_utility` (the way in, jammed), `back_door_utility` (nailed and barred) |
| Patrol points | At least one per ground-floor room and three in the hallway (10-12 total), ids `patrol_<room_id>_<n>`. Plus `nest_point` (cellar) and three `retreat_point`s: `utility_room`, `master_bedroom`, `nest_point` |
| Menace-3 horseshoe | The route it paces at menace 3 (6.5): an ordered list of existing patrol points running `hallway` - `kitchen` - `living_room` (at least one in each; the Level/Art Director names the points and their order), walked from one end to the other and back again. It is not a closed circuit, so there is no lap and no direction rule. No listed point is inside `foyer` (`patrol_foyer_1` is not used at menace 3). Every listed point is >= 6 m of walking path from the working spot in front of `door_front`. One-way length 12-20 m |
| Darkness floor | Upstairs with no torch the player must still make out door frames and large furniture within about 2.5 m. In the cellar the player must be able to see the furnace glow from anywhere, the grey slit of the stair opening, and silhouettes within about 3 m |

---

## 4. Canonical vocabulary

Use these ids exactly, in code, scenes, specs and the sound manifest.

| Kind | Ids |
|---|---|
| Rooms | `utility_room`, `kitchen`, `living_room`, `foyer`, `hallway`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar_stairs`, `cellar` |
| Floor surfaces (6) | `wood`, `carpet`, `tile`, `concrete`, `stairs`, `debris` |
| Interactable types | `door`, `drawer`, `cabinet`, `light_switch`, `hiding_spot`, `pickup`, `note`, `breakable`, `front_door`, `cellar_door`, `inspect` |
| Hiding spot kinds | `closet`, `locker`, `under_bed` |
| Hazard / zone types | `creaky_board`, `creaky_tread`, `debris_patch`, `dark_zone` |
| Interaction modes | `quick` (tap), `slow` (hold) |
| Door states | `closed`, `open`, `locked`, `broken`; `door_front` also has `boards_left` (3-0), `deadbolted` (true/false) |
| Light states | `off`, `on`, `burst` |
| Item ids | `flashlight`, `battery`, `pistol`, `ammo`, `key_study`, `key_front_door`, `crowbar`, `note_01`, `note_02`, `note_03`, `note_04`, `note_05` |
| Pickup instance ids | `battery_01`-`battery_04`, `ammo_01`, `ammo_02`, plus the unique item ids above |
| Door instance ids | `door_utility`, `door_kitchen_hall`, `door_cellar`, `door_bathroom`, `door_child_bedroom`, `door_master_bedroom`, `door_study`, `door_front` |
| Drawer / cabinet instance ids | `drawer_kitchen_1`, `drawer_kitchen_2`, `drawer_kitchen_3`, `cabinet_bathroom`, `drawer_living_room`, `drawer_child_dresser`, `drawer_master_nightstand_l`, `drawer_master_nightstand_r`, `drawer_study_desk_l`, `drawer_study_desk_r` |
| Light switch instance ids | `light_kitchen`, `light_hallway`, `light_living_room`, `light_bathroom`, `light_child_bedroom`, `light_master_bedroom`, `light_study` |
| Hiding spot instance ids | `hide_utility_locker`, `hide_hall_closet`, `hide_foyer_closet`, `hide_child_bed`, `hide_child_closet`, `hide_master_bed`, `hide_master_wardrobe` |
| Other instance ids | `piggy_bank` (type `breakable`), `window_utility`, `back_door_utility` (type `inspect`), `nest_point`, `patrol_<room_id>_<n>`, `retreat_point_<n>` |
| Player movement states | `idle`, `walk`, `sprint`, `crouch_idle`, `crouch_walk`, `hiding`, `dead` |
| Player flags (not states) | `flashlight_on`, `pistol_drawn`, `reloading`, `peeking`, `holding_breath`, `winded`, `busy` (inside a hold-to-complete action) |
| Stalker states | `dormant`, `breakout`, `patrol`, `investigate`, `search`, `chase`, `attack`, `stagger`, `retreat` |
| Stalker sub-steps | `listen` (inside `patrol`), `inspect` (inside `search`) |
| Menace levels | `0`, `1`, `2`, `3` |
| Game states | `title`, `playing`, `reading`, `paused`, `dead`, `escaped` |
| Progress flags | `bank_smashed`, `stalker_released`, `study_unlocked`, `has_pistol`, `has_key_front_door`, `has_crowbar`, `nest_return_done`, `boards_left`, `deadbolt_unlocked` |
| Death causes | `heard`, `saw_light`, `saw_close`, `heard_breath`, `saw_hiding` |

Sound-group naming is the Sound Director's, but surface ids are the suffixes (the contract example
`footstep_wood` is the pattern).

---

## 5. Player rules

### 5.1 Movement

| State | Speed (m/s) | Eye height (m) | Distance per footstep (m) | Footstep interval (s) | Footstep loudness factor |
|---|---|---|---|---|---|
| `idle` | 0 | 1.60 | - | - | silent |
| `walk` | 2.2 | 1.60 | 1.0 | 0.45 | x 1.0 |
| `sprint` | 4.6 | 1.60 | 1.5 | 0.33 | x 2.4 |
| `crouch_idle` | 0 | 0.95 | - | - | silent |
| `crouch_walk` | 1.1 | 0.95 | 0.7 | 0.64 | x 0.3 |
| `hiding` | 0 | per spot kind | - | - | - |

On the stair ramp (surface `stairs`) the distance per footstep is shorter - `walk` 0.667 m, `sprint` 1.0 m,
`crouch_walk` 0.333 m (6 / 4 / 12 footsteps a flight) - each at the unchanged `stairs` loudness times the
state's factor (sound.md 3.1; section 13).

| Parameter | Value |
|---|---|
| Body | Capsule radius 0.30 m; height 1.75 m standing, 1.10 m crouched |
| Crouch transition | 0.25 s; cannot stand without headroom |
| Acceleration | Full speed in 0.15 s, stop in 0.12 s |
| Speed control | Digital: stick deflection above the dead zone gives the full speed of the current state. Quietness is chosen by state, never by stick pressure |
| Jump / lean / health | None. One touch from the stalker kills |
| Stamina (sprint only) | 5.0 s of sprint from full |
| Stamina regen | Starts 1.0 s after sprinting stops; empty to full in 8.0 s |
| Winded | At 0 stamina: no sprint for 4.0 s, and panting noise (loudness 0.20) once per second for those 4 s |
| Sprint is cancelled by | Releasing the stick, crouch, stamina 0, tapping SPRINT again, starting a hold action |
| Not allowed while sprinting | Firing, reloading |
| Look | Yaw unlimited, pitch +/-75 degrees. Default 0.18 degrees per pixel of drag at the 1920-wide reference; slider scales it 0.5x-2.0x. No gyro, no auto-turn |

### 5.2 Interaction

| Parameter | Value |
|---|---|
| Reach | 1.8 m from the camera, line of sight required |
| Targeting | The interactable nearest the screen centre within a 10 degree half-angle cone wins (generous for thumbs) |
| Tap (< 0.3 s) | `quick` mode |
| Hold (>= 0.3 s) | `slow` mode for `door`, `drawer`, `cabinet`; progress for hold-to-complete actions |
| Door `quick` | 0.35 s, loud (table 6.3). Tapping a door while sprinting is always `quick` |
| Door `slow` | 1.8 s, quiet. Once started it completes on its own |
| Closing | The same two gestures close an open door or drawer. Doors never close by themselves |
| Drawer / cabinet `quick` | 0.25 s; `slow` 1.2 s. Contents can be taken once open |
| Unlock with key | Automatic when the right key is held: 1.0 s, then the door is `closed` and works normally |
| Hold-to-complete | Smash `piggy_bank` 0.8 s; pry one board 3.0 s; deadbolt 1.5 s; drag `door_front` open 2.0 s. Player cannot move (`busy`), can look, releasing cancels (boards keep their progress) |
| Pickups, notes, switches | Single tap |
| Reading a note | Game state `reading`: world paused, tap anywhere to close |

### 5.3 Flashlight

| Parameter | Value |
|---|---|
| Useful beam reach | 12 m |
| Full charge | 150 s of light. Drains only while on |
| Charge at start | 100 % |
| Low battery | Below 20 % (30 s left): brightness falls to 55 % and it stutters for 0.1-0.3 s every 2-5 s |
| Empty | Goes out with a dying click; the button only clicks |
| Spare batteries in the level | 4 (total light available 750 s = 12.5 min) |
| Carry limit | 3 spares |
| Battery swap | Hold FLASHLIGHT 0.5 s: 2.0 s with the light off, new charge 100 %, old charge discarded |
| Stalker nearby | Stalker within 7 m (straight line, through walls, same level): beam flickers irregularly around 70 % brightness with an electrical buzz. A warning, not a noise |
| Forced off | Inside `dark_zone`; inside any hiding spot (stays off on exit) |
| In relation to the pistol | Works with the pistol drawn |

### 5.4 Pistol

| Parameter | Value |
|---|---|
| Magazine size | 4 |
| Rounds in the pistol when found | 2 |
| Ammo pickups | 2 pickups of 2 rounds |
| Total rounds in the level | 6 |
| Draw / holster | 0.4 s / 0.3 s (PISTOL button toggles) |
| Minimum time between shots | 0.6 s |
| Reload | 2.2 s, fills the magazine from reserve; walking and crouching allowed |
| Aim | Hitscan from screen centre, range 18 m. Counts as a hit if the stalker's body is within 4 degrees of the crosshair with line of sight |
| Recoil | Camera kicks up 3 degrees, recovers in 0.3 s |
| Muzzle flash | Lights 8 m around the player for 0.08 s |
| Empty | Dry click (loudness 0.10) |
| Cannot be used | While hiding, sprinting, reloading, reading |
| Effect of a hit | Stagger then retreat (table 6.6). Never kills |
| Effect of any shot | Loudness 1.0, house-wide: it now knows exactly where the shot came from |

### 5.5 Death

| Parameter | Value |
|---|---|
| What kills | Only the stalker: its `attack` when it reaches 1.2 m in `chase`, or being found in a hiding spot |
| Attack | 0.6 s grab, unavoidable - except a pistol hit landing inside those 0.6 s cancels it |
| Sequence | Input off; camera wrenched to its face over 0.3 s; torch dies; shriek and one hard crack; cut to black at 0.9 s; 2.0 s of black and total silence; death line fades in over a low drone; buttons appear 1.5 s later |
| Death cause | Recorded when it notices the player for the chase that kills: reached by following a noise = `heard`; noticed with the flashlight on, in a lit room, or by the beam on its body = `saw_light`; noticed in the dark = `saw_close`; found in a hiding spot = `heard_breath` or `saw_hiding` (6.7) |
| After death | Full restart of the level from 0:00. No checkpoints in this level (deliberate: it is short, and the fear depends on it) |

---

## 6. Stalker rules

Tall (2.0 m), thin, arms to its knees, a smooth face with no eyes. It cannot be killed. It is always
physically somewhere in the house - it never despawns or teleports.

### 6.1 What it does in each state

| State | What the player experiences | Ends when |
|---|---|---|
| `dormant` | It lies in the cellar. Slow wet breathing audible within 2 m of `door_cellar`. Thumps back at loud noises (S1) | Bank is smashed |
| `breakout` | Sequence S2: three blows, the door bursts, lights begin to die | t = 7.0 s -> `investigate` |
| `patrol` | Walks slowly from patrol point to patrol point, pausing at each to listen with its head turning. Heavy, unhurried footsteps; a dry clicking in its throat every 4-8 s; boards complain under it. Shoves open any closed door in its way (bang) | Hears or sees something |
| `listen` (in `patrol`) | Its footsteps stop dead. A long sniffing inhale. It faces the noise for 2.0 s. This is the player's cue to freeze. (The same pose, held 3.0 s and always followed by `investigate`, is the answer of S7) | A second noise within 6 s -> `investigate`; otherwise back to walking |
| `investigate` | Walks briskly to where the noise or light was. Low rattling breath | Arrives -> `search`; sees the player -> `chase` |
| `search` | Prowls the room where it lost the trail: moves to a new spot every 3-5 s, drags a hand along walls and furniture, hisses. Walks up to hiding spots and stands at them (`inspect`) | Timer runs out -> `patrol`; finds the player -> `attack`; sees the player -> `chase` |
| `inspect` (in `search`) | Stands within 1 m of a hiding spot, facing it, breathing at the slats / its feet stop beside the bed | Inspect time elapses, or it finds the player |
| `chase` | A shriek, then pounding feet. Runs straight at the player, bursting through closed doors (1.0 s each) | Reaches 1.2 m -> `attack`; no line of sight for 3.0 s -> goes to the last place it saw or heard the player, then `search`; hit -> `stagger` |
| `attack` | The grab (0.6 s) | Player dead, or cancelled by a hit |
| `stagger` | Reels in place screaming for 2.5 s. Harmless; ignores noise and light (one exception: a board coming free, S7) | -> `retreat` |
| `retreat` | Flees at 5.5 m/s to the `retreat_point` farthest from the player and stays there. Harmless; ignores light and every noise below 0.85; further hits do nothing | Retreat time elapses -> `patrol` (or straight to `investigate` of the last heard noise at menace 3). A house-wide noise (loudness >= 0.85, made anywhere) ends the retreat at once, whether it is still fleeing or already waiting -> `investigate` that noise (alert speed; a gunshot at chase speed) |

### 6.2 Hearing

Every sound in the game is a noise event with a position and a loudness of 0-1.

| Rule | Value |
|---|---|
| Hearing radius | `radius_m = 30 x loudness x occlusion x hearing_multiplier x thunder_mask` |
| Occlusion | 1.0 same room; 0.8 different room on the same level; 0.5 different level |
| House-wide | Loudness >= 0.85 is heard everywhere regardless of distance and occlusion |
| Hearing multiplier | By menace level: 1.0 / 1.15 / 1.3 (levels 1 / 2 / 3) |
| Thunder mask (P1) | A thunder roll every 45-80 s lasts 4 s, announced by a lightning flicker through the window boards 0.3 s before. While it rolls, all radii x 0.5 (house-wide noises excepted). Never fires during S2 |
| Perceived strength | `perceived = 1 - distance / radius_m`; heard if > 0 |
| Faint noise (perceived < 0.5 and loudness < 0.5) | First one: `listen` for 2.0 s. A second heard noise within 6 s: `investigate` |
| Clear noise (perceived >= 0.5 or loudness >= 0.5) | `investigate` immediately (one exception: `door_front` noises heard in `patrol` are answered first, S7) |
| Speed when investigating | Quiet speed if loudness < 0.5, alert speed if >= 0.5 (table 6.5). A gunshot is investigated at chase speed |
| Accuracy | It heads for the noise position offset by up to `(1 - perceived) x 2.0 m` in a random direction |
| In `search` or `investigate` | A new heard noise re-targets it and restarts the search timer on arrival |
| In `chase` | Heard noises refresh the last known position |
| Deaf states | `dormant` (stirs only); `breakout` (does not react, but remembers the loudest noise >= 0.30 - S2); `stagger` (except a board coming free - S7); `retreat` (deaf to everything below 0.85; a house-wide noise ends it - 6.1) |

Quick reference: loudness 0.05 = 1.5 m, 0.10 = 3 m, 0.20 = 6 m, 0.30 = 9 m, 0.50 = 15 m, 0.75 = 22.5 m,
0.85 and above = the whole house.

### 6.3 Loudness table - player actions and objects

The Sound Director copies these values into `noise_loudness` in `sfx_manifest.json`. Every row must have an
audible sound; a silent row is a bug. The reverse holds too: a sound the player causes that has no row here
emits no noise event (loudness 0); a noise without a row is a bug. Radius shown for the same room at
menace 1.

Footsteps (per step; code multiplies the surface's walk value by the movement factor):

| Surface | `crouch_walk` (x0.3) | `walk` (x1.0) | `sprint` (x2.4) |
|---|---|---|---|
| `carpet` | 0.024 (0.7 m) | 0.08 (2.4 m) | 0.192 (5.8 m) |
| `concrete` | 0.042 (1.3 m) | 0.14 (4.2 m) | 0.336 (10.1 m) |
| `wood` | 0.048 (1.4 m) | 0.16 (4.8 m) | 0.384 (11.5 m) |
| `tile` | 0.054 (1.6 m) | 0.18 (5.4 m) | 0.432 (13.0 m) |
| `stairs` | 0.066 (2.0 m) | 0.22 (6.6 m) | 0.528 (15.8 m) |
| `debris` | 0.108 (3.2 m) | 0.36 (10.8 m) | 0.864 (house-wide) |

The manifest's `noise_loudness` for a footstep group holds its `walk` value. A landing after the player has
been off the floor for 0.25 s or more (not expected: there is no jump) counts as one `sprint` step on that
surface.

Everything else:

| Event | Loudness | Radius (m) |
|---|---|---|
| Stance change (crouch / stand, cloth rustle) | 0.02 | 0.6 |
| Turn on the spot while standing (shoe scuff; a crouched turn makes no noise event) | 0.02 | 0.6 |
| `creaky_board` stepped on: `crouch_walk` / `walk` / `sprint` (added to the footstep) | 0.08 / 0.30 / 0.45 | 2.4 / 9 / 13.5 |
| `creaky_tread` stepped on: `crouch_walk` / `walk` / `sprint` | 0.10 / 0.32 / 0.50 | 3 / 9.6 / 15 |
| Flashlight click (on or off), flashlight dying | 0.04 | 1.2 |
| Battery swap | 0.10 | 3 |
| Pick up `battery`, `ammo`, `pistol`, `note` | 0.03 | 0.9 |
| Pick up a key (jingle) | 0.06 | 1.8 |
| Pick up `crowbar` (scrape off its hooks) | 0.25 | 7.5 |
| Door `slow` open or close | 0.10 | 3 |
| Door `quick` open | 0.45 | 13.5 |
| Door `quick` close (slam) | 0.55 | 16.5 |
| Locked door rattle (`door_study`, `door_cellar` padlock) | 0.30 | 9 |
| `door_front` tried by hand (boards on and no `crowbar`, or boards off and no `key_front_door`) | 0.30 | 9 |
| `back_door_utility` tried (rattles against its bar) | 0.30 | 9 |
| Unlock a door with a key | 0.15 | 4.5 |
| Drawer / cabinet `slow` | 0.06 | 1.8 |
| Drawer / cabinet `quick` | 0.30 | 9 |
| `light_switch` click (the light itself is a lure, see 6.4) | 0.05 | 1.5 |
| `window_utility` rattle | 0.20 | 6 |
| Enter or exit `closet` | 0.15 | 4.5 |
| Enter or exit `locker` | 0.30 | 9 |
| Enter or exit `under_bed` | 0.05 | 1.5 |
| Peek (start) | 0.04 | 1.2 |
| Gasp when breath runs out | 0.35 | 10.5 |
| Winded panting (each second, 4 times) | 0.20 | 6 |
| Pistol draw / holster | 0.05 | 1.5 |
| Pistol dry fire | 0.10 | 3 |
| Pistol reload | 0.25 | 7.5 |
| Shell casing landing | 0.06 | 1.8 |
| Pistol shot | 1.00 | house-wide |
| `piggy_bank` smash | 1.00 | house-wide |
| Board pry begins (once per board, on its first hold only; resuming emits nothing - S7) | 0.30 | 9 |
| Board comes free | 0.90 | house-wide |
| Deadbolt turns (each hold start) | 0.20 | 6 |
| `door_front` dragged open (each hold start) | 0.50 | 15 |

Sounds the stalker and the world make (its footsteps, bulbs bursting, rain, thunder, furnace) have
`noise_loudness` 0 - they are for the player's ears only.

### 6.4 Sight and light

It has no eyes: it senses light, and in darkness only what is nearly touching it.

| Rule | Value |
|---|---|
| Field of sense | 120 degrees in front of it, line of sight required (walls and closed doors block) |
| Player with flashlight on | Sensed up to 14 m |
| Player standing in a room whose ceiling light is `on` | Sensed up to 9 m |
| Player in the dark, standing (`idle`, `walk`, `sprint`) | Sensed up to 3.0 m |
| Player in the dark, crouched | Sensed up to 1.5 m |
| Player in a hiding spot | Not sensed (section 7 rules apply instead) |
| "In the dark" means | Flashlight off and not in a room whose ceiling light is `on` |
| Time to notice | 0.5 s continuous if within 5 m, 1.0 s if farther; halved while it is in `investigate` or `search` |
| Beam on its body | Flashlight on, stalker within 10 m and within 12 degrees of the beam centre, line of sight: it notices in 0.3 s whichever way it faces |
| On noticing | `chase` |
| Bulbs die near it | Any ceiling light that is `on` within 4 m of it (same level, through walls) flickers and after 1.5 s becomes `burst` for the rest of the run. The pop is a location tell for the player |
| Light lure | When a `light_switch` is turned `on` while the stalker is in `patrol` or `listen`, that room becomes its next destination, walked at quiet investigate speed. On arrival the bulb bursts and it runs a short `search` (8 s, no inspections), then resumes `patrol`. Each bulb therefore lures once |
| Lights at start | `light_kitchen` and `light_hallway` are `on` (both die in S2). The other five are `off` and are the player's five lures |
| Flashlight | Flickers when it is within 7 m (5.3). Dead in the `dark_zone` |

Consequence the player must discover: with the torch off, crouched and silent in a dark room, it can walk
past 2 m away. In the 1.6 m hallway it cannot be let past.

### 6.5 Numbers by menace level

| | Menace 0 | Menace 1 | Menace 2 | Menace 3 |
|---|---|---|---|---|
| Starts when | Level start | Bank smashed (S2) | Player first holds `key_front_door` or `crowbar` | First board comes free |
| State | `dormant` at `nest_point` | free | free | free |
| Patrol speed (m/s) | - | 1.5 | 1.8 | 2.1 |
| Pause at each patrol point (s) | - | 4-7 | 3-5 | 2-3 |
| Investigate speed, quiet / alert (m/s) | - | 2.6 / 3.4 | 2.8 / 3.6 | 3.0 / 3.8 |
| Chase speed (m/s) (player sprint is 4.6) | - | 4.2 | 4.2 | 4.4 |
| Hearing multiplier | stirs only | 1.0 | 1.15 | 1.3 |
| Search duration (s) | - | 20 | 30 | 40 |
| Hiding spots inspected per search | - | 1 | 2 | 3 |
| Inspect time per spot (s) | - | 3 | 4 | 5 |
| Patrol territory | - | Whole ground floor, random point at least 6 m away | Whole ground floor; every second destination is the patrol point nearest the player's room | The horseshoe only (3.2): `hallway` - `kitchen` - `living_room`, end to end and back, pausing at each listed point. It joins the list at the listed point nearest to it by path. It does not enter `foyer` on patrol |
| Staying close | - | If it has not been within 12 m of the player for 45 s, its next destination is a room adjacent to the player's | Same, after 30 s | Not needed |

Fixed at every level: body radius 0.35 m; kill reach 1.2 m; attack 0.6 s; door shove 1.0 s; chase gives up
after 3.0 s without line of sight; retreat speed 5.5 m/s; it cannot open `locked` doors or `door_front`; it
goes down to the cellar only under S6, when investigating a noise, when chasing, or when retreating to
`retreat_point_3` (= `nest_point`).

### 6.6 Gunshots

| Hit number in the run | Stagger (s) | Retreat: stays away for (s) |
|---|---|---|
| 1st | 2.5 | 25 |
| 2nd | 2.5 | 20 |
| 3rd | 2.5 | 15 |
| 4th and later | 2.5 | 10 |

A hit works in `patrol`, `investigate`, `search`, `chase` and `attack`. Hits during `stagger` or `retreat`
are wasted. A miss changes nothing except that it now runs at the shooter. The retreat times are maximums:
any house-wide noise (>= 0.85 - a second shot, a board coming free, a sprint over debris) ends the retreat
at once (6.1), and a board that comes free during the stagger cancels the retreat altogether (S7).

### 6.7 How it searches, and when it finds a hidden player

| Rule | Value |
|---|---|
| Which spots it inspects | Hiding spots in the room where it lost the trail, nearest to it first, up to the count for the menace level. Each spot at most once per search. (S3: in the first such search the player's spot is inspected, and inspected first) |
| Saw you go in | It saw you go in if any one of these is true. (a) At some moment in the 1.5 s before entry finished it sensed the player by the sight rules of 6.4: the player inside its 120 degree field, a clear line of sight, and within the range for the player's light and stance at that moment (14 m torch on / 9 m lit room / 3.0 m dark standing / 1.5 m dark crouched); the notice delay is ignored. During the entry itself the torch is already off and the player counts as standing (`closet`, `locker`) or crouched (`under_bed`). (b) When entry finishes it is within 3 m of the spot's stand point (the place in front of the spot where the player stood to get in) with a clear ray from its head to a point 1.0 m above that stand point; which way it faces does not matter. (c) It is in `chase` and has line of sight to the player at some moment during the entry. Walls, closed doors and solid furniture (the body of the hiding spot included) block all three, so it never sees you go in from the far side of a wall. Nor does it while it is in `stagger` or `retreat`, or holding the S7 answer. Result: it walks straight to the spot, tears it open after 1.0 s -> death (`saw_hiding`) |
| Breathing | While it is inspecting the player's spot, every moment the player is not holding breath fills a found meter. At 1.0 s total -> death (`heard_breath`). (2.0 s in the S3 inspection) |
| Gasp | Running out of breath forces a gasp (loudness 0.35). If it is searching the same room -> death (`heard_breath`); in the S3 search only while it is actively inspecting the player's spot. Otherwise it is an ordinary noise; when it arrives it inspects that spot first |
| Peeking | While peeking, if it is within 6 m with line of sight to the spot and facing within 60 degrees of it, 0.7 s of continuous peeking -> death (`saw_hiding`) |
| Giving up | Search timer ends (20 / 30 / 40 s) -> `patrol`. It never waits outside a spot longer than its inspect time |

### 6.8 Where it starts, how pressure grows

It starts `dormant` at `nest_point` behind the padlocked `door_cellar` and is heard, never seen, for the
first minutes. From the breakout on it is loose for the rest of the level. Pressure grows three ways:
the menace table above; the house getting darker as bulbs burst; and the player's errands pulling them
toward its ground (the cellar, then the foyer it paces round in the finale).

---

## 7. Hiding rules

| | `closet` | `locker` | `under_bed` |
|---|---|---|---|
| Enter time (s) | 0.8 | 0.6 | 1.4 |
| Exit time (s) | 0.6 | 0.5 | 1.2 |
| Loudness, enter and exit | 0.15 | 0.30 (metal door) | 0.05 |
| Eye height inside (m) | 1.55 | 1.55 | 0.25 |
| Normal view | Through horizontal door slats; look range yaw +/-25, pitch +/-15 degrees | Through three narrow vent slits; yaw +/-15, pitch +/-10 | Floor level; nothing higher than 0.5 m is visible (feet and shins only); yaw +/-40 |
| Peek view (hold PEEK) | Door eased open 15 degrees; yaw +/-60 | Door eased open 15 degrees; yaw +/-50 | Head slid to the edge of the bed; sees up to 1.6 m; yaw +/-70 |
| Character | Balanced | Fastest in, loudest | Slowest in, silent, sees least |

| Rule | Value |
|---|---|
| Entering | INTERACT on the spot within reach; movement state becomes `hiding`; flashlight forced off; pistol holstered and unusable |
| Leaving | EXIT button; the player steps out in front of the spot; flashlight stays off |
| Peeking | Hold PEEK (left thumb). 0.3 s to open, 0.2 s to close. Wider view and clearer sound, at the risk in 6.7 |
| Breath | Hold HOLD BREATH (right thumb). Capacity 7.0 s. Refill begins 0.5 s after release, empty to full in 4.0 s |
| Out of breath | Forced gasp (0.35), then 2.0 s during which breath cannot be held |
| When breath matters | Only while it is inspecting the player's spot (6.7). Holding too early is the classic mistake: inspect lasts 3-5 s, breath lasts 7 |
| What the player sees | The restricted view above, heavy dark vignette. Its silhouette crossing the slats; under the bed, its feet stopping beside you. A ring around HOLD BREATH shows breath left |
| What the player hears | The world muffled and dulled, as through a door. Their own breathing close and unsteady. A heartbeat that quickens as it gets nearer (about 70 bpm when it is beyond 10 m, about 140 bpm when it is at the spot). While holding breath: breathing stops, heartbeat louder, a rising pressure tone as the breath runs out. On release: a shaky exhale - or the gasp. Its breathing at the slats is close and clear, not muffled |
| Where to hide | Seven spots (section 4). None in `kitchen`, `living_room`, `bathroom`, `study`, `cellar` |

---

## 8. Tension pacing

Intensity 0 (calm) to 5 (panic). No music at any point: tension beds are sound-effect drones and textures
only, driven by stalker state - nothing while it is far and unaware, a low pulse in `investigate` /
`search`, harsh and loud in `chase`.

| Time | Beat | Intensity | What carries it | Silence |
|---|---|---|---|---|
| 0:00-0:45 | Arrival in `utility_room`. Rain loud at the window. `note_01` | 1 | Rain, own footsteps on tile, the first door | Closing `note_01` is answered by one heavy thump under the floor |
| 0:45-2:00 | Kitchen and foyer. The padlock. The boarded door. `note_02` | 2 | Fridge hum, tap drip, wind in the boards. Something drags below when the player is clumsy | - |
| 2:00-3:30 | Exploring down the hallway. Creaky boards, glass. Optional rooms | 2 | Each loud mistake is answered from the cellar. The player learns the noise ring | - |
| ~3:30 | The bank. The player knows what it will cost and holds the button anyway | 3 | The smash | 2.5 s of total silence |
| +2.5 s to +12 s | Breakout. Blow, blow, burst. The kitchen bulb pops; the hallway bulb pops; the light under the door goes out | 5 | Pounding, splintering, bulbs, its first breath, footsteps coming | - |
| ~3:45-4:30 | First hide. Feet beside the bed or a shape at the slats. Hold breath | 5 | Heartbeat, its breathing, held breath | The held breath itself |
| 4:30-5:00 | It leaves | 2 | Footsteps receding to nothing | 25 s of true quiet (S4) - the deepest relief in the level |
| 5:00-7:00 | Crossing the house to the study with it loose. Unlocking. The pistol | 3 then 2 | Distant steps, a door banging open somewhere, a far bulb popping | The study is dead quiet |
| 7:00-7:30 | Armed. Brief false confidence. `note_04` takes it away | 2 | - | - |
| 7:30-8:30 | The broken cellar door, splinters underfoot, the stairs. Torch dies on the third tread | 4 | Tread creaks, the torch guttering out, furnace tick, drip | The cellar is quieter than upstairs |
| 8:30-9:30 | Finding the crowbar by glow and sound. It scrapes off its hooks. Overhead, footsteps turn and come | 4 | Footsteps through the ceiling, dust | 3 s pause at the top of the stairs (S6) |
| 9:30-10:15 | In the dark with it. Circling the island. Climbing out past the creaky treads | 5 | Its breathing and feet on concrete as the only way to place it | - |
| 10:15-10:45 | Torch flares back at the top. Both items in hand | 2 | Rain returning | Short lull before committing |
| 10:45-13:00 | Finale. Board, hide, breath, board, hide, breath, board, bolt, the door dragging open | 5 in waves (5-3-5-3-5) | Nails shrieking, its answering inhale from somewhere close, the closet, its feet pacing round the foyer | Each wait in the closet; the 3 s after each board before its feet start |
| End | Outside | 0 | Rain, full and open | 4 s of rain alone, then the front door creaking behind you |

---

## 9. HUD and UX

### 9.1 On screen during play (keep it this small)

| Element | Position (1920 x 1080 reference) | Visible |
|---|---|---|
| Centre dot | Screen centre, 6 px | Always; becomes a small ring when an interactable is targeted; a thin cross when the pistol is drawn |
| Interaction prompt | Centred, 90 px below centre | Only when an interactable is targeted. One or two verbs: "Open / hold: quietly", "Take", "Read", "Hide", "Smash (hold)", "Pry (hold)", "Unlock (hold)" |
| Hold progress ring | Around the centre dot | During hold-to-complete actions |
| Noise ring | Around the centre dot | Pulses outward on every noise the player makes, size proportional to loudness, fades in 0.4 s. Can be switched off in options |
| Battery | Top-left: 4-segment icon + spare count | While the flashlight is on, for 3 s after any change, and blinking below 20 % |
| Carried key items | Top-left under the battery: small icons for `key_study`, `key_front_door`, `crowbar` | Once owned |
| Ammo | Beside the FIRE button: "magazine / reserve" | Only while the pistol is drawn |
| Stamina | Thin arc around the SPRINT button | Only while below 100 % |
| Breath | Ring around HOLD BREATH | Only while hiding |
| Objective line | Top centre | 5 s when it changes; always on the pause screen |
| Thought line | Bottom centre, above the prompt | 3.5 s |

No health bar, map, compass, inventory screen, detection meter or enemy indicator.

### 9.2 Touch layout (landscape, twin thumbs)

Reference canvas 1920 x 1080, origin top-left; keep everything inside safe-area insets (at least 72 px left
and right, 48 px top, 80 px bottom: no button reaches below y 1000, clear of the home indicator).
Positions are button centres; sizes are diameters.

Layout rules (they outrank the listed centres if a centre ever has to move): no button smaller than 124 px
(44 pt on a phone); at least 40 px between the edges of any two buttons that can be on screen together;
nothing below y 1000.

| Control | Zone / centre (px) | Size | Behaviour |
|---|---|---|---|
| Move stick | Left zone: x 0-768, y 270-1080 | Base radius 120, knob radius 56 | Floating: appears where the left thumb lands. Dead zone 15 %. Direction is analog, speed is digital |
| Look | Right zone: x 768-1920, full height, wherever there is no button | - | Drag to look. A touch that lands on a button turns into a look as well once it has moved more than 40 px (about 2.5 mm on a 6.1 inch phone) from where it landed. The first 40 px are thrown away, so the camera starts from zero at that moment and an ordinary tap never moves the view. If such a touch is lifted less than 0.3 s after it landed, INTERACT's `quick` tap does not fire (a look flick must not throw a door open); a touch held 0.3 s or longer keeps its button action while it looks, which is how the player looks around during a hold |
| INTERACT | (1650, 770) | 172 | Tap = `quick`, hold = `slow` / progress. Hidden when nothing is targeted |
| FIRE | (1400, 820) | 172 | Only while the pistol is drawn |
| RELOAD | (1610, 560) | 124 | Only while the pistol is drawn, the magazine is not full and reserve > 0 |
| CROUCH | (1786, 938) | 124 | Toggle |
| SPRINT | (1560, 938) | 124 | Toggle; cancels crouch |
| FLASHLIGHT | (1786, 590) | 124 | Tap toggles; hold 0.5 s swaps battery |
| PISTOL | (1786, 420) | 124 | Toggle draw / holster. Hidden until `has_pistol` |
| PAUSE | (1786, 110) | 124 | Opens pause |
| While hiding - PEEK | (300, 820) | 200 | Hold. Replaces the move stick |
| While hiding - HOLD BREATH | (1620, 820) | 200 | Hold. Replaces INTERACT / FIRE / SPRINT / CROUCH |
| While hiding - EXIT | (150, 600) | 124 | Tap. On the left, above PEEK and on the other side of the screen from HOLD BREATH, so a thumb slipping off the breath button cannot leave the spot during an inspection |

Smallest edge gaps with these centres: INTERACT - SPRINT 43 px, PISTOL - FLASHLIGHT 46 px, FIRE - SPRINT
51 px, RELOAD - FLASHLIGHT 55 px; EXIT - PEEK 104 px.

Buttons are faint outlines (about 35 % opacity) that brighten when pressed. Tutorial prompts appear once
each, the first time they are relevant: move, look, flashlight, crouch ("Crouch to move quietly"), door
("Tap: open. Hold: open quietly"), sprint ("Running is loud"), hide, hold breath, peek, battery swap,
pistol.

### 9.3 Options (on title and pause)

Look sensitivity (0.5x-2.0x), brightness, master volume, noise ring on/off. P2: vibration on/off, with a
short phone vibration on each heartbeat while the stalker is within 6 m.

### 9.4 Screens

| Screen | Content |
|---|---|
| Title | "NOT A SOUND", "Chapter One: The Coyle House", "Headphones strongly recommended", buttons Begin and Options. Behind it: rain and house ambience only (no music), a slow dark view of the boarded front door from inside |
| Pause | World frozen, audio paused. Current objective line. Resume, Restart, Options, Quit to title |
| Reading | Note text on a paper panel, world paused, tap to close |
| Death | Black. One line chosen by death cause - `heard`: "It heard you." / `saw_light`: "It saw your light." / `saw_close`: "You were too close." / `heard_breath`: "It heard you breathe." / `saw_hiding`: "It saw where you hid." Then time survived. Buttons: Try again (restart level), Title |
| Escape | Black with rain. "YOU GOT OUT." and the run time. After 4 s, the sound of the front door creaking slowly behind the player, then a second line: "You left the door open." Buttons after 6 s: Play again, Title |

---

## 10. Definition of done (first level)

1. Opens in Xogot without errors; runs in landscape with the `mobile` renderer; title -> play -> death or
   escape -> restart works repeatedly without relaunching.
2. The whole chain in 2.1 can be completed with touch only, in 10-15 minutes by a first-time player, and no
   step can be skipped or soft-locked (out of ammo, out of batteries and all bulbs burst must still be
   winnable).
3. All 11 room ids exist with the connectivity, loop, dead ends and distances of 3.2; total floor area
   under 250 m2.
4. Walk, crouch and sprint use the speeds, strides and stamina of 5.1; all six surfaces give audibly
   different footsteps for both the player and the stalker.
5. Every row of the loudness tables in 6.3 produces both an audible sound and a noise event with the listed
   loudness; the noise ring shows it. No interaction in the level is silent, and no player-made sound
   outside those rows emits a noise event.
6. Doors and drawers have working `quick` and `slow` modes with clearly different sound and loudness.
7. Flashlight: drain, low-battery stutter, swap, proximity flicker, forced off in hiding and in the
   `dark_zone`, relight on leaving the cellar.
8. Pistol: draw, fire, aim assist, dry fire, reload, six rounds in the level; a hit staggers and drives the
   stalker off with the durations of 6.6; it can never die.
9. Stalker: all nine states and both sub-steps behave as in 6.1; hearing follows the formula in 6.2; sight
   and light follow 6.4; bulbs burst near it; a switched-on light lures it; menace levels 1-3 change its
   numbers as in 6.5.
10. Sequences S1-S8 play as timed: stirs, breakout with both bulbs dying (and a player who ran is followed
    to where they ran), guaranteed first inspection with the prompt appearing only as it enters the room,
    breathing room, dark zone, nest return, three-board finale with its answer, escape.
11. Hiding: all seven spots work with their kind's timings and views; peeking, breath, gasp and the four
    ways of being found behave as in 6.7 and section 7.
12. The player can always tell roughly where the stalker is by ear alone: footsteps per surface, throat
    clicks, doors it shoves, bulbs it bursts, stairs under it, footsteps through the ceiling from the
    cellar.
13. HUD shows only what 9.1 lists; touch layout matches 9.2; each tutorial prompt appears once.
14. Death shows the cause-specific line after 2 s of black silence; escape ends on rain and the door.
15. No music anywhere; every audio file comes from the ElevenLabs sound-effects pipeline via
    `sfx_manifest.json`.
16. Holds a steady frame rate on an iPhone: low poly, small textures, very few shadow-casting lights
    (target: the flashlight only).
17. The finale is fair both ways. With no ammunition and the torch off, a player who frees each board while
    the stalker is at a pause point of its horseshoe gets into `hide_foyer_closet` unseen every time and
    can finish with the bolt and the drag. With ammunition, one pistol hit never covers more than one
    board.

---

## 11. Out of scope for this level

Checkpoints or saves; a second level; difficulty settings; inventory screen; map; health; jumping; leaning
outside hiding spots; throwable distractions; more than one enemy; any spoken voice; any music; downloaded
models or art; gyro aiming; controller support.

---

## 12. Changes after review (v1 -> v1.1)

No id was added, renamed or removed. Each line names the sections that moved and who has to mirror it.

1. **Finale reworked (S7 in 2.6; 6.1, 6.2, 6.3, 6.6; DoD 17).** Pry-begin loudness 0.50 -> 0.30, emitted
   once per board and never on resume; board-free stays 0.90; only boards keep hold progress. New: the
   3.0 s "answer" (the `listen` pose) before it investigates a `door_front` noise from `patrol` - added
   because 6 m of path at 3.8 m/s is 1.6 s and getting into the closet takes 2.2 s, so distance alone
   could not make the hide possible. New: any noise >= 0.85 ends `retreat` at once; a board freed during
   `stagger` cancels the retreat. One hit is worth one board. *Tech:* stalker brain, `FrontDoor`.
   *Sound:* 4.3 and 12.3 (`board_pry_start` 0.30, no noise event on resume); the answer's inhale must
   carry from the whole horseshoe into the foyer closet.
2. **Menace-3 patrol is a horseshoe, not the loop (6.5, 3.2, 6.8, section 8).** `hallway` - `kitchen` -
   `living_room`, end to end and back; never enters `foyer` on patrol; every listed point >= 6 m of path
   from the `door_front` working spot. (A closed loop has to cross the foyer, about 3 m from the door, so
   "the loop, 6 m away" cannot exist.) The player's loop in 3.2 is unchanged. *Level/Art:* replace the
   menace-3 loop paragraph of A6.2 with the ordered point list (no `patrol_foyer_1`; the 50 % lap reversal
   goes, there are no laps). *Tech:* walk the list back and forth.
3. **"Saw you go in" rewritten (6.7).** Three explicit tests: (a) sensed under the 6.4 ranges in the last
   1.5 s, (b) within 3 m of the spot's stand point with a clear ray when entry finishes, (c) line of sight
   during the entry while in `chase`. Never through a wall, never in `stagger` / `retreat` / the answer.
   *Tech:* 5.7 uses the same three tests.
4. **S2 first target (2.6, 2.2, 2.1 step 5).** At t = 7.0 it goes to the loudest player noise >= 0.30 made
   since the smash, and to the bank only if there was none. *Tech:* the breakout state records noise
   events; *Sound / Level:* the 8.3 and A6.3 cue sheets describe the quiet case only.
5. **S3 made fair (2.6, 6.7).** Player's spot inspected first; prompt and pulse only when it enters the
   player's room (within 6 m); found meter 2.0 s for that inspection and frozen during the gasp lockout; a
   gasp in that search is lethal only during the inspection. *Tech:* 5.7; *Level/Art:* B6.3 pulse timing.
6. **Loudness rows added (6.3).** Turn scuff 0.02; `door_front` tried by hand 0.30; `back_door_utility`
   tried 0.30 - Sound's three calls are accepted as they stand. Also stated: a landing counts as one
   sprint step, and a player sound with no row has loudness 0. *Tech:* integration step 9 compares both ways.
7. **Cellar access (S6, 6.5 fixed line).** "Investigating, chasing or retreating to `retreat_point_3`".
8. **Touch layout (9.2).** Button-to-look threshold 12 px -> 40 px with the first 40 px discarded; a look
   flick shorter than 0.3 s never fires INTERACT's `quick` tap. Every button >= 124 px, edge gaps >= 40 px,
   nothing below y 1000. New centres: INTERACT (1650, 770), FIRE (1400, 820), RELOAD (1610, 560) 124,
   CROUCH (1786, 938), SPRINT (1560, 938), FLASHLIGHT (1786, 590) 124, PISTOL (1786, 420) 124,
   PAUSE (1786, 110) 124, EXIT (150, 600) on the left. RELOAD shows only when the magazine is not full and
   reserve > 0. *Tech:* 5.8; *Level/Art:* B6.2 (ammo text beside FIRE, stamina arc inside y 1000) and B6.3.

---

## 13. Plan lock (rulings after the last review round)

No id, loudness row or timing of sections 1-10 changed. These rulings close the questions the other
documents left for the Game Director. All four documents and the manifest were checked against each
other at lock; where they still differ on a value, the owner's document wins (sound.md for anything
heard, level_art.md for anything placed or seen, tech.md for how it is built, this file for rules).

**Asked by sound.md (Appendix B3) - all accepted.**

1. Stairs: shorter strides on the stair ramp (5.1 note): 6 / 4 / 12 footstep events a flight for `walk` /
   `sprint` / `crouch_walk`, loudness per step unchanged. Stairs are meant to be the loudest way to move.
2. Stopping a `walk` or `crouch_walk` with half a stride or more travelled lands the trailing foot: one
   ordinary footstep event of that state.
3. Sprinting into a wall lands the pending step at once as one ordinary `sprint` step. Walking into a wall
   has no row in 6.3 and stays loudness 0 (cloth and scuff are heard by the player only).
4. The player's breath is one voice, an adult man; it never speaks.
5. The run opens with the window sash dropping shut behind the player: loudness 0, the stalker is dormant.

**Asked by tech.md (end of section 11) - all accepted as implemented.**

1. A house-wide noise (loudness >= 0.85) is heard at perceived 1.0 wherever the stalker is.
2. Death cause when it notices the player: `saw_light` if the flashlight is on, the room is lit or the
   beam touched it; otherwise `heard` if its current `investigate` / `search` was started by a noise;
   otherwise `saw_close`. Hidden kills: `saw_hiding` ("saw you go in", the peek rule) or `heard_breath`
   (found meter, gasp).
3. Starting to sprint cancels a reload (no rounds are moved); so does entering a hiding spot.
4. A fourth spare battery cannot be taken: the pickup stays, the prompt reads as below, the tap gives the
   refusal sound and makes no noise event.
5. INTERACT decides tap or hold 0.3 s after the thumb lands, so a hold's first sound comes 0.3 s late;
   the hold's total time is unchanged.

**Final copy for the texts tech.md marked `# COPY: Game Director`** (prompts and tutorials, sentence case):

| Id | Text |
|---|---|
| prompt `close` | "Close / hold: quietly" |
| prompt `drag_open` | "Drag open (hold)" |
| prompt `switch` | "Switch" |
| prompt `look` | "Look" |
| prompt `carry_full` | "Can't carry more" |
| `tut_move` | "Left thumb: move" |
| `tut_look` | "Right thumb: drag to look" |
| `tut_flashlight` | "Tap for light. Light can be seen" |
| `tut_hide` | "Hide before it sees you go in" |
| `tut_peek` | "Hold to peek. It can see you peek" |
| `tut_battery_swap` | "Hold the light button: new battery" |
| `tut_pistol` | "A shot only drives it off. It is loud" |

Already given and unchanged: crouch "Crouch to move quietly", door "Tap: open. Hold: open quietly", sprint
"Running is loud", hold breath "Hold to hold your breath" (S3).
