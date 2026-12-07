# NOT A SOUND - Level and Art Direction (v1)

Author: Level/Art Director. Owns: floor plan, surfaces per room, props, lighting, the look, UI visuals.
Ids, mechanics and numbers come from `brief.md` and are not changed here. Where this document gives a
position for something the brief names, this document is the authority for the position only.

Priority tags: **P0** required, **P1** should have, **P2** cut first. Untagged = P0.

---

# PART A - THE HOUSE

## A0. Conventions (read first)

| Thing | Rule |
|---|---|
| Units | Metres. Angles in degrees |
| Axes | Godot: **+X = east, +Z = south, +Y = up**. Maps are drawn north-up, so "north" = -Z |
| Origin | (0, 0, 0) = the north-west inside corner of `kitchen`, on the ground-floor surface |
| Positions | Written `(x, z)` for floor positions, `(x, z, y)` when height matters. **y is height above the GROUND floor** unless a row says "above cellar floor" |
| Room rectangle | Always the clear INSIDE: `x0..x1` by `z0..z1`. Walls are 0.2 m thick and sit in the gaps between rectangles (outer walls: 0.2 m outside the rectangle) |
| Levels | Ground floor surface y = 0.0, ceiling y = 2.6. Cellar floor y = -2.6, cellar ceiling y = -0.4 (2.2 m clear). The 0.4 m between is the floor slab |
| Door | Clear opening 0.9 wide x 2.05 high. Leaf 0.9 x 2.03 x 0.05. Frame: 0.08-wide dark trim on both faces. Handle at y = 1.0 on the latch side. Wall continues above the opening to the ceiling |
| Cased opening ("archway") | Square-headed, no leaf, 2.2 high, width as listed, 0.08 trim |
| "Faces" | The direction the front of a prop points (the side the player uses) |
| Facing left/right | Always from the player standing in front of the prop, looking at it |
| Solid | Has collision for player and stalker and blocks sight, light-of-sight tests and the navmesh |
| Deco | No collision, no interaction (must not be on any walk path unless stated) |

Deviations from the brief's *suggested* shapes (connectivity and distance rules all kept): `cellar` is
10.0 x 5.0 m instead of 7 x 7 (same area; lets the stairs come down inside the house footprint and puts the
west half of the cellar under the kitchen); `master_bedroom` 4.5 x 4.5 and `bathroom` 2.6 x 3.0;
`cellar_stairs` gains a 1.1 x 1.1 landing at the bottom where the route turns 90 degrees into the cellar.

## A1. Floor plan

### A1.1 Rooms

| Room id | x0..x1 | z0..z1 | Size (m) | Ceiling y | Floor surface |
|---|---|---|---|---|---|
| `utility_room` | -3.2..-0.2 | 0.0..3.5 | 3.0 x 3.5 | 2.6 | `tile` |
| `kitchen` | 0.0..5.0 | 0.0..4.5 | 5.0 x 4.5 | 2.6 | `tile` |
| `living_room` | 0.0..6.0 | 4.7..9.7 | 6.0 x 5.0 | 2.6 | `wood`, with a `carpet` rug at x 0.8..5.2, z 5.5..8.9 (leaves a 0.8 m wood border all round) |
| `foyer` | 6.2..9.7 | 4.7..8.2 | 3.5 x 3.5 | 2.6 | `wood` |
| `hallway` | 5.2..16.2 | 2.9..4.5 | 11.0 x 1.6 | 2.6 | `wood` |
| `bathroom` | 13.6..16.2 | 4.7..7.7 | 2.6 x 3.0 | 2.6 | `tile` |
| `child_bedroom` | 16.4..19.9 | 1.7..5.7 | 3.5 x 4.0 | 2.6 | `carpet` (wall to wall) |
| `master_bedroom` | 11.7..16.2 | -1.8..2.7 | 4.5 x 4.5 | 2.6 | `wood`, with a `carpet` rug at x 12.4..15.4, z 0.3..2.3 |
| `study` | 9.9..13.4 | 4.7..8.7 | 3.5 x 4.0 | 2.6 | `wood` |
| `cellar_stairs` (flight) | 5.2..9.2 | 0.0..1.1 | 4.0 x 1.1 | 2.6 (open shaft, see A1.3) | `stairs` |
| `cellar_stairs` (landing) | 9.2..10.3 | 0.0..1.1 | 1.1 x 1.1 | -0.4 | `concrete`, floor at y = -2.6 |
| `cellar` | 0.3..10.3 | 1.3..6.3 | 10.0 x 5.0 | -0.4 | `concrete`, floor at y = -2.6 |
| hall closet niche (part of `hallway`) | 10.2..11.2 | 2.0..2.7 | 1.0 x 0.7 | 2.1 | `wood` |
| porch (outside, not a room id) | 6.2..9.7 | 8.4..9.9 | 3.5 x 1.5 | 2.4 | `wood`, floor at y = -0.05 |

Total walkable area about 205 m2 (limit 250). The blocks x 5.2..9.6 / z 1.3..2.7 and x 9.8..11.5 /
z -1.8..2.7 (minus the niche) are solid, never entered and never seen from inside: fill with nothing, just
make sure the walls around them are closed.

What is under what: the cellar lies beneath nearly all of the kitchen (all but its north 1.3 m), the west end of the hallway, the
foyer's north end and the north strip of the living room. `nest_point` is under the kitchen/living-room
archway. Footsteps in the kitchen, hallway west end and living-room north edge are therefore directly
overhead for a player in the cellar.

### A1.2 Ground floor map (1 char = 0.25 m east-west, 1 line = 0.5 m north-south; north is up)

```
                                                             ####################
                                                             #                  #
                                                             #        b         #
                                                             #                  #
 ######WW##########################3##################       #                  #
 #            #                    3    STAIRS v     #       # MASTER BEDROOM   #
 #      P     #                    ###################       #                C #
 B            1      KITCHEN       #    (solid)      (solid) #                  ###############
 B            1                    #                   #######                  #             #
 #   UTILITY  #                    #####################ccc##########55##########           b #
 # L          #                    #                                            #    CHILD    #
 ##############                    2                  H A L L W A Y             6             #
              #                    2                                            6             #
              ########::::::################:::::########################44######   BEDROOM  $#
              #                        #           C  #             #           #             #
              #                        :              #             #           ##C############
              #                        :              7             #   BATH    #
              #                        :    FOYER     7    STUDY    #           #
              #      LIVING ROOM       :              #             #           #
              #                        #              #             #############
              #                        ######888#######             #
              #                        #              ###############
              #                        #    porch
              ##########################
```

Legend: `1` `door_utility`, `2` `door_kitchen_hall`, `3` `door_cellar`, `4` `door_bathroom`,
`5` `door_master_bedroom`, `6` `door_child_bedroom`, `7` `door_study`, `8` `door_front`, `:` cased opening,
`ccc` `hide_hall_closet`, `C` closet-kind hiding spot, `L` locker, `b` bed (under_bed spot), `$` `piggy_bank`,
`W` `window_utility`, `B` `back_door_utility`, `P` player start. The map is a sketch; the tables are exact.

### A1.3 Cellar level map (same scale; this sits directly below the ground-floor map, same x/z)

```
                                   ######################
                                   #treads 1 > 12   Ld  #      stair flight: top (tread 1) at the west
               #####################################::::#      end, descending EAST; Ld = landing
               #                                        #
               #  north aisle >                      S  #      S = stair foot point (9.75, 1.9)
               #T                                       #      T = tool wall + workbench
               #            #################           #
               #            #               #           #
               #     west   #F   ISLAND     #   east    #      F = furnace (glow faces west)
               #            #################           #
               #                                        #
               #    N          south aisle              #      N = nest_point (1.3, 5.5)
               #                                        #
               ##########################################
```

### A1.4 The stairs (exact)

| Item | Value |
|---|---|
| Top | `door_cellar` in the kitchen's east wall. The kitchen floor runs through the 0.2 m door threshold; tread 1 starts at x = 5.2 |
| Treads | 12, numbered 1 (top) to 12 (bottom). Tread n occupies x = 5.2 + (n-1)/3 .. 5.2 + n/3, full width z 0.0..1.1, top surface at **y = -0.2 x n** |
| Risers | 13 x 0.2 m = 2.6 m total drop (the 13th is tread 12 down to the landing) |
| Creaky treads (`creaky_tread`) | Tread 3 (x 5.87..6.20, y -0.6), tread 6 (x 6.87..7.20, y -1.2), tread 10 (x 8.20..8.53, y -2.0). Visibly paler, split, sagging 2 cm at one end |
| Landing | x 9.2..10.3, z 0.0..1.1, y = -2.6. Opening into the cellar: the whole south side of the landing (x 9.2..10.3 in the wall z 1.1..1.3), 2.0 high, no door |
| Shaft | On the ground floor the stairwell is a closed box x 5.2..9.6, z 0.0..1.1 with its ceiling at y 2.6: the flight is open above all the way up (tall, narrow, black). The slab edge (y -0.4) starts at x = 9.6, so the stalker (2.0 m) has clearance on tread 12 |
| Under the flight | Solid. No walkable or visible space under the stairs |
| Side walls | Rough plaster above y = 0, brick below. A broken handrail on the north wall: bracket stubs only (deco) |
| Collision note for the builder | Give the flight one smooth ramp collider (from (5.2, y 0) down to (9.2, y -2.6)) under the visible treads so neither body snags on risers |
| `dark_zone` volumes | Box A: x 5.87..10.3, z 0.0..1.1, y -2.6..2.6 (flight from tread 3 down, plus landing). Box B: the whole `cellar` rectangle, y -2.6..-0.4 |

## A2. Doorways and openings

Hinge side is the jamb the leaf pivots on. "Parks" = where the leaf rests when fully open (90 degrees).
Every door leaf is hung 1-2 degrees out of true (sagging), paint blistered, and leaves a quarter-circle
scrape mark decal on the floor inside its swing.

| Id | In wall | Opening span | Joins | Hinge jamb | Swings into / parks | State at start |
|---|---|---|---|---|---|---|
| `door_utility` | x -0.2..0.0 | z 1.3..2.2 | `utility_room` - `kitchen` | south (z 2.2) | Into the kitchen; parks flat against the kitchen west wall, z 2.2..3.1 | `closed` |
| `door_kitchen_hall` | x 5.0..5.2 | z 3.25..4.15 | `kitchen` - `hallway` | north (z 3.25) | Into the kitchen; parks against the kitchen east wall, z 2.35..3.25 | `closed` |
| `door_cellar` | x 5.0..5.2 | z 0.1..1.0 | `kitchen` - `cellar_stairs` | north (z 0.1) | Would swing into the kitchen (never opened by the player) | Padlocked: hasp + padlock on the kitchen face at the south jamb, y 1.15. Becomes `broken` in S2 |
| `door_bathroom` | z 4.5..4.7 | x 14.3..15.2 | `hallway` - `bathroom` | east (x 15.2) | Into the bathroom; parks pointing south along x = 15.2 (z 4.7..5.6) | `open` |
| `door_master_bedroom` | z 2.7..2.9 | x 13.3..14.2 | `hallway` - `master_bedroom` | west (x 13.3) | Into the bedroom; parks pointing north along x = 13.3 (z 1.8..2.7) | `open` |
| `door_child_bedroom` | x 16.2..16.4 | z 3.25..4.15 | `hallway` - `child_bedroom` | north (z 3.25) | Into the bedroom; parks pointing east along z = 3.25 (x 16.4..17.3) | `closed` |
| `door_study` | x 9.7..9.9 | z 5.9..6.8 | `foyer` - `study` | south (z 6.8) | Into the study; parks pointing east along z = 6.8 (x 9.9..10.8) | `locked` (`key_study`) |
| `door_front` | z 8.2..8.4 | x 7.5..8.4 | `foyer` - porch (outside) | west (x 7.5) | INTO the foyer, dragging on the floor, stops at 80 degrees | 3 boards + deadbolted |

Cased openings (no leaf):

| Joins | In wall | Span | Width |
|---|---|---|---|
| `kitchen` - `living_room` | z 4.5..4.7 | x 1.6..3.4 | 1.8 |
| `living_room` - `foyer` | x 6.0..6.2 | z 5.55..7.35 | 1.8 |
| `foyer` - `hallway` | z 4.5..4.7 | x 7.15..8.75 | 1.6 |
| `cellar_stairs` landing - `cellar` | z 1.1..1.3 (cellar level) | x 9.2..10.3 | 1.1, 2.0 high |

Door details the builder needs:

| Door | Detail |
|---|---|
| All 6 ordinary doors | Four-panel interior door, texture `door_panel`. Round dull-brass knob (6-sided cylinder, radius 0.03) |
| `door_cellar` | Plank door with a Z-brace, texture `door_cellar`. Padlock: 0.06 x 0.08 x 0.03 box + shackle, hasp plate 0.12 x 0.04. In S1 stirs the padlock swings +/-20 degrees for 0.6 s and a little dust drops from the door head. `broken` look: leaf gone; a 0.12-wide splintered strip stays on the north jamb; two leaf halves lie flat on the kitchen floor at (4.3, 0.6) rotated 25 degrees and (3.6, 1.2) rotated -60 degrees (deco, no collision); the padlock rests at (2.9, 1.7). The `debris` patch (S2) is x 3.5..5.0, z 0.05..1.05 |
| `door_study` | Same four-panel door stained dark instead of painted (tint x0.55). Old lever lock plate under the knob |
| `door_front` | Heavy six-panel door, texture `door_front`, 0.06 thick, dark bottle-green. Deadbolt body (0.08 x 0.12 x 0.04, brass) at the east (latch) edge, y 1.25. Knob y 1.0. Three boards across it on the inside, texture `wood_board`, each 1.3 x 0.15 x 0.03, centred on x 7.95, standing 0.03 proud of the leaf, ends nailed to the frame/wall: board 1 at y 0.55 rolled +4 degrees, board 2 at y 1.10 rolled -3, board 3 at y 1.65 rolled +5. Pry order is top to bottom (3, 2, 1). A freed board drops and stays on the floor against the west wall of the foyer (deco). Rain-grey light shows in a 1 cm line under the leaf |
| Light strip under `door_child_bedroom` | A 0.86 x 0.02 unshaded warm quad (#FFC98A at 60 %) lying on the bedroom carpet along the door bottom, visible from inside the bedroom only while `light_hallway` is `on`; flickers with the bulb and vanishes when it bursts. (Needed because room lights do not spill between rooms, see B2.3) |

## A3. Windows, exits and what is seen through them

Every window except `window_utility` is boarded on the inside with 3-4 `wood_board` planks (each
window-width + 0.3 long, 0.15 high, 0.03 thick, 2-5 degree random roll, 3-6 cm gaps between). Behind the
boards: a flat unshaded quad, the **night gap**, colour #0E131A, with 0.3 m-deep reveal. That is all that is
ever seen through a boarded window. No glass geometry, no exterior modelling.

| Window | Wall | Span | Sill..head y | Notes |
|---|---|---|---|---|
| `window_utility` (type `inspect`) | `utility_room` north (z 0.0) | x -2.2..-1.3 | 1.0..2.0 | The way in. NOT boarded. Sash window, lower sash dropped shut and skewed 3 degrees, frame swollen, flakes of paint on the sill. Dirty glass = quad with texture `window_glass` (alpha 60 %). 0.4 m behind it a backdrop quad 2.0 x 1.4, texture `backdrop_yard` (dead trees and a fence as black shapes on dark blue). Rain streaks: `rain_streak` texture scrolling down on the glass (P1). Brightest window in the house, still very dark. Rattle animation on inspect: sash jolts 1 cm up/down 3 times in 0.5 s |
| `back_door_utility` (type `inspect`) | `utility_room` west (x -3.2) | z 1.3..2.2 | 0..2.05 | A door leaf (texture `door_panel`) fixed shut: two `wood_board` planks nailed across at y 0.7 and y 1.5, plus an iron bar (0.04 x 0.04 x 1.2, texture `metal_rust`) in two brackets at y 1.1. Does not move |
| kitchen window | `kitchen` north (z 0.0) | x 1.3..2.3 | 1.1..2.0 | Over the sink |
| living room windows (2) | `living_room` south (z 9.7) | x 0.8..1.8 and x 4.2..5.2 | 0.9..2.1 | Rotten curtain rags hanging either side (deco quads, texture `fabric_curtain`) |
| foyer sidelights (2) | `foyer` south (z 8.2) | x 7.1..7.35 and x 8.55..8.8 | 0.9..2.0 | Narrow strips either side of `door_front`, 2 short boards each. Source of the "lightning through the boards" seen from the title screen |
| study window | `study` south (z 8.7) | x 11.2..12.1 | 1.1..2.0 | Behind the desk; heavy curtain half torn down |
| bathroom window | `bathroom` south (z 7.7) | x 14.2..14.8 | 1.5..2.0 | Small, over the bath |
| child bedroom window | `child_bedroom` south (z 5.7) | x 18.2..19.2 | 0.9..2.0 | Boards are painted over black (tint x0.3); a few crayon scribbles on them |
| master bedroom window | `master_bedroom` east (x 16.2) | z -1.2..-0.2 | 0.9..2.1 | The loose shutter knocks outside this one: audio anchor `anchor_shutter` at (16.5, -0.7, 1.5) |

Lightning (P1, with the brief's thunder): 0.3 s before each thunder roll every night-gap quad and the
`backdrop_yard` quad switch to #BFD4FF for 0.10 s, back to normal for 0.06 s, then #8FA6D6 for 0.08 s. No
light is cast into the rooms (cheap, and the board gaps read as blades of white). Never during S2.

The only exit is `door_front`. What is seen when it opens (S7 end, S8):

| Item | Value |
|---|---|
| Porch | Floor x 6.2..9.7, z 8.4..9.9 at y -0.05 (`wood`), roof at y 2.4, two square posts 0.12 at (6.4, 9.8) and (9.5, 9.8), three steps down to the south (deco) |
| Outside light | One OmniLight at (7.95, 9.6, 1.9): colour #6F86A8, energy 1.0, range 6, no shadow, cull mask = foyer + porch + dynamic. Hidden until `door_front` starts to open. It is the coldest, brightest thing in the game |
| Backdrop | Quad 8 x 4 at z 12.5 facing north, texture `backdrop_road` (a wet road, one bent mailbox, tree line, slightly lighter sky), unshaded at 70 % |
| Rain | A 3.5 x 1.5 x 3 box of falling streak quads beyond the porch edge (z 9.9..11.4): 40 quads, texture `rain_streak`, fall speed 9 m/s, looping (P1; P0 fallback: none, the sound carries it) |
| Escape trigger (S8) | Box x 7.5..8.4, z 8.45..9.0, y 0..2. Entering it = escaped |
| Title-screen camera | At (7.95, 5.5, 1.45) looking south at `door_front`, FOV 55. Drifts forward 0.4 m over 24 s, then cross-fades back. Only the player glow light (B2.4) at double energy and the lightning light the door |

## A4. Props, room by room

Columns: **Footprint** = floor rectangle (x.., z..) or centre point; **Top** = height of the top surface
above that room's floor; **Class** = `solid`, `deco`, or an interactable type from the brief with its id.
Everything is built from boxes, low-segment cylinders (6-8 sides) and flat quads. Target 12-60 triangles per
prop. Furniture never sits exactly square: give every free-standing prop a 2-8 degree yaw.

Rule for floor clutter: **only the three `debris_patch` areas may look like rubble or broken glass.** Do not
scatter plaster, glass or splinters anywhere else, so the player can trust what the floor is telling them.
Rule for creaky boards: each `creaky_board` is a 0.6 x 1.0 patch of 3 short planks, texture
`floor_wood_creaky` (paler, grey, cupped), raised 1 cm at one corner, with dark gaps round it.

### `utility_room` (start)

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Player start | (-1.5, 0.8) | - | - | Standing, facing south (+Z), flashlight on. The beam lands on the washing machine and `note_01` |
| Washing machine | x -1.7..-1.0, z 2.9..3.5 | 0.9 | solid | `appliance_white`, round door on the north face, rust streaks |
| `note_01` | (-1.35, 3.15, 0.91) | - | `note` | Lies on the washing machine, corner curled |
| `hide_utility_locker` | x -3.2..-2.7, z 2.85..3.45 | 1.9 | `hiding_spot` (locker) | South-west corner, faces EAST. Stand point (-2.2, 3.15) in the 1.0 m gap between locker and washing machine. See A5.1 |
| Water heater | cylinder r 0.28 at (-0.6, 0.5) | 1.6 | solid | `metal_rust`, on a 0.1 plinth, flue pipe r 0.06 to the ceiling. Audio anchor `anchor_water_heater` (-0.6, 0.5, 0.9) |
| Utility sink | x -0.8..-0.2, z 2.6..3.2 | 0.85 | solid | `appliance_white`, on two legs, brown stain down the front |
| Wall shelf | x -3.2..-2.95, z 0.2..1.1, at y 1.5 | - | deco | Three soap boxes (small boxes, `label_tins`) |
| Mop and bucket | (-2.75, 0.45) | 0.3 (bucket) | deco | In the corner, off every path |
| Dead ceiling socket | (-1.7, 1.75, 2.5) | - | deco | Bare socket and 0.15 m flex, no bulb. Never lights |
| Wet footprints | From (-1.75, 0.2) to (-1.5, 0.8) | - | deco | 4 dark print decals: the player's own, coming from the window |
| Audio anchors | `anchor_rain_window` (-1.75, 0.0, 1.5) | | | For the Sound Director's room ambience |

### `kitchen`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Counter run | x 0.2..3.4, z 0.0..0.6 | 0.9 | solid | One box body, `kitchen_cabinet` fronts facing south, worktop slab 0.04 thick overhanging 0.03 |
| `drawer_kitchen_1` | x 0.25..0.75 (in the counter front, z 0.6) | y 0.65..0.80 | `drawer` | Empty. All counter drawers: front 0.5 x 0.15, slide 0.35 south |
| `drawer_kitchen_2` | x 0.85..1.35 | y 0.65..0.80 | `drawer` | Holds `battery_01` |
| Sink | x 1.4..2.2 (in the counter) | 0.9 | solid (part of counter) | Steel basin sunk 0.15, tap (bent cylinder). Audio anchor `anchor_tap_kitchen` (1.8, 0.3, 1.0). Boarded window above |
| `drawer_kitchen_3` | x 2.25..2.75 | y 0.65..0.80 | `drawer` | Empty |
| Stove | x 2.8..3.4, z 0.0..0.6 | 0.9 | solid | `appliance_white`, four black rings, a rusted kettle on top (deco) |
| Wall cupboards | x 0.2..1.2 and x 2.4..3.4, z 0.0..0.35, y 1.45..2.1 | - | solid (above head height, collision optional) | One door hangs from a single hinge, rolled 25 degrees |
| Fridge | x 0.05..0.75, z 3.75..4.45 | 1.7 | solid | `appliance_white`, door 5 degrees ajar, black mould round the seal. Audio anchor `anchor_fridge` (0.4, 4.1, 0.9) |
| Table | x 1.8..3.2, z 2.0..2.8 | 0.75 | solid | Four legs, oilcloth top (`fabric_blanket` tinted) |
| `note_02` | (2.5, 2.4, 0.76) | - | `note` | On the table, under a chipped mug (deco) |
| Chair A | 0.4 x 0.4 at (2.5, 3.15) | seat 0.45, back 0.9 | solid | Pulled out, facing north |
| Chair B | 0.9 x 0.4 at (3.3, 3.45) | 0.4 | solid | Lying on its side, clear of both door swings and of the route from `door_cellar` to `door_kitchen_hall` |
| Hutch | x 4.6..5.0, z 1.3..2.2 | 1.9 | solid | Open shelves, a few broken plates (deco quads) |
| `light_kitchen` fixture | (2.5, 2.3, 2.4) | - | fixture | Enamel shade on a 0.2 m cord. ON at start. See A5.4 |
| `light_kitchen` switch | (0.0, 1.05, 1.3) on the west wall | - | `light_switch` | North of `door_utility` (its latch side), clear of the parked door |
| Seep stain | x 4.2..5.0, z 0.1..1.0 | - | deco | Dark fan-shaped stain decal spreading from under `door_cellar` |
| Audio anchors | `anchor_cellar_door` (5.0, 0.55, 1.0) | | | Dormant breathing, S1 stirs, S2 blows are positioned here |

### `living_room`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Rug | x 0.8..5.2, z 5.5..8.9 | 0.01 | floor surface `carpet` | Texture `rug_pattern`. North-east corner folded over (deco triangle) |
| Fireplace | x 0.0..0.45, z 6.4..8.0 | 1.2 | solid | `wall_brick` surround, firebox opening 0.8 wide x 0.7 high (black inside), wooden mantel shelf 0.55 deep at y 1.2, chimney breast x 0.0..0.3 continuing to the ceiling. Ash fan decal on the hearth. Audio anchor `anchor_chimney` (0.3, 7.2, 0.6) |
| Sofa | x 1.7..3.7, z 8.85..9.65 | seat 0.45, back 0.85 | solid | Faces north. `fabric_sofa`. One seat cushion missing, springs showing (texture) |
| Side table | x 3.85..4.35, z 9.15..9.65 | 0.55 | solid | Dead table lamp on top, shade crushed (deco) |
| `drawer_living_room` | Front 0.4 x 0.12 at y 0.36..0.48 on the side table's north face | - | `drawer` | Holds `battery_03` |
| Armchair | 0.8 x 0.8 at (4.9, 8.2), yaw 30 degrees toward the room centre | seat 0.45, back 0.9 | solid | `fabric_sofa` |
| Coffee table | x 2.1..3.3, z 7.0..7.6 | 0.4 | solid | Stack of swollen magazines (deco box) |
| TV on cabinet | x 4.0..5.0, z 4.7..5.2 | cabinet 0.5, TV to 1.0 | solid | Wooden-case CRT, screen cracked, never on |
| Bookcase | x 0.05..0.45, z 4.8..5.9 | 1.9 | solid | Texture `books` on the front; leaning 4 degrees. Five books flat on the floor in front (deco) |
| `light_living_room` fixture | (3.0, 7.2, 2.35) | - | fixture | Three-arm lamp, one shade missing. OFF at start |
| `light_living_room` switch | (6.0, 7.6, 1.3) on the east wall | - | `light_switch` | South of the foyer opening, living-room side |
| `creaky_board` x2 | `creaky_living_1` x 1.6..2.6, z 4.7..5.3; `creaky_living_2` x 5.3..5.9, z 5.55..6.55 | - | `creaky_board` | 1: just inside the kitchen opening, leaves x 2.6..3.4 clear. 2: just inside the foyer opening, leaves z 6.55..7.35 clear |
| Ceiling damage | above (4.6, 6.4) | - | deco | 1.0 x 0.8 brown ring stain and a bulge; nothing on the floor |

### `foyer`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| `door_front` | see A2 | | `front_door` | Player's working spot: (8.45, 7.65), on the clear strip |
| `debris_patch` (plaster) | x 7.0..8.2, z 7.2..8.2 | 0.03 | `debris_patch` | Texture `debris_plaster` on a floor quad plus 6 small plaster chunks (boxes 0.05-0.12). Clear strip x 8.2..8.7 beside it. Above it: a ceiling hole 1.0 x 0.8 showing lath (dark quad with `ceiling_lath`) |
| `hide_foyer_closet` | x 8.8..9.7, z 4.7..5.35 | 2.05 | `hiding_spot` (closet) | Faces south. Stand point (9.25, 5.85). Closet door to the working spot: 2.4 m. See A5.1 |
| Coat stand | cylinder r 0.18 at (6.5, 5.0) | 1.7 | solid | A rotted coat (two bent quads, `fabric_curtain`) |
| Cracked mirror | On the east wall, z 7.1..7.8, y 1.0..1.8 | - | deco | Flat quad `mirror_cracked`, dull grey, does not reflect |
| Dead chandelier | (7.95, 6.45), hangs from y 2.6 to y 2.05 | - | deco | 6 arms, tilted 12 degrees, cobweb quads. Never lights |
| Fallen boards | x 6.3..6.5, z 7.4..8.1 (appear as boards are pried) | 0.05 | deco | Where freed door boards end up |
| `creaky_board` x2 | `creaky_foyer_1` x 7.3..7.9, z 4.7..5.7; `creaky_foyer_2` x 8.9..9.5, z 6.9..7.9 | - | `creaky_board` | 1: west half of the hallway opening (x 7.9..8.75 stays clear). 2: beside the direct line from the closet to the door |
| Audio anchors | `anchor_front_door_wind` (7.95, 8.2, 1.2), `anchor_porch_rain` (7.95, 9.2, 2.4) | | | |

### `hallway`

The floor stays empty apart from the hazards: nothing solid may narrow the 1.6 m width.

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| `light_hallway` fixture | (10.0, 3.7, 2.5) | - | fixture | Flush frosted-glass dome. ON at start |
| `light_hallway` switch | (5.65, 4.5, 1.3) on the south wall | - | `light_switch` | 0.45 m from `door_kitchen_hall` |
| `hide_hall_closet` | Niche x 10.2..11.2, z 2.0..2.7; louvred door in the north wall at z 2.7..2.9 | 2.05 | `hiding_spot` (closet) | Faces south. Stand point (10.7, 3.4). See A5.1 |
| `debris_patch` (glass) | x 11.6..12.8, z 2.9..3.86 | 0.02 | `debris_patch` | Texture `debris_glass` on a floor quad + 8 flat glass shards (triangles) and 2 frame splinters. Clear strip along the south wall z 3.86..4.5 (0.64 wide) |
| Fallen picture | Leaning on the north wall at (12.2, 2.95) | 0.5 | deco | Empty frame; a pale rectangle + bare hook on the wallpaper above it at y 1.5 |
| `creaky_board` x4 | `creaky_hall_1` x 6.2..6.8, z 2.9..3.9; `creaky_hall_2` x 9.2..9.8, z 3.5..4.5; `creaky_hall_3` x 13.6..14.2, z 3.5..4.5; `creaky_hall_4` x 15.3..15.9, z 2.9..3.9 | - | `creaky_board` | They alternate sides: 1 north, 2 south, (glass north), 3 south, 4 north. A careful player weaves S-N-S-N-S |
| Pictures | North wall x 7.6, 8.9, 14.8; south wall x 10.6, 12.4, 15.7; all at y 1.5 | - | deco | 0.4 x 0.5 quads from `picture_frames`; roll -8, +3, +11, -4, +6, -14 degrees |
| Peeling wallpaper | North wall x 9.0 and x 12.9; south wall x 11.5 | - | deco | 0.5 x 0.9 bent two-quad strips curling off the top of the wall, pale back side showing |
| Ceiling stain | (13.0, 3.7) | - | deco | Brown ring decal 1.2 across |

### `bathroom`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Bath | x 13.7..15.3, z 6.95..7.65 | 0.55 | solid | `appliance_white`, rust-brown tide line, a torn curtain remnant on a rail at y 1.9 (deco, 0.4 long) |
| Toilet | x 15.6..16.1, z 6.9..7.6 | bowl 0.4, cistern 0.9 | solid | Lid missing |
| Basin | x 13.6..14.05, z 5.5..6.1 | 0.85 | solid | On a pedestal. Audio anchor `anchor_tap_bathroom` (13.8, 5.8, 0.95) |
| `cabinet_bathroom` | On the west wall: x 13.6..13.75, z 5.5..6.1, y 1.30..1.85 | - | `cabinet` | Mirror-front cabinet (`mirror_cracked`). Door hinged on its south edge, opens 100 degrees. Holds `battery_02` on the lower shelf |
| `light_bathroom` fixture | (14.9, 6.2, 2.5) | - | fixture | Bare fluorescent tube 0.6 long. OFF at start. Cosmetic flutter when on (A5.4) |
| `light_bathroom` switch | (14.1, 4.7, 1.3) on the north wall, inside | - | `light_switch` | West of the door |
| Pipes | Along the east wall at y 2.2, z 4.8..7.6 | - | deco | r 0.04, `metal_rust`. Audio anchor `anchor_pipes` (16.1, 6.0, 2.2) |
| Walls | - | - | - | `wall_tile` up to y 1.4, `wall_plaster` above; black mould bloom decals in the two south corners |

### `child_bedroom`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Bed | x 18.95..19.85, z 1.8..3.7 | mattress 0.5; clear space under it 0.32 | solid | Iron frame, headboard at the north end (h 0.9), `fabric_bed` mattress, `fabric_blanket` (tint #4A5A78, faded stars) pulled to the EAST side so the west side is open |
| `hide_child_bed` | Under the bed; open side = west edge (x 18.95) | - | `hiding_spot` (under_bed) | Stand point (18.5, 2.8). Player lies with head to the west edge, looking west across the room toward the door |
| `note_03` | (19.4, 1.7, 1.35) on the north wall above the headboard | - | `note` | 0.30 x 0.22 quad, texture `crayon_drawing`, four tape squares |
| Dresser | x 17.0..17.9, z 1.7..2.15 | 0.8 | solid | Three drawer fronts on the south face |
| `drawer_child_dresser` | Top drawer front 0.8 x 0.18 at y 0.56..0.74 | - | `drawer` | Empty |
| Shelf | x 19.65..19.9, z 4.3..5.3 at y 1.25 | - | deco (no collision; it sticks out less than the player's radius) | Plank on two brackets on the east wall. Also holds two books and a 4-block tower |
| `piggy_bank` | (19.75, 4.8, 1.27) | - | `breakable` | Pink ceramic pig 0.16 long x 0.11 wide x 0.12 high (box body, 4 stub legs, snout box, 2 ear triangles), texture `piggy_bank`, facing west. Player stand point `bank_point` (19.0, 4.8). Smashed: the pig vanishes, 6 shard triangles lie on the carpet round (19.45, 4.8) (deco, the only non-debris shards allowed), `key_study` pickup at (19.3, 4.7, 0.02) |
| `hide_child_closet` | x 16.55..17.55, z 5.05..5.7 | 2.05 | `hiding_spot` (closet) | Faces north. Stand point (17.05, 4.55). 2.0 m from `bank_point` |
| Toy chest | x 18.2..19.0, z 5.3..5.7 | 0.45 | solid | Lid open against the wall; a one-eyed teddy sits in it (deco) |
| Rocking horse | 0.3 x 0.8 at (16.85, 2.5), yaw 20 | 0.8 | solid | Paint flaked off its face |
| `light_child_bedroom` fixture | (18.15, 3.7, 2.4) | - | fixture | Torn paper globe. OFF at start |
| `light_child_bedroom` switch | (16.4, 4.35, 1.3) on the west wall, inside | - | `light_switch` | South of the door |
| Walls / floor | - | - | - | `wall_wallpaper_b`; carpet `floor_carpet` tinted #5A6470 (cold blue-grey). Crayon scribble decals low on the west wall |

### `master_bedroom`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Bed | x 13.15..14.75, z -1.8..0.2 | mattress 0.55; clear space under it 0.32 | solid | Wooden frame, headboard at the north wall (h 1.1), `fabric_bed`, `fabric_blanket` (tint #6A5E50) dragged half off the west side |
| `hide_master_bed` | Under the bed; open side = the foot (south edge, z 0.2) | - | `hiding_spot` (under_bed) | Stand point (13.95, 0.65). Player lies looking south at the door |
| `note_05` | (13.6, -1.45, 0.60) | - | `note` | On the west pillow |
| Nightstand L | x 12.6..13.05, z -1.8..-1.35 | 0.55 | solid | "L" = left when standing at the foot of the bed facing the headboard = west |
| `drawer_master_nightstand_l` | Front 0.38 x 0.12 at y 0.36..0.48, south face of nightstand L | - | `drawer` | Holds `battery_04` |
| Nightstand R | x 14.85..15.3, z -1.8..-1.35 | 0.55 | solid | East side |
| `drawer_master_nightstand_r` | Same, on nightstand R | - | `drawer` | Holds `ammo_01` |
| `hide_master_wardrobe` | x 15.55..16.2, z 0.7..1.7 | 2.05 | `hiding_spot` (closet) | Faces west. Stand point (15.05, 1.2) |
| Dressing table | x 11.7..12.2, z 0.4..1.6 | 0.75 | solid | `mirror_cracked` quad above it, y 0.8..1.6 |
| Stool | cylinder r 0.2 at (12.55, 1.0) | 0.45 | solid | On its side |
| Rocking chair | 0.6 x 0.8 at (12.3, 2.15), yaw 40 | seat 0.45, back 1.0 | solid | |
| Rug | x 12.4..15.4, z 0.3..2.3 | 0.01 | floor surface `carpet` | `rug_pattern` tinted x0.7 |
| `creaky_board` | `creaky_master_1` x 14.8..15.4, z -1.2..-0.2 | - | `creaky_board` | In front of nightstand R: the ammo costs a creak unless the player reaches in from x > 15.4 |
| `light_master_bedroom` fixture | (13.95, 0.9, 2.35) | - | fixture | Fringed fabric shade. OFF at start |
| `light_master_bedroom` switch | (14.4, 2.7, 1.3) on the south wall, inside | - | `light_switch` | East of the door |
| Sagging wallpaper | West wall, z -1.4..-0.2 | - | deco | One big sheet (1.2 x 1.6, two bent quads) hanging off the wall |

### `study`

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Desk | x 10.9..12.4, z 8.0..8.7 | 0.76 | solid | Two pedestals with a kneehole x 11.45..11.85. Dark wood (`trim_wood`), green blotter |
| `drawer_study_desk_l` | Front x 11.9..12.35, y 0.52..0.68 on the desk's north face (z 8.0) | - | `drawer` | "L" = left when facing the desk from the room = EAST pedestal. Holds `key_front_door` |
| `drawer_study_desk_r` | Front x 10.95..11.4, same height | - | `drawer` | WEST pedestal. Holds `pistol` |
| `note_04` | (11.65, 8.3, 0.77) | - | `note` | On the blotter. Six spent brass casings stand in a row beside it (deco cylinders r 0.006, h 0.02) |
| Desk chair | 0.45 x 0.9 at (10.18, 7.9) | 0.45 | solid | Lying on its side along the west wall, off the approach to the desk and clear of the door swing |
| Bookshelves | x 13.0..13.4, z 5.0..8.0 | 2.1 | solid | `books` on the west face; one shelf collapsed, books slumped |
| Filing cabinet | x 9.95..10.4, z 4.75..5.3 | 1.3 | solid | `metal_locker` tint; top drawer hangs open (deco) |
| Armchair | 0.8 x 0.8 at (12.3, 5.5), yaw 200 | seat 0.45, back 0.95 | solid | `fabric_sofa` tinted #3A2A20 (leather) |
| Empty gun rack | North wall x 11.0..12.2, y 1.2..1.7 | - | deco | Two brackets and the pale outline of a long gun on the wall |
| `creaky_board` | `creaky_study_1` x 11.35..11.95, z 7.0..8.0 | - | `creaky_board` | Dead centre in front of the kneehole. Both drawers can be reached from the sides: (12.35, 7.5) and (10.95, 7.5) |
| `light_study` fixture | (11.65, 6.7, 2.3) | - | fixture | Green glass pendant on a 0.3 m chain. OFF at start |
| `light_study` switch | (9.9, 5.7, 1.3) on the west wall, inside | - | `light_switch` | North of the door (latch side) |
| Walls | - | - | - | `wall_wood_panel` up to y 1.0, `wall_plaster` above |

### `cellar` (heights in this table are ABOVE THE CELLAR FLOOR, which is at y -2.6)

| Prop | Footprint | Top | Class | Notes |
|---|---|---|---|---|
| Island: furnace | x 3.4..4.6, z 3.2..4.6 | 1.7 | solid | `metal_rust` box, riveted bands. Fire door on the WEST face: grate 0.5 wide x 0.4 high at 0.5..0.9, texture `furnace_grate` (unshaded, glowing). Flue r 0.12 from the top to the ceiling. Audio anchor `anchor_furnace` (3.4, 3.9, 0.7) |
| Island: shelving | x 4.6..7.4, z 3.1..4.7 | 1.9 | solid (one box collider) | Two steel racks back to back, 4 shelves each, loaded with jars, paint tins and boxes (`label_tins` boxes). 0.3 m gap to the ceiling. Sight-blocking |
| Tool wall | West wall, z 1.6..3.2, from 1.0 to 2.0 | - | deco | Pegboard quad, texture `tool_wall` (painted outlines of saw, hammer, wrenches; some tools present as flat quads) |
| `crowbar` | Hangs horizontal on two hooks, centre (0.36, 2.4, 1.35), 0.75 long | - | `pickup` | Once taken, its pale outline shows on the pegboard |
| Workbench | x 0.3..0.9, z 1.6..3.2 | 0.9 | solid | Thick plank top, vise at z 1.8 (deco) |
| `ammo_02` | (0.6, 2.95, 0.91) | - | `pickup` | A torn cardboard cartridge box on the bench |
| Nest | Heap x 0.4..2.3, z 4.9..6.2 | 0.25 | deco (no collision) | A gutted mattress, rag heaps (3 squashed boxes, `fabric_bed`), shredded wallpaper strips, long scratch decals on the floor and both walls. Beside it at (2.3, 6.0) a pile of about 15 dull dead light bulbs (6-sided spheres r 0.03): it takes them. `nest_point` = (1.3, 5.5) |
| Coal bin | x 9.0..10.3, z 5.3..6.3 | 1.0 | solid | Plank walls, black heap inside |
| Support post | 0.15 x 0.15 at (8.7, 3.9) | to ceiling | solid | `trim_wood` |
| Crates | x 5.0..6.0, z 1.3..1.7 | 0.6 | solid | Against the north wall; north aisle stays 1.4 wide here, 1.8 elsewhere |
| Newspaper bundles | x 5.5..6.3, z 6.1..6.3 | 0.5 | solid | Against the south wall; south aisle stays 1.4 wide here, 1.6 elsewhere |
| Pressure tank | cylinder r 0.4 at (8.8, 1.75) | 1.6 | solid | `metal_rust`, stands just west of the stair opening so nobody can cut straight from the landing into the north aisle |
| Leaking pipe + puddle | Pipe on the north wall at 2.0 high, x 6.0..8.8, into the tank. Puddle r 0.4 at (8.1, 1.8) | - | deco | Puddle = dark decal. Audio anchor `anchor_drip` (8.1, 1.7, 0.0) |
| Ceiling | - | - | - | `ceiling_joists`; cobweb quads in all four corners and on the flue |
| Walls | - | - | - | `wall_brick`, white salt bloom decals near the floor |

Cellar measurements (check against brief 3.2): island 4.0 x 1.6; north aisle 1.8 (1.4 at the crates);
south aisle 1.6 (1.4 at the bundles); walk from the bottom tread (9.2, 0.55) round the pressure tank
to the tool-wall stand point (1.4, 2.4): 9.8 m by the north aisle, 13.5 m by the south aisle; `nest_point` to the crowbar
3.2 m; furnace glow centre to the crowbar 2.9 m.

## A5. Hiding spots, pickups, notes, lights, hazards (index tables)

### A5.1 Hiding spots

Hidden camera = where the player's eyes are while inside (eye heights from brief section 7). Stand point =
where the player stands to enter and is put back on exit; it is also the stalker's `inspect` standing point.

| Id | Kind | Room | Footprint | Faces | Stand point | Hidden camera (x, z, y) -> looks | In the normal view / only when peeking |
|---|---|---|---|---|---|---|---|
| `hide_utility_locker` | locker | `utility_room` | x -3.2..-2.7, z 2.85..3.45 | east | (-2.2, 3.15) | (-2.95, 3.15, 1.55) -> east | Washing machine top, far wall / `door_utility` (27 degrees left) |
| `hide_hall_closet` | closet | `hallway` | niche x 10.2..11.2, z 2.0..2.7 | south | (10.7, 3.4) | (10.7, 2.45, 1.55) -> south | A 1.8 m slice of hallway dead ahead / up and down the hallway |
| `hide_foyer_closet` | closet | `foyer` | x 8.8..9.7, z 4.7..5.35 | south | (9.25, 5.85) | (9.25, 5.0, 1.55) -> south | `door_front` (22 degrees right), `door_study` (left) / living-room opening. The hallway opening is beside and behind: it arrives unseen from the right |
| `hide_child_bed` | under_bed | `child_bedroom` | under bed x 18.95..19.85, z 1.8..3.7 | west | (18.5, 2.8) | (19.15, 2.8, 0.25) -> west | Carpet and the bottom of `door_child_bedroom` (18 degrees left) / the closet |
| `hide_child_closet` | closet | `child_bedroom` | x 16.55..17.55, z 5.05..5.7 | north | (17.05, 4.55) | (17.05, 5.4, 1.55) -> north | `door_child_bedroom` (21 degrees left), dresser / the bed and shelf |
| `hide_master_bed` | under_bed | `master_bedroom` | under bed x 13.15..14.75, z -1.8..0.2 | south | (13.95, 0.65) | (13.95, -0.1, 0.25) -> south | Rug and the bottom of `door_master_bedroom` dead ahead / wardrobe, dressing table |
| `hide_master_wardrobe` | closet | `master_bedroom` | x 15.55..16.2, z 0.7..1.7 | west | (15.05, 1.2) | (15.9, 1.2, 1.55) -> west | Dressing table, rug / the door (35 degrees left), the bed (right) |

Looks:

| Kind | Build |
|---|---|
| closet | Dark wooden wardrobe box, size = footprint x 2.05 high, one door covering the whole front, texture `closet_slats` (horizontal louvres, opaque in the world), knob on the right, hinged left. `hide_hall_closet` is the same door set flush in the hallway wall with a 0.08 frame; `hide_foyer_closet` looks built-in (frame meets the ceiling with a 0.55 blank panel above the door). Door opens 100 degrees for entry/exit and when torn open; eases 15 degrees for peeking |
| locker | Steel locker 0.5 deep x 0.6 wide x 1.9 high, texture `metal_locker` (grey-green, rust at the foot), three vent slits across the door at y 1.50..1.62, bent handle. Dented. Door opens 100 degrees / 15 for peeking |
| under_bed | Nothing extra: the bed frames already leave 0.32 m. A dust-ruffle of shadow: the floor under each bed is a darker decal |
| View from inside | Not real geometry: a full-screen overlay per kind (B6.6) over the hidden camera |

### A5.2 Pickups

Contents of a drawer/cabinet are children of its moving part, sit on its floor, and cannot be targeted
until it is open. World y is given for the closed position.

| Pickup id | Item | Position (x, z, y) | In / on | World model |
|---|---|---|---|---|
| `battery_01` | `battery` | (1.10, 0.35, 0.68) | `drawer_kitchen_2` | Two fat cells taped side by side, 0.07 x 0.035 x 0.06, black body, orange top (#D9822B) |
| `battery_02` | `battery` | (13.68, 5.8, 1.36) | `cabinet_bathroom` | same |
| `battery_03` | `battery` | (4.10, 9.30, 0.38) | `drawer_living_room` | same |
| `battery_04` | `battery` | (12.82, -1.55, 0.38) | `drawer_master_nightstand_l` | same |
| `ammo_01` | `ammo` (2) | (15.07, -1.55, 0.38) | `drawer_master_nightstand_r` | Two brass rounds (cylinders r 0.006 x 0.03) lying on a scrap of cloth |
| `ammo_02` | `ammo` (2) | (0.6, 2.95, -1.69) | On the cellar workbench | Torn cartridge box 0.06 x 0.04 x 0.03, two rounds spilled beside it |
| `pistol` | `pistol` | (11.17, 8.25, 0.56) | `drawer_study_desk_r` | Same mesh as the viewmodel (B5.1), lying on its side on an oily rag |
| `key_front_door` | `key_front_door` | (12.12, 8.25, 0.56) | `drawer_study_desk_l` | Brass key 0.09 long (ring + shaft + 2 teeth, 3 boxes) with a paper tag |
| `key_study` | `key_study` | (19.3, 4.7, 0.02) | On the carpet, only after the bank is smashed | Dark iron key 0.07 long on a loop of red ribbon (#A32A22) |
| `crowbar` | `crowbar` | (0.36, 2.4, -1.25) | Tool wall hooks | Hex bar 0.75 long, r 0.012, hooked claw one end, chipped blue-black paint |

### A5.3 Notes (text is the brief's final copy, repeated here so the builder has it in one place)

World model: a 0.21 x 0.15 paper quad, texture `paper_note`, lying flat with one corner lifted (two
triangles bent 20 degrees). `note_03` is the `crayon_drawing` quad on the wall.

| Id | Position (x, z, y) | Overlay | Text |
|---|---|---|---|
| `note_01` | (-1.35, 3.15, 0.91) on the washing machine | Paper | To whoever got in: Every way out is nailed shut and I'm the one who nailed it. Not to keep you in. To keep IT in. It sleeps under the kitchen as long as the house is quiet and dark. So walk soft. Keep your light low. - A. Coyle |
| `note_02` | (2.5, 2.4, 0.76) on the kitchen table | Paper | The front door is boarded and deadbolted. The deadbolt key is in my desk. The study is locked. The study key is in the boy's bank, on his shelf. You will have to break it. I wanted it to cost something. The pry bar is down cellar, with it. I padlocked that door and I am not going back for it. |
| `note_03` | (19.4, 1.7, 1.35) on the wall over the child's bed | Paper with the drawing image above the caption (B6.5) | (A child's crayon drawing. A tall thin figure stands at the foot of a bed. Every lamp in the picture has been scribbled out in black.) |
| `note_04` | (11.65, 8.3, 0.77) on the study desk | Paper | Six shots I put in it. It fell down. It got up. Bullets hurt it; they don't stop it. It runs off and it comes back worse. Hide where it hasn't seen you go. When it comes close, don't breathe. And nothing burns down cellar. My lantern died on the third step. |
| `note_05` | (13.6, -1.45, 0.60) on the pillow, master bed | Paper | It comes to light like a moth, and then the light dies. I left the lamp on in the far room once and slipped past it the other way. It worked once. |

### A5.4 Light fixtures and switches

Every working fixture = a small shade/bulb mesh + one OmniLight3D 0.15 m below the fixture position, no
shadow, distance attenuation 1.2, lighting only its own room (render-layer rule in B2.3).

| Id | Fixture (x, z, y) | Switch (x, z, y) | Start | Range (m) | Energy | Colour | Fixture look |
|---|---|---|---|---|---|---|---|
| `light_kitchen` | (2.5, 2.3, 2.4) | (0.0, 1.05, 1.3) | `on` | 6.0 | 1.4 | #FFC98A | Enamel cone shade on a cord |
| `light_hallway` | (10.0, 3.7, 2.5) | (5.65, 4.5, 1.3) | `on` | 7.5 | 1.4 | #FFC98A | Flush glass dome |
| `light_living_room` | (3.0, 7.2, 2.35) | (6.0, 7.6, 1.3) | `off` | 6.5 | 1.4 | #FFC98A | Three-arm lamp, one shade missing |
| `light_bathroom` | (14.9, 6.2, 2.5) | (14.1, 4.7, 1.3) | `off` | 4.5 | 1.2 | #CFE4D8 | Bare tube. Working but unsteady: energy wobbles +/-8 % at random 6-12 Hz steps, with a 0.1 s dropout every 3-7 s. Cosmetic only; it counts as `on` |
| `light_child_bedroom` | (18.15, 3.7, 2.4) | (16.4, 4.35, 1.3) | `off` | 5.0 | 1.3 | #FFC98A | Torn paper globe |
| `light_master_bedroom` | (13.95, 0.9, 2.35) | (14.4, 2.7, 1.3) | `off` | 5.5 | 1.3 | #FFC98A | Fringed shade |
| `light_study` | (11.65, 6.7, 2.3) | (9.9, 5.7, 1.3) | `off` | 5.0 | 1.2 | #E8D9A0 | Green glass pendant (shade tinted #3F6B4A) |

| State | Look |
|---|---|
| `off` | Bulb mesh dull grey (#4A4A44). Switch nub down |
| `on` | Bulb mesh unshaded #FFE2B0, light enabled. Switch nub up |
| Dying (1.5 s before `burst`, and `light_kitchen` from S2 t 5.5) | Light energy jumps between 0.15 and 1.0 of normal in random steps at 20 Hz; bulb mesh blinks with it |
| `burst` | One frame-flash at 2.5x energy for 0.05 s, then dark for good. Bulb mesh swapped for a jagged stub. 6 bright specks fall from the fixture and vanish at the floor (0.5 s). No floor debris is created |

Switch model: plate 0.07 x 0.11 x 0.015 (`light_switch`), toggle nub 0.015 that flips. Yellowed, a dark
finger-smear decal round it so it can be found in torchlight.

Dead fixtures (deco, never light): bare socket in `utility_room` (-1.7, 1.75, 2.5); chandelier in `foyer`
(7.95, 6.45); caged bulb on the cellar ceiling at (5.4, 2.2); none on the stairs.

Other lights in the level:

| Light | Position (x, z, y) | Type | Range | Energy | Colour | Behaviour |
|---|---|---|---|---|---|---|
| Furnace glow | (3.0, 3.9, -1.9) | Omni, no shadow | 5.5 | 0.7 | #FF6A1F | Always on. Energy drifts +/-15 % on a slow 0.4-0.9 Hz wander. Lights the cellar only. The tool wall, bench and nest sit inside it; the far (east) end of the cellar gets only a dull orange edge on the aisle walls |
| Stair slit | (9.75, 0.55, -1.0) | Omni, no shadow | 3.0 | 0.25 | #6C7A8C | Always on. Lights only the landing and the bottom of the flight, so from the cellar the opening reads as a dim grey upright slot |
| Porch light | see A3 | Omni | 6 | 1.0 | #6F86A8 | From the moment `door_front` starts to open |
| Flashlight, player glow, muzzle flash | on the player | | | | | B2.4, B2.5, B5.3 |

### A5.5 Hazard index

| Id | Type | Room | Rectangle |
|---|---|---|---|
| `creaky_hall_1` | `creaky_board` | `hallway` | x 6.2..6.8, z 2.9..3.9 |
| `creaky_hall_2` | `creaky_board` | `hallway` | x 9.2..9.8, z 3.5..4.5 |
| `creaky_hall_3` | `creaky_board` | `hallway` | x 13.6..14.2, z 3.5..4.5 |
| `creaky_hall_4` | `creaky_board` | `hallway` | x 15.3..15.9, z 2.9..3.9 |
| `creaky_foyer_1` | `creaky_board` | `foyer` | x 7.3..7.9, z 4.7..5.7 |
| `creaky_foyer_2` | `creaky_board` | `foyer` | x 8.9..9.5, z 6.9..7.9 |
| `creaky_living_1` | `creaky_board` | `living_room` | x 1.6..2.6, z 4.7..5.3 |
| `creaky_living_2` | `creaky_board` | `living_room` | x 5.3..5.9, z 5.55..6.55 |
| `creaky_study_1` | `creaky_board` | `study` | x 11.35..11.95, z 7.0..8.0 |
| `creaky_master_1` | `creaky_board` | `master_bedroom` | x 14.8..15.4, z -1.2..-0.2 |
| `creaky_tread_3` / `_6` / `_10` | `creaky_tread` | `cellar_stairs` | treads 3, 6, 10 (A1.4) |
| `debris_hall` | `debris_patch` | `hallway` | x 11.6..12.8, z 2.9..3.86 |
| `debris_foyer` | `debris_patch` | `foyer` | x 7.0..8.2, z 7.2..8.2 |
| `debris_kitchen` | `debris_patch` | `kitchen` | x 3.5..5.0, z 0.05..1.05 (absent until S2 t 5.5) |
| `dark_zone` | `dark_zone` | stairs + cellar | boxes A and B (A1.4) |

## A6. Stalker placement, patrol and scripted moments

### A6.1 Spawn and navigation

| Item | Value |
|---|---|
| Spawn | `nest_point` (1.3, 5.5), cellar floor (y -2.6). State `dormant`: lying curled in the nest, head to the west, not visible to the player before S2 (the cellar cannot be entered) |
| Walkable for it | Every room floor, the stair flight and landing, through every door opening and cased opening. NOT: closet/locker interiors, under beds, the porch, `study` while `door_study` is `locked` |
| Clearances | Narrowest gaps on its routes: doors 0.9, hallway beside the glass 0.64 (it walks straight over hazards; it does not avoid creaky boards or debris, and its own steps on them should be heard), cellar aisles 1.4. Its body radius is 0.35, so all are passable |
| Navigation mesh | One region for the ground floor, one for the stairs + cellar, joined at the top tread. Bake with agent radius 0.35, height 2.0. All `solid` props are obstacles; `deco` props are not |

### A6.2 Patrol and retreat points

| Id | Position (x, z) | Level | While paused it faces |
|---|---|---|---|
| `patrol_utility_room_1` | (-1.6, 1.9) | ground | The locker (south-west) |
| `patrol_kitchen_1` | (1.2, 3.3) | ground | North-east, toward the table and `door_cellar` |
| `patrol_living_room_1` | (3.0, 6.3) | ground | South, across the rug |
| `patrol_living_room_2` | (1.4, 8.3) | ground | East, toward the foyer opening |
| `patrol_foyer_1` | (7.95, 6.3) | ground | South, at `door_front` |
| `patrol_hallway_1` | (7.95, 3.7) | ground | East, down the hallway |
| `patrol_hallway_2` | (11.3, 3.7) | ground | West (it stands between the hall closet and the glass) |
| `patrol_hallway_3` | (14.9, 3.7) | ground | East, at `door_child_bedroom` |
| `patrol_bathroom_1` | (14.9, 5.9) | ground | South |
| `patrol_child_bedroom_1` | (18.0, 4.1) | ground | East, between bed and shelf |
| `patrol_master_bedroom_1` | (13.9, 1.3) | ground | North, at the bed |
| `patrol_study_1` | (11.6, 6.3) | ground | South, at the desk. Usable only after `study_unlocked` |
| `retreat_point_1` | (-2.5, 0.9) | ground | `utility_room`, facing the north-west corner |
| `retreat_point_2` | (12.3, -0.8) | ground | `master_bedroom`, facing the west wall |
| `retreat_point_3` | = `nest_point` (1.3, 5.5) | cellar | Facing the south-west corner |
| `nest_point` | (1.3, 5.5) | cellar | - |

Menace-3 loop order (brief 6.5): `patrol_hallway_1` -> `patrol_foyer_1` -> `patrol_living_room_1` ->
`patrol_kitchen_1` -> back through `door_kitchen_hall` to `patrol_hallway_1`. One lap is about 18 m. After
each lap it may reverse direction (50 %), so the finale cannot be timed by rote.

### A6.3 Scripted moments - where things happen (timings and rules are the brief's S1-S8)

| Sequence | Level direction |
|---|---|
| S1 stirs | Sound and motion at `anchor_cellar_door`. Visible part: the padlock swings, the `door_cellar` leaf jolts 1 cm toward the kitchen, a few dust specks drop from the door head. If `light_kitchen` is on it dips to 80 % for 0.15 s |
| S2 breakout | Blows 1 and 2 (t 2.5, 4.0): the leaf jolts 3 cm, a split appears (swap to texture `door_cellar` frame 2 at t 4.0). Blow 3 (t 5.5): leaf removed, halves and padlock placed as in A2, `debris_kitchen` appears, a burst of 12 splinter specks flies west for 0.4 s. t 7.0: it stands at `breakout_point` (4.5, 0.55) facing west, 0.5 s after `light_kitchen` burst, so it is only ever a black shape in the doorway. Its route to the bank: (4.4, 0.55) -> (4.4, 3.7) -> through `door_kitchen_hall` -> along the hallway centre line z 3.7 -> through `door_child_bedroom` -> `bank_point` (19.0, 4.8). Path length 15.6 m (requirement >= 13). With both doors closed it is in the bedroom doorway at about t 15 s; never before t 12 s. `light_hallway` (x 10.0) starts dying when it reaches x 6.0 and bursts as it passes underneath |
| S3 first inspect | It walks to the stand point of the player's spot. Closet/locker: bends until its face is level with the slats, 0.35 m from the door (`inspect_bend`). Bed: stands at the open side with both feet 0.4 m from the bed edge, toes toward the bed (`inspect_stand`); the player sees feet and shins only |
| S5 dark zone | Boxes A and B (A1.4). The grey of the stair slit and the orange of the furnace are the only two things visible from the landing |
| S6 nest return | Pause point `stair_top_point` (4.5, 0.55) in the kitchen, facing east down the stairs, 3 s. Then down the flight, landing, `stair_foot_point` (9.75, 1.9), round the pressure tank, west along the NORTH aisle via `nest_route_a` (2.6, 2.3) - straight past the tool wall, where it heard the scrape - then south to `nest_point`. Search wander points (all within 3.5 m of the nest): (1.5, 2.7), (2.8, 4.6), (1.3, 5.5), (3.0, 5.8). At the nest it crouches and paws through the heap (`nest_paw`). It leaves by the north aisle. The player's intended escape: slip down the west side to the SOUTH aisle as it comes along the north one, wait at the east end of the island, then take the stairs |
| S7 finale | Working spot (8.45, 7.65). Boards come off top first and are placed on the floor at x 6.3..6.5, z 7.4..8.1. When the door drags open the porch light and rain appear (A3) and cold light floods the foyer floor |
| S8 escape | Trigger box in A3 |

Extra visual beats (no rule changes):

| Id | Priority | What |
|---|---|---|
| V1 | P1 | Dust from above: while the player is in the cellar and it walks on the floor overhead, 4-6 pale specks fall from the cellar ceiling under each of its footsteps |
| V2 | P1 | After S2 a trail of long pale scratch decals runs across the kitchen tiles from `door_cellar` toward `door_kitchen_hall` |
| V3 | P2 | Any door it has shoved open is left hanging 5 degrees further out of true |
| V4 | P2 | When it stands at a closet during `inspect`, the slat overlay darkens by 40 % (its body blocks what little light there is) |

---

# PART B - THE LOOK

## B1. Art bible

Four rules everything else follows:

1. **Black is the main colour.** At any moment 60-80 % of the screen is black or nearly so. Shapes are read
   by the torch cone, a room bulb, or silhouette.
2. **Chunky and honest.** Low resolution, hard pixels, flat-shaded boxes, 32 texture pixels per metre. No
   smoothing, no gloss, no bloom. If it could not have run on a 1997 console it does not belong.
3. **Everything is damp, sagging and brown-green.** The house palette is desaturated; nothing in the
   architecture is brighter than dirty plaster.
4. **Warm saturated colour means "you can use this".** Orange, brass, red and paper-cream are reserved
   for pickups, notes, knobs, switches and the furnace. Nothing else in the house may use them.

### B1.1 Palette

| Name | Hex | Used for |
|---|---|---|
| Ink | #050608 | Fog, clear colour, deepest shadow, UI black |
| Night | #0E131A | Night gaps in windows, ambient tint |
| Night light | #1A2230 | Sky in backdrops, ambient colour |
| Soot | #1E140E | Gaps between boards, firebox, line work in textures |
| Rot brown | #2B1E16 | Dark woodwork, trim, panelling, furniture |
| Board brown | #4A3424 | Floorboards, doors under the paint |
| Pale board | #7A6248 | Creaky boards, raw planks, worn edges, pegboard |
| Wallpaper green | #5C6447 | Wallpaper A dark stripe |
| Wallpaper faded | #8A8A63 | Wallpaper A light stripe, old paint |
| Faded rose | #8C6A62 | Wallpaper B motif |
| Plaster | #A39C88 | Plaster, paper B ground (the brightest wall colour) |
| Stain | #5A4A32 | Water stains, curtain rags |
| Mould | #2F3A2A | Mould blooms, sofa |
| Tile cream | #B8B29A | Floor tiles (light) |
| Tile green | #5F7468 | Floor tiles (dark), locker paint |
| Concrete | #55585A | Cellar floor, mirrors |
| Brick | #4E2F27 | Cellar walls, fireplace |
| Rust | #7A3B1E | Rust everywhere |
| Enamel | #C9C4B0 | Appliances, bath, wall tiles |
| Carpet red | #5A2A26 | Carpet, rug |
| Rug ochre | #7A5A2E | Rug pattern |
| Door green | #2F4A3A | Front door |
| Accent orange | #D9822B | Battery tops (reserved) |
| Accent brass | #B8963A | Keys, rounds, knobs, deadbolt (reserved) |
| Accent red | #A32A22 | Key ribbon, UI warnings (reserved) |
| Paper | #D9CFB4 | Notes (reserved), UI paper |
| Bone | #D8D2C0 | The stalker's face - the only pale thing that moves |
| Stalker skin | #121417 | Its body |
| Torch | #FFF1D0 | Flashlight |
| Tungsten | #FFC98A | Room bulbs, light strip |
| Furnace | #FF6A1F | Furnace glow and grate |
| Lightning | #BFD4FF | Lightning in window gaps |
| Porch night | #6F86A8 | Outside light at the end |
| UI white | #E8E4D8 | All HUD lines and text |

### B1.2 Textures

How they are made: one seeded Python script (Pillow + NumPy) that paints every PNG from the recipes below
and writes them into the project's texture folder; the PNGs are committed. No photos, no downloads, no AI
image generation. Shared recipe steps: **(n)** per-pixel value noise +/-6-10 %; **(b)** soft blotches
(3-6 random blurred discs multiplied in); **(c)** cracks = 1 px random-walk lines in Soot; **(q)** finish by
snapping every pixel to the nearest of at most 16 colours taken from B1.1 and their 25 % darker / lighter
shades. Textures tile on both axes unless marked "single". No mipmaps, no compression artefacts (import
lossless, see B2.2). "Frames" = side by side in one PNG.

| Name | Size | Shows | Recipe |
|---|---|---|---|
| `floor_wood` | 64x64 | Floorboards, 4 boards across (16 px each) running along V | Board brown, each board shifted +/-10 % value; 1 px Soot gaps; staggered butt joints; 2 nail dots per joint; streak noise along the board; (b)(q) |
| `floor_wood_creaky` | 64x64 | Three cupped, grey, split boards | As above in Pale board greyed 20 %; 2 px black gaps; one diagonal split; light edges, dark middles |
| `floor_tile` | 64x64 | 4x4 checker of 16 px tiles | Tile cream / Tile green; 1 px grout #2B2A26; 3 tiles with (c); one tile missing (Concrete); grime darkening along grout; (n)(q) |
| `floor_carpet` | 64x64 | Dense worn carpet (greyscale-ish red, tinted per room) | Carpet red; strong (n); 4 dark (b); one paler threadbare oval |
| `rug_pattern` | 64x64 | Diamond lattice rug | Rug ochre lattice on Carpet red, 16 px repeat; (n); one worn patch |
| `floor_concrete` | 64x64 | Damp slab | Concrete; (n)(b); 2 (c); pale salt specks; dark damp patches |
| `stairs_wood` | 64x32 | One tread plank, single | Board brown; pale worn oval in the middle; dark nosing line on one long edge |
| `wall_plaster` | 64x64 | Cracked dirty plaster | Plaster darkened 12 %; 3 (c); yellow-brown Stain drips from the top edge; (n)(q) |
| `wall_wallpaper_a` | 64x64 | Striped paper | 8 px stripes Wallpaper green / Wallpaper faded; a 2 px dot motif every 16 px; vertical Stain streaks; one paper seam with a shadow line |
| `wall_wallpaper_b` | 64x64 | Rose-sprig paper | Plaster ground; a 6 px Faded rose sprig on a 16 px diagonal grid; Stain blotches |
| `wall_tile` | 64x64 | Small white wall tiles | 8 px Enamel tiles, grey grout; Mould speckle thick in the bottom third; 4 missing tiles |
| `wall_brick` | 64x64 | Old brick | 16x8 px bricks in running bond, Brick +/-15 %; mortar #2B2A26; bottom third darker (damp); white salt specks |
| `wall_wood_panel` | 64x64 | Dark panelling, single vertically | 16 px vertical panels in Rot brown with 1 px lighter bevel lines; a rail across the top 6 px. Mapped once over the 1.0 m band |
| `ceiling_plaster` | 64x64 | Stained ceiling | Plaster darkened 25 %; 2 brown ring stains; (c) |
| `ceiling_lath` | 32x32 | Hole in a ceiling | Soot with 4 px Rot brown lath strips |
| `ceiling_joists` | 64x64 | Cellar ceiling | Rot brown boards from below; a darker 12 px joist band every 32 px; cobweb pixels |
| `trim_wood` | 32x32 | Dark varnished wood | Rot brown; grain streaks; a few Pale board chips |
| `door_panel` | 32x64 | Four-panel door, single | Wallpaper faded paint, 4 recessed panels (1 px light/dark bevels), paint chipped to Board brown at edges, hand grime at mid height |
| `door_cellar` | 64x64, 2 frames of 32x64 | Plank door intact / split, single | 5 vertical planks in Board brown, Z-brace, two iron strap hinges; frame 2 adds a jagged pale split down the middle |
| `door_front` | 32x64 | Six-panel front door, single | Door green, peeling to Board brown, brass letter slot |
| `wood_board` | 64x16 | Raw nailing plank, single | Pale board; saw-mark streaks; 2 dark nail heads each end; one split end |
| `closet_slats` | 32x64 | Louvred door, single | Rot brown frame 3 px; louvres on a 4 px pitch (3 px slat, 1 px Soot gap) |
| `metal_locker` | 32x64 | Locker door, single | Tile green paint; 3 black slits near the top; Rust rising from the bottom and round the slits |
| `metal_rust` | 32x32 | Rusted iron | Rust and #2B2A26 mottle; rivet dots every 16 px |
| `appliance_white` | 32x32 | Yellowed enamel | Enamel; Rust streaks running down; black chips |
| `kitchen_cabinet` | 32x32 | Cabinet front, single | Top 8 rows: drawer front with a brass (Accent brass) pull. Rest: a panelled door in Wallpaper faded paint |
| `fabric_bed` | 32x32 | Mattress ticking | Plaster ground with thin blue-grey stripes; Stain blotches |
| `fabric_blanket` | 32x32 | Woven check, greyscale (tinted per use) | 8 px check, (n) |
| `fabric_sofa` | 32x32 | Mouldy velvet | Mould green, (n), a button every 16 px, one tear |
| `fabric_curtain` | 32x32 RGBA | Rotten cloth, single | Stain with vertical fold bands; ragged transparent bottom edge and holes |
| `books` | 64x32 | A row of spines | 10-12 spines 4-7 px wide in muted reds, greens, browns; one gap; one leaning |
| `label_tins` | 32x32, 2x2 atlas | Jar, paint tin, soap box, carton faces | Simple label blocks; keep them grey-brown (no accent colours) |
| `tool_wall` | 64x32 | Pegboard, single | Pale board with a dot grid; black painted outlines of a saw, hammer, two wrenches, and (pale, unpainted) the crowbar's shape |
| `picture_frames` | 64x64, 2x2 atlas | Four framed pictures | Dark frames; two portraits whose faces are blank pale ovals, one house, one landscape; all browned |
| `mirror_cracked` | 32x32 | Dead mirror, single | Concrete-to-Night gradient; white crack web from one corner |
| `crayon_drawing` | 64x48 | `note_03`, single | Paper ground. Wobbly 2 px crayon strokes: brown bed lower left with a small round head on the pillow; at the foot of the bed a black figure as tall as the page, arms to its knees, blank Bone oval for a head; two yellow lamp outlines, each buried under heavy black zigzag scribble |
| `paper_note` | 32x32 | Note in the world, single | Paper; fold cross; 5 rows of broken dark scribble; stained corner |
| `piggy_bank` | 32x32 | Pig glaze, single | Pink #C98A8A (the one exception to rule 4: it must stand out), darker spots, a blue painted flower, dot eye, coin slot |
| `furnace_grate` | 32x32 | Fire door grate, single, unshaded | Soot with 5 vertical slits: Furnace edges, #FFD27A cores |
| `light_switch` | 16x16 | Switch plate, single | Yellowed Enamel plate, 2 screw dots |
| `window_glass` | 32x32 RGBA | Filthy pane | Grey-brown streaks, alpha 40-70 % |
| `backdrop_yard` | 64x48 | Back yard at night, single | Vertical gradient Night to Night light; black dead-tree and fence shapes |
| `backdrop_road` | 128x64 | The road outside, single | Sky Night light rising to #2A3648 at the horizon; black tree line; a wet road with a pale streak; a bent mailbox |
| `rain_streak` | 16x64 RGBA | Rain | 5 thin pale lines, alpha 35 % |
| `decal_atlas` | 128x64 RGBA, 4x2 cells of 32 | Water ring, drip streaks, mould bloom, crack web, door scrape arc, three-line claw scratch, dark seep, salt bloom | Each a soft dark (or pale) shape with a hard dithered alpha edge |
| `cobweb` | 32x32 RGBA | Corner web | Pale grey lines fanning from one corner, alpha 50 % |
| `debris_glass`, `debris_plaster`, `debris_splinters` | 64x64 RGBA each | The three debris patches | Glass: pale blue-white shards with dark outlines. Plaster: Plaster-coloured chunks and dust. Splinters: Pale board slivers. Ragged alpha edge so the patch has an irregular outline |
| `pickup_atlas` | 32x32, 2x2 atlas | Battery (black + Accent orange), brass, dark iron, cardboard | Flat colours with one highlight row |
| `stalker_skin` | 32x32 | Its hide | Stalker skin with faint lighter vertical streaks (wet), rib lines hinted on one half |
| `stalker_face` | 32x32 | Its face, single | Bone, smooth, slightly darker toward the edge; a hair-thin vertical seam; nothing else |
| `viewmodel_atlas` | 64x32, 4 cells of 16x32 | Sleeve cloth, knit glove, gunmetal, torch body | Dark canvas; fingerless grey glove; blue-black steel with worn edges; yellow with two black bands |
| `muzzle_flash` | 32x32 RGBA | Flash | 6-point irregular star, white core to Furnace orange tips |
| `flashlight_cookie` | 64x64 greyscale | Beam pattern | White disc to 45 % radius, a slightly brighter thin ring at 50 %, then falling to 30 % grey at the rim; two faint darker blotches (dirty lens) |

UI textures are listed in B6.

### B1.3 Material rules

| Rule | Value |
|---|---|
| One shader | Every world, prop, character and viewmodel surface uses the same retro surface shader (B2). A material = texture + tint + flags. Target: about 55 materials in the whole game |
| Lighting model | Diffuse only. Specular 0, roughness 1, metallic 0, no normal/roughness/AO maps, no reflections |
| Texel density | Architecture 32 px per metre (a 64 px tile covers 2 m). Props 32-64 px/m. Viewmodels about 128 px/m |
| Architecture UVs | Taken from world position (0.5 UV per metre along the surface, picked by the face's dominant axis) so any wall, floor or ceiling box tiles correctly with one shared material and no per-mesh UV work |
| Prop UVs | Stretch a single texture or atlas cell over each box face; visible stretching is in style |
| Transparency | Alpha-scissor (hard edge) for decals, cobwebs, curtains, debris. Blended alpha only for window glass, rain, muzzle flash and falling specks |
| Unshaded | Night gaps, backdrops, furnace grate, lit bulb meshes, light strip, muzzle flash |
| Tints | Variation comes from tinting a shared texture (as listed in the room tables), not from new textures |
| Budgets | Whole level under 25 000 triangles; under 12 000 in any view. Stalker under 450. Viewmodels under 350 together. Merge each room's static architecture into few meshes |

Finishes per room:

| Room | Walls | Floor | Ceiling |
|---|---|---|---|
| `utility_room` | `wall_plaster` tint #C8D0C0 | `floor_tile` tint x0.8 | `ceiling_plaster` |
| `kitchen` | `wall_plaster`; `wall_tile` from y 0.9 to 1.5 behind the counter | `floor_tile` | `ceiling_plaster` |
| `living_room` | `wall_wallpaper_a` | `floor_wood` + `rug_pattern` | `ceiling_plaster` |
| `foyer` | `wall_wallpaper_a` | `floor_wood` | `ceiling_plaster` (+ `ceiling_lath` hole) |
| `hallway` | `wall_wallpaper_a` tint x0.9 | `floor_wood` | `ceiling_plaster` |
| `bathroom` | `wall_tile` to y 1.4, `wall_plaster` above | `floor_tile` tint #A8B4B4 | `ceiling_plaster` tint x0.8 |
| `child_bedroom` | `wall_wallpaper_b` | `floor_carpet` tint #5A6470 | `ceiling_plaster` |
| `master_bedroom` | `wall_wallpaper_b` tint #C8B8A0 | `floor_wood` + `rug_pattern` x0.7 | `ceiling_plaster` |
| `study` | `wall_wood_panel` to y 1.0, `wall_plaster` tint x0.7 above | `floor_wood` tint x0.8 | `ceiling_plaster` tint x0.8 |
| `cellar_stairs` | `wall_plaster` above y 0, `wall_brick` below | `stairs_wood` treads, `trim_wood` risers | `ceiling_plaster` |
| `cellar` | `wall_brick` | `floor_concrete` | `ceiling_joists` |
| porch | - | `floor_wood` tint #8A9098 | `trim_wood` |

All ground-floor rooms: `trim_wood` skirting board 0.12 high x 0.02 proud, and 0.08 door/opening trim.

### B1.4 How grime and decay are shown

| Method | Use |
|---|---|
| In the textures | Stains, cracks, mould and chipped paint are painted into every texture (recipes above). Nothing is clean |
| Wall grime gradient | The shader darkens wall materials toward the floor and the ceiling: up to 35 % darker in the bottom 0.4 m and the top 0.3 m (by world height within the storey). Sells damp for free |
| Decal quads | Flat alpha-scissor quads from `decal_atlas`, floated 3 mm off the surface: water rings on ceilings, drip streaks under windows, mould in corners, scrape arcs under doors, claw scratches (nest, kitchen after S2), seep under `door_cellar`. 4-8 per room |
| Geometry that has failed | Doors hung out of true; pictures crooked or fallen; wallpaper strips curling away; a cupboard door on one hinge; ceiling holes showing lath (foyer); ceiling bulge (living room); toppled chairs; a leaning bookcase |
| Things nailed shut | Every window and the two outer doors carry raw pale boards: the newest, palest wood in the house, so they read as recent and deliberate |
| Cobwebs | `cobweb` quads in upper corners, on the chandelier, on the cellar flue. 2-3 per room |
| Absence | Pale rectangles where pictures and the long gun hung; a missing sofa cushion; dead bulbs; empty drawers |
| Not used | Blood, gore, corpses, writing on walls other than the child's crayon |

## B2. Retro rendering

### B2.1 What a frame goes through

| Step | What happens |
|---|---|
| 1. Low-resolution 3D | The 3D world is drawn into a viewport **360 pixels high**; width follows the screen shape (640 at 16:9, about 780 on an iPhone, 480 on an iPad). At the 1920 x 1080 reference that is exactly one third size (a SubViewportContainer with `stretch_shrink` 3 does it). No MSAA, FXAA, TAA, glow, SSAO, SSR, volumetric fog or depth of field |
| 2. Surface shader | Vertex snapping, nearest-neighbour textures, diffuse-only lighting, wall grime gradient, fog |
| 3. Colour pass | Still at 360 rows: reduce to 15-bit colour with an ordered dither |
| 4. Upscale | Nearest-neighbour to the screen. Hard square pixels, never blurred |
| 5. HUD | Drawn on top at full screen resolution, not dithered, not snapped (B6) |

### B2.2 Values

Expose every row marked * as an `@export` on one easy-to-find node/resource so the owner can tune on the phone.

| Setting | Value |
|---|---|
| Internal resolution * | 360 rows (range 240-540) |
| Vertex snapping * | Screen positions snap to a grid of **180 rows** (= 2 internal pixels; same pixel size horizontally). Range 120 (violent) - 360 (subtle). Viewmodels (hands, pistol, torch) snap at 360 rows so they do not swim |
| Affine texture warp * | 0.0 (off). Big wall quads tear badly with it. May be raised to at most 0.25 for flavour |
| Texture filtering | Nearest. Repeat on. No mipmaps, no anisotropy. PNGs imported lossless with "detect 3D" off, so the editor never converts them to compressed/mipmapped |
| Colour depth * | 5 bits per channel (32 levels) |
| Dither * | 4x4 Bayer ordered dither, strength exactly one colour step, fixed pattern locked to internal pixels (not animated). Can be switched off |
| Tonemap | Linear, exposure 1.0 |
| Camera | Vertical FOV 68 degrees, near 0.05 m, far 30 m |
| Background / clear colour | #050608 |
| Fog mode | Exponential (`FOG_MODE_EXPONENTIAL`) |
| Fog density * | 0.045. A lit surface keeps about 80 % at 5 m, 58 % at 12 m, 40 % at 20 m |
| Fog colour | #050608, fog light energy 1.0, sun scatter 0, sky affect 1.0, aerial perspective 0 |
| Ambient light * | Source: flat colour #1A2230, energy **0.10**, no sky contribution, no reflected light |
| Shadows | Only the flashlight casts shadows. Hard-edged (lowest filter quality), positional shadow atlas 1024. Room bulbs, furnace, glow, muzzle flash: no shadows |
| Lights per room | At most 2 non-shadow lights reach any one mesh in normal play (its room bulb + the player glow), plus the torch |
| Frame rate | Target 60 fps on an iPhone, never below 30 |
| Brightness option | Slider 0.5x-2.0x (default 1.0) multiplies ambient energy and player-glow energy only. It never changes the torch, bulbs or fog |

### B2.3 Room light layers (stops unshadowed bulbs shining through walls)

| Render layer | Holds |
|---|---|
| 1 `dynamic` | Stalker, doors, drawers, cabinets, pickups, notes, hiding-spot doors, debris that appears, freed boards, particles |
| 2-12 | One per room in this order: `utility_room`, `kitchen`, `living_room`, `foyer`, `hallway`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar_stairs`, `cellar` |
| 13 | Porch and backdrops |
| 14 | Viewmodels (hands, torch, pistol; lighting rules in B5) |

| Rule | Value |
|---|---|
| Room meshes | Floor, ceiling, props and fixtures of a room are on that room's layer only. A wall shared by two rooms is on both rooms' layers (its far face points away from the other room's bulb, so it stays dark) |
| Room bulbs, furnace glow, stair slit | Light mask = own room layer + layer 1 |
| Flashlight, player glow, muzzle flash | Light mask = all layers |
| Consequence | A lit room is seen through its doorway as a bright box, but throws no light onto the next room's floor. That matches the brief's rule that "in a lit room" is decided per room. The one place spill matters is handled by hand: the light strip under `door_child_bedroom` (A2) |
| P2 nicety | For each cased opening and open door of a lit room, a soft warm trapezoid decal (unshaded Tungsten at 12 %) on the neighbouring floor, 1.2 m long |

### B2.4 How dark is dark

| Item | Value |
|---|---|
| Player glow * | An OmniLight on the camera: colour #5A6A82, energy 0.12, range 3.2 m, attenuation 1.5, no shadow, no specular. Always on (halved inside hiding spots). It is "your eyes adjusting" and is what guarantees the brief's darkness floor |
| Unlit rooms | Ambient + player glow only |
| Cellar | Same, plus furnace glow and stair slit. The torch is dead there (S5) |

Acceptance tests at default brightness (phone at about half screen brightness, dim room):

| Test | Must be true |
|---|---|
| T1 Upstairs, torch off, unlit room | Door frames and furniture are readable as dark-grey shapes out to 2.5 m; a plaster wall 1 m away is no brighter than about #14171C; at 4 m and beyond the screen is black |
| T2 Cellar | The furnace grate is visible from every point with line of sight to it, and its orange edge-light on walls or ceiling from everywhere else; the stair slot is visible from the whole east half; a figure within 3 m is a readable silhouette |
| T3 Torch on | The hot spot on plaster at 3 m is cream-white, not clipped to pure white; a door at 12 m is clearly lit; at 18 m nothing shows |
| T4 Lit room from a dark room | Reads as a bright warm rectangle; gives no help seeing your own dark room |
| T5 The stalker, torch off | At 3 m: a shape darker than the dark with a faintly pale head. At 5 m: invisible unless it stands against a lit doorway or the furnace |
| Tuning order | Ambient energy, then player glow, then torch energy, then fog density. Change one at a time |

### B2.5 Flashlight

| Item | Value |
|---|---|
| Light | One SpotLight3D carried on the torch model, at the torch lens: 0.10 m left, 0.11 m below and 0.22 m in front of the camera (B5.2), toed in 1.5 degrees so the spot sits on the screen centre at 4 m |
| Cone | `spot_angle` 24 degrees (that is the half angle: the full cone is 48) |
| Edge falloff | `spot_angle_attenuation` 0.7 |
| Range | `spot_range` 16 m, distance attenuation 1.0. With the fog this gives the brief's 12 m of useful reach |
| Colour / energy * | #FFF1D0, energy 3.0 (tune with T3) |
| Shadows | On; bias 0.05; hard edges. Because the light sits left of the eye, shadows lean right behind objects - keep that |
| Beam pattern (P1) | `flashlight_cookie` as the light projector. If it costs frames or misrenders on the phone, drop it and set `spot_angle_attenuation` to 1.2 |
| Lag and bob | The light direction trails the camera with a 0.07 s smooth lag; each footstep kicks it 0.4 degrees (1.2 when sprinting) |
| Lens | A small unshaded disc on the torch model, Torch colour when lit, dark when off |

| State | Look |
|---|---|
| Normal | 100 % |
| Low battery (< 20 %) | 55 % energy, colour #FFD9A0, cuts out for 0.1-0.3 s every 2-5 s |
| Stalker within 7 m | Energy jumps at random between 45 % and 95 % (about 70 % on average) in steps lasting 0.03-0.12 s; cone angle twitches +/-1 degree. Unmistakably different from the low-battery stutter, which is slow and regular |
| Dying (battery empty, or entering the `dark_zone`) | 0.6 s gutter in hard steps: 100, 60, 15, 40, 10, 0 %; colour slides to #FF9A4A |
| Button pressed in the `dark_zone` | 0.15 s at 12 %, colour #FF9A4A, then nothing |
| Battery swap | Off for 2.0 s; comes back at 110 % for 0.1 s, then 100 % |
| Leaving the `dark_zone` | Snaps on at 100 % with one 0.05 s dip (the "flare back" in the brief's pacing) |

## B3. The stalker

### B3.1 Idea and silhouette

A starved, stretched human shape, 2.0 m tall, the colour of wet soot, with a smooth **bone-pale oval where a
face should be**: no eyes, nose or mouth, only a hair-thin vertical seam. The pale head is the single thing
the player's eye catches: in torchlight it is a floating egg above a body that almost is not there.
Silhouette, top to bottom: head pushed forward and down on a thin neck; wide bony coat-hanger shoulders; a
waist a hand could close round; arms hanging in front of the body with fingertips below the knees; long
narrow feet. It normally stands hunched (about 1.85 m); it rises to its full 2.0 m only when it listens.

### B3.2 Build (no skeleton: nested pivot nodes carrying primitive meshes)

Origin at the floor between the feet. +Z of the model is its front. Sizes are width x height x depth.
Limbs are 5- or 6-sided cylinders (1 ring); the head is an 8 x 5 sphere, scaled. About 420 triangles.

| Pivot (parent) | Pivot height / offset | Mesh on it | Size | Texture |
|---|---|---|---|---|
| `Hips` (root) | y 0.95 | Pelvis box | 0.24 x 0.14 x 0.14 | `stalker_skin` |
| `Spine` (Hips) | y 1.02 | Abdomen: tapered cylinder | radius 0.10 bottom, 0.085 top, h 0.26; depth scaled x0.7 | `stalker_skin` |
| `Chest` (Spine) | y 1.28 | Ribcage: tapered cylinder, wide end UP | radius 0.11 bottom, 0.20 top, h 0.30; depth scaled x0.5. Rest pose pitched 12 degrees forward | `stalker_skin` (rib half) |
| `Neck` (Chest) | y 1.58, 0.03 forward | Cylinder | radius 0.04, h 0.16, pitched 25 degrees forward | `stalker_skin` |
| `Head` (Neck) | y 1.72, 0.08 forward | Ovoid | 0.17 x 0.28 x 0.21 | Front half `stalker_face`, back half `stalker_skin` |
| `Seam` (Head) | Front of the face, lower two thirds | Black box | 0.004 x 0.16 x 0.02; its width animates up to 0.05 | Ink, unshaded |
| `ShoulderL/R` (Chest) | y 1.54, x +/-0.21 | Upper arm | radius 0.035 to 0.03, length 0.44 | `stalker_skin` |
| `ElbowL/R` | end of upper arm | Forearm | radius 0.03 to 0.022, length 0.44 | `stalker_skin` |
| `WristL/R` | end of forearm | Palm box + 3 fingers + thumb | Palm 0.07 x 0.09 x 0.025; each finger two boxes 0.014 x 0.075 x 0.014 end to end (0.15 long); thumb 0.08 | `stalker_skin` tint x1.6 |
| `HipL/R` (Hips) | y 0.93, x +/-0.09 | Thigh | radius 0.05 to 0.04, length 0.45 | `stalker_skin` |
| `KneeL/R` | y 0.48 | Shin | radius 0.04 to 0.03, length 0.42 | `stalker_skin` tint x1.8 |
| `AnkleL/R` | y 0.06 | Foot box | 0.08 x 0.05 x 0.26, heel 0.06 behind the ankle | `stalker_skin` tint x1.8 |

Hanging straight, the fingertips are at y 0.42 (knees are at 0.48). Shins, feet and hands are tinted
paler on purpose: they are what the player sees from under a bed (feet, shins and twitching fingertips all
sit below the 0.5 m sight line) and they must read in near darkness. It is lit like any other object and
casts a shadow in the torch beam. It never glows.

### B3.3 How it moves

| Rule | Value |
|---|---|
| Pose rate | Limb poses are keyed at **10 poses per second with stepped (no) interpolation**: stop-motion jerk. The body's travel across the floor stays smooth. This mismatch is the creature's signature |
| Head | Not part of the limb animation: it snaps to a new direction every 0.4-1.2 s (limits per state below). The one exception is `inspect_bend`, where the head moves slowly and smoothly - the only smooth thing it ever does |
| Arms | While walking the arms do NOT swing. They hang, and only the fingers flex. Arms move only with intent (reaching, dragging, grabbing) |
| Feet and sound | One footstep per foot plant. Stride per step: 0.75 m `walk`, 0.9 m `walk_alert`, 0.6 m `prowl`, 1.4 m `run` and `flee`. Animation playback speed follows actual speed so feet do not slide |
| Doorways | Passing any door opening it dips its head 0.15 m and turns its face to the room it is entering (P1) |

Animation set (names are for the animation player; the Technical Director may rename):

| Name | Loop | Length (s) | Pose |
|---|---|---|---|
| `sleep_curl` | yes | 4.0 | Curled on its side in the nest, ribs rising and falling. (`dormant`; unseen) |
| `breakout_stand` | no | 1.0 | Hunched in the doorway, unfolds to full height, head snaps toward the bank |
| `walk` | yes | 1.0 (2 steps) | Hunched 12 degrees, knees soft, arms hanging, head scanning +/-40 degrees |
| `listen` | no | 2.0 | Freezes mid-step, rises to 2.0 m, head tilts 20 degrees to one side then snaps to face the noise, fingers spread |
| `walk_alert` | yes | 0.8 (2 steps) | Torso pitched 15 degrees, head locked on its target, forearms lifted 20 degrees |
| `prowl` | yes | 1.2 (2 steps) | Hunched 30 degrees, knees bent (head at 1.7 m), one arm held out sideways with fingertips dragging along the nearest wall or furniture, head sweeping +/-70 degrees |
| `inspect_bend` | no | 0.6 in, hold, 0.5 out | Bends at the waist until the face is at y 1.55, 0.35 m from the slats; one palm flat on the door; head tilts slowly left and right |
| `inspect_stand` | yes | 1.5 | Stands at the bedside, shifts weight from foot to foot, toes turned toward the bed, fingertips twitching at knee height |
| `shove_door` | no | 1.0 | Wind-up 0.3, forearm hits at 0.5 (door flies open here), recover |
| `run` | yes | 0.66 (2 steps) | Pitched 35 degrees, both arms straight out in front with fingers splayed, head fixed on the player, seam open 3 cm |
| `attack_grab` | no | 0.6 | Hands shoot forward to frame the camera; at 0.5 s the face is 0.3 m from the lens and the seam is open 5 cm |
| `tear_open` | no | 1.0 | Closet/locker: hand on the door at 0.4, door ripped to 100 degrees by 0.55, face fills the opening at 0.8. Bed: it drops to all fours and its face comes down to floor level at 0.8 |
| `stagger` | no | 2.5 | Reels back two steps, spine arched back 40 degrees, both hands clawing at its own face, head whipping side to side every pose; ends in a crouch |
| `flee` | yes | 0.66 (2 steps) | Runs low (head at 1.4 m), one hand slapping the floor every second step, face turned away |
| `cower` | yes | 2.0 | At a retreat point: crouched facing the corner, rocking, hands over its head |
| `nest_paw` | yes | 1.5 | Crouched at the nest, raking through the heap with both hands |

### B3.4 What the player sees, state by state

| State | Seen |
|---|---|
| `dormant` | Nothing. The padlock moves; dust falls |
| `breakout` | Nothing directly (the player is at the far end of the house). If the player has run back to look: `light_kitchen` bursts 0.5 s before it appears, so it is a tall black cut-out in the cellar doorway |
| `patrol` | An unhurried, hunched walker whose arms do not swing; the pale head ticking from side to side. At each pause it stands still and the head keeps ticking |
| `listen` | It stops dead and grows: straightens to full height, head cocked. If the player can see this, they made the noise |
| `investigate` | Leaning into its walk, head no longer scanning but fixed on one point, forearms raised |
| `search` | Low and bent, one long arm trailing along the wall, head sweeping wide. Bends to closet slats; stands at bedsides |
| `inspect` | From a closet/locker: the slats go dark, then the pale face slides into view between them, 0.35 m away, tilting slowly. From under a bed: two long pale feet stop beside the bed and turn their toes toward it; fingertips hang into view |
| `chase` | The face opens: a black vertical slit down the pale oval. Arms straight out, coming fast, shadow leaping on the walls in the torch beam |
| `attack` | Hands either side of the screen, then the face and the open seam fill the view. Cut to black |
| `stagger` | Thrown back, clawing at its face, head a blur. Lit hard for one frame by the muzzle flash |
| `retreat` | Running away low, nearly on all fours. At the retreat point: a hunched shape rocking in a corner with its back to the room |

## B4. World effects

All particles are tiny unshaded square quads (2-3 internal pixels), no textures, no soft blending.

| Effect | Where / when | Look |
|---|---|---|
| Bulb burst specks | Fixture, on `burst` | 6 white specks fall 0.5 s |
| Splinter burst | `door_cellar`, S2 t 5.5 | 12 Pale-board specks thrown west, 0.4 s |
| Ceiling dust | S1 at the cellar door head; V1 in the cellar | 4-6 Plaster specks drifting down 0.8 s |
| Bank shards | `piggy_bank` smash | 8 pink specks burst outward 0.3 s, then the 6 static shard triangles remain |
| Board dust | Each freed board in S7 | 8 Pale-board specks and a 0.2 s puff at both nail ends |
| Dust in the beam (P2) | In the torch cone within 3 m of the camera | 12 slow specks at 25 % alpha |
| Rain | Porch (A3), window glass streaks | `rain_streak` quads |
| Head bob | Camera | Vertical 0.02 m per walk step, 0.04 sprint, 0.012 crouch; none while idle |
| Screen shake | S2 blows (0.4 degree roll, 0.15 s each, felt anywhere in the house), gunshot (brief's 3 degree recoil), door slammed open by the stalker within 6 m (0.3 degree, 0.1 s) | Small, sharp, never continuous |
| Death camera | Brief 5.5 | Camera is turned to its face in 0.3 s; at 0.9 s hard cut to #000000 (true black, not Ink) |

## B5. Viewmodels: hands, flashlight, pistol, muzzle flash

Positions are camera-relative, written as (right, up, forward) in metres; negative right = left, negative
up = down. Everything is built at about 0.6 real size and held close: **no part may be more than 0.30 m
from the camera**, so nothing pokes through a wall the player is pressed against. All parts use
`viewmodel_atlas`, are on render layer 14, and get a minimum brightness of 6 % of their texture colour so
they never vanish completely. They are hidden while hiding, reading, dead, and on the title screen.

### B5.1 Pistol and right hand (shown only while `pistol_drawn`)

A plain, boxy 1970s service automatic. About 110 triangles with the hand.

| Part | Shape | Size (length x height x thickness) |
|---|---|---|
| Slide | Box | 0.115 x 0.018 x 0.018 |
| Frame | Box under the slide | 0.100 x 0.012 x 0.016 |
| Grip | Box raked back 15 degrees | 0.028 x 0.060 x 0.016 |
| Trigger guard | Three thin boxes forming a loop | 0.030 x 0.022, 0.003 thick |
| Muzzle | 6-sided cylinder stub | radius 0.005, protrudes 0.004 |
| Sights | Front nub; rear pair of nubs with a notch | 0.003 cubes |
| Hammer | Small wedge at the back of the slide | 0.006 |
| Right hand | Fist box round the grip + index-finger box along the frame + thumb box | Fist 0.045 x 0.05 x 0.04 |
| Sleeve | Tapered box running down and right out of frame | 0.05 x 0.05 x 0.16 |

| Item | Value |
|---|---|
| Rest pose | Muzzle at (0.07, -0.10, 0.24), pointing forward, toed in 3 degrees, rolled 4 degrees inward. On screen: lower centre-right, about 62 % across and 80 % down. The gun does not cover the screen centre: aiming is by the HUD cross |
| Draw (0.4 s) | Rises from 0.12 below the rest pose, pitched 40 degrees down, to rest |
| Holster (0.3 s) | The reverse |
| Fire | Slide snaps back 0.012 for 0.06 s; the whole gun kicks up 6 degrees and back 0.015 and settles in 0.3 s (with the brief's 3 degree camera recoil). One brass speck (Accent brass, 2 px) arcs out to the right for 0.3 s |
| Dry fire | A 1 degree dip and return in 0.1 s. Hammer nub drops |
| Empty | Slide stays locked back 0.012 until reloaded |
| Reload (2.2 s) | Gun drops out of the bottom of the frame by 0.3 s, comes back at 1.9 s, slide snaps forward at 2.0 s, settled by 2.2 s. The torch hand does not move, so the light stays steady |
| Sprint | Gun drops 0.03 and tilts 15 degrees outward (cannot fire) |

### B5.2 Flashlight and left hand (shown whenever playing and not hiding)

| Part | Shape | Size |
|---|---|---|
| Torch body | 8-sided cylinder, yellow with two black bands | radius 0.016, length 0.11 |
| Torch head | 8-sided cylinder, black | radius 0.024, length 0.04 |
| Lens | Flat disc, unshaded Torch colour when on, #2A2A28 when off | radius 0.021 |
| Switch | Small box on top of the body | 0.008 |
| Left hand | Fist box round the body, thumb box on the switch (fingerless knit glove, pale fingertips) | Fist 0.05 x 0.045 x 0.06 |
| Sleeve | Tapered box running down and left out of frame | 0.05 x 0.05 x 0.16 |

| Item | Value |
|---|---|
| Rest pose | Lens at (-0.10, -0.11, 0.22), pointing forward, toed in 1.5 degrees. On screen: about 31 % across, 87 % down. The SpotLight of B2.5 sits at the lens |
| Click | Thumb presses, torch dips 0.005 for 0.08 s |
| Battery swap (2.0 s) | Hand drops out of frame by 0.2 s, returns at 1.8 s |
| Sprint | Drops 0.03, tilts 15 degrees outward; the beam swings with it |
| Hand fill light | While the torch is on: a tiny OmniLight at the lens, layer 14 only, Torch colour, energy 0.4, range 0.5 m, so the hand and the pistol get a warm rim |

Both hands: trail camera rotation by 0.05 s (max offset 0.01 m), bob with footsteps (0.006 m walk, 0.012
sprint), and drift 0.002 m at 0.25 Hz as breathing. Viewmodel motion is smooth (no stepped posing: that is
reserved for the stalker).

### B5.3 Muzzle flash and bullet effects

| Item | Value |
|---|---|
| Flash sprite | Three quads at the muzzle: two crossed along the barrel (0.09 x 0.09) and one facing the camera (0.12 x 0.12), texture `muzzle_flash`, additive, unshaded, random roll every shot, visible 0.05 s |
| Flash light | OmniLight 0.3 m in front of the camera: colour #FFD9A0, energy 6.0, range 8 m, no shadow, all layers, on for 0.08 s (brief 5.4). In the cellar it is the only strong light there will ever be: for those 0.08 s the whole room and the stalker are seen |
| Dazzle (P2) | After each shot ambient and player glow drop to 50 % for 0.4 s and recover over 0.6 s |
| Impact on the house | 4 Plaster specks and a 0.05 m Soot dot decal at the hit point (P1) |
| Impact on the stalker | 6 Ink specks. No blood |
| Smoke | None |

## B6. UI

Element positions, sizes and behaviour are the brief's (9.1, 9.2, 9.4). This section is how they look.
All pixel values are for the 1920 x 1080 reference. The UI scales with screen height; the left cluster is
anchored to the left safe edge, the right cluster to the right safe edge (so on a wider phone a button's x
is kept as its distance from the nearer side edge), centred items to the centre.

### B6.1 Style

| Rule | Value |
|---|---|
| Colour | One colour, UI white #E8E4D8, on nothing: no panels, boxes or bars during play. Accent red #A32A22 only for "about to fail" (battery under 20 %, breath under 2 s, winded, empty magazine, house-wide noise ring) |
| Line | 3 px outlines, round shapes, flat pictogram icons. No gradients, bevels, drop shadows or glows |
| Opacity | Idle 35 %; active toggle 80 %; pressed 90 % with a 15 % fill and scale 0.94; unavailable 15 %. Appear/disappear with a 0.15 s fade |
| Font | Godot's built-in font, set once in a shared Theme (no font files to import; opens cleanly in Xogot). Headings and buttons in CAPITALS with extra letter spacing; lines and notes in sentence case |
| In-game text | UI white with a 4 px Ink outline at 60 % so it survives over a lit wall; 0.3 s fades |
| Rings, arcs, dots | Drawn by code (no textures), so they stay crisp at any size |
| Icons | 64 x 64 one-colour PNGs (white on transparent, 4 px strokes), drawn by the texture script from lines, arcs and polygons, shown with nearest filtering |

Text sizes: title 132; "YOU GOT OUT." 96; death line and PAUSED 64; buttons 40; note body 36; ammo 34;
chapter and sub-lines 34; objective, thought, battery count 30; prompts and tutorial 28; small print 24.

### B6.2 HUD elements

| Element | Look |
|---|---|
| Centre dot | Filled 6 px disc at 60 %. Targeting an interactable: becomes a 22 px ring, 3 px line, 80 %. Pistol drawn: a cross of four 10 px arms, 2 px thick, with a 6 px gap in the middle |
| Interaction prompt | Centred at y 630, 28 px. The verb only ("Open / hold: quietly") |
| Hold progress ring | 64 px ring round the centre dot, 5 px line: a 20 % track, filled clockwise from 12 o'clock at 90 % |
| Noise ring | A 3 px ring that grows from 30 px to (30 + 330 x loudness) px across in 0.4 s while fading from 50 % to 0. So a crouch step is a twitch, a slammed door fills a third of the height. Loudness >= 0.85 (house-wide): Accent red, double line |
| Battery | Icon 88 x 40 at (96, 72): outline cell with a terminal nub and 4 segments, one per 25 %. Under 20 %: the last segment turns Accent red and blinks at 2 Hz. Spares: "x 2" in 30 px to its right |
| Carried key items | 48 px icons in a row from (96, 132), 12 px apart, 70 %: `key_study`, `key_front_door`, `crowbar`. Each pops in at scale 1.3 and settles in 0.2 s |
| Ammo | "2 / 2" (magazine / reserve), 34 px, centred at (1430, 756) above FIRE. Magazine number Accent red at 0 |
| Stamina | Arc of radius 72 round SPRINT, 4 px, 60 %, emptying anticlockwise. Winded: Accent red, blinking 2 Hz |
| Breath | Ring of radius 112 round HOLD BREATH, 6 px. Under 2 s left: Accent red, pulsing 4 Hz |
| Objective line | Top centre, y 72, 30 px |
| Thought line | Bottom centre, y 900, 30 px, 85 % |
| Tutorial prompt | Bottom centre, y 968, 28 px, on a rounded Ink pill at 50 % (the only backed text in play). The thought line sits above it, which is how the brief's "above the prompt" is read |
| Vignette | `ui_vignette` over the 3D view at 25 % in play, 70 % while hiding, 85 % and beating with the heart (scale 1.00-1.03) while holding breath |

### B6.3 Touch controls

| Control | Look |
|---|---|
| Move stick | Base: ring of radius 120, 3 px, 25 %. Knob: filled disc of radius 56 at 30 %. Appears under the thumb, fades out 0.15 s after release |
| Look zone | Nothing drawn |
| Round buttons | Ring at the brief's size (3 px, idle 35 %) with an icon at half the button's diameter |
| INTERACT | Icon follows the target: open hand (default, pickups, switches, smash, pry, unlock), door (doors, drawers, cabinets), page (notes, inspect), figure-behind-bars (hiding spots) |
| FIRE | Bullet icon. Ring turns Accent red for 0.1 s on a dry fire |
| RELOAD | Circular arrow |
| CROUCH | Crouched figure; 80 % while crouched |
| SPRINT | Double chevron; 80 % while sprinting; stamina arc round it |
| FLASHLIGHT | Torch with three rays; 80 % while on; during the 0.5 s swap hold a thin arc fills round it |
| PISTOL | Pistol side view; 80 % while drawn |
| PAUSE | Two bars, 25 % |
| PEEK (hiding) | Eye icon, 200 px ring |
| HOLD BREATH (hiding) | Lungs icon, 200 px ring with the breath ring outside it. During the S3 lesson it pulses in scale 1.0-1.08 at 1.5 Hz |
| EXIT (hiding) | Arrow leaving a bracket |

### B6.4 Screens

| Screen | Layout |
|---|---|
| Title | Live 3D behind (title camera, A3) under a 30 % Ink wash. "NOT A SOUND" centred at y 330, 132 px, letter spacing 28; every 9-14 s one letter drops to 30 % for 0.1 s, like a failing bulb. A 2 px rule 520 wide at y 420. "Chapter One: The Coyle House" at y 470, 34 px, 70 %. BEGIN at y 640 and OPTIONS at y 740: 40 px text, letter spacing 8, each in a 360 x 84 outline box (2 px, 35 %; 90 % when pressed). "Headphones strongly recommended" at y 1000, 26 px, 50 %, with a small headphones icon |
| Options | Ink panel at 85 %, 900 x 620, centred. Rows 90 px apart: label on the left, control on the right. Slider = 2 px line with a 28 px square handle; toggle = 28 px square, filled when on. BACK at the bottom |
| Pause | Frozen frame under 70 % Ink. "PAUSED" at y 250, 64 px. Current objective at y 340, 30 px, 80 %. RESUME, RESTART, OPTIONS, QUIT TO TITLE stacked from y 470, 100 px apart, same button style as the title. RESTART and QUIT change to "SURE?" and need a second tap within 3 s |
| Death | True black #000000. The death line at y 470, 64 px, fading in over 1.0 s after the brief's 2 s of black. "You lasted 6:42" at y 560, 30 px, 60 %. After 1.5 s: TRY AGAIN at (760, 760) and TITLE at (1160, 760). No red, no skull, no blood |
| Escape | True black with a faint 2D rain overlay (`rain_streak`, 15 %). "YOU GOT OUT." at y 430, 96 px, letter spacing 16. Run time at y 540, 34 px. At 4 s (with the door creak) "You left the door open." fades in over 2 s at y 640, 34 px, 70 %. At 6 s: PLAY AGAIN at (760, 820) and TITLE at (1160, 820) |
| Transitions | 0.5 s fade through black between screens. The death cut is instant |

### B6.5 Note overlay (game state `reading`)

| Item | Value |
|---|---|
| Backdrop | The paused frame under 60 % Ink |
| Paper | 1000 x 760 panel, centred, rotated -1.5 degrees, `ui_paper` nine-patch: Paper colour, darker ragged edge, a fold cross, a brown stain in one corner. Slides up 40 px and fades in over 0.2 s |
| Text | 36 px, colour #1A1612, left aligned, 80 px margins, line spacing 1.35. A trailing signature ("- A. Coyle") goes on its own line, right aligned |
| `note_03` | The `crayon_drawing` image shown at 640 x 480 (x10, nearest) on the paper, the caption under it in 30 px |
| Close hint | "tap to close", 24 px, UI white 50 %, at y 1010 |

### B6.6 Views from inside hiding spots

Full-screen overlays (320 x 180 textures stretched with nearest filtering) between the 3D view and the HUD.
The brief's look limits and timings apply; the overlays make the restricted view certain whatever the
geometry does.

| Kind | Normal | While peeking (0.3 s in, 0.2 s out) |
|---|---|---|
| closet | `ui_slats_closet`: Ink bars 14 rows high with 6-row clear gaps between (9 gaps), a 24 px solid frame at each side | The whole overlay slides aside until a clear vertical opening 28 % of the screen width shows on the latch side |
| locker | `ui_slats_locker`: solid Ink except three slits, each 200 x 8 px, centred, at rows 60, 80 and 100 | A clear vertical opening 22 % of the screen width on the latch side |
| under_bed | `ui_underbed`: the top 55 % solid Ink (underside of the bed, two faint board lines) with a ragged blanket fringe along its lower edge; the bottom 45 % clear | The mask lifts until it covers only the top 15 % |

### B6.7 UI textures

| Name | Size | Shows |
|---|---|---|
| `ui_icon_hand`, `_door`, `_page`, `_hide`, `_fire`, `_reload`, `_crouch`, `_sprint`, `_flashlight`, `_pistol`, `_pause`, `_peek`, `_breath`, `_exit`, `_headphones` | 64x64 each | Button pictograms as described in B6.3 |
| `ui_icon_key_study`, `ui_icon_key_front_door`, `ui_icon_crowbar` | 64x64 each | Key with a ribbon loop; key with a square tag; hooked bar |
| `ui_vignette` | 320x180 | Black, transparent in the middle, dithered (not smooth) falloff to 100 % at the corners |
| `ui_paper` | 96x96, nine-patch with 24 px borders | Note paper |
| `ui_slats_closet`, `ui_slats_locker`, `ui_underbed` | 320x180 each | B6.6 |

---

# PART C - HAND-OFFS

Audio anchors placed by this document (positions for looping room sounds; the Sound Director decides what
plays there): `anchor_rain_window` (-1.75, 0.0, 1.5), `anchor_water_heater` (-0.6, 0.5, 0.9), `anchor_fridge`
(0.4, 4.1, 0.9), `anchor_tap_kitchen` (1.8, 0.3, 1.0), `anchor_cellar_door` (5.0, 0.55, 1.0), `anchor_chimney`
(0.3, 7.2, 0.6), `anchor_front_door_wind` (7.95, 8.2, 1.2), `anchor_porch_rain` (7.95, 9.2, 2.4),
`anchor_tap_bathroom` (13.8, 5.8, 0.95), `anchor_pipes` (16.1, 6.0, 2.2), `anchor_shutter` (16.5, -0.7, 1.5),
`anchor_furnace` (3.4, 3.9, -1.9), `anchor_drip` (8.1, 1.7, -2.6). Each working light fixture is also an
anchor for its hum, flicker and burst. `hallway`, `child_bedroom` and `study` have no point sources.

Points for the Technical Director: (1) interactables, hazards, anchors, patrol points and lights should be
real nodes in the level scene at these coordinates so they can be nudged in Xogot; (2) the ids in this
document are exact; the extra helper names introduced here are `breakout_point`, `bank_point`,
`stair_top_point`, `stair_foot_point`, `nest_route_a`, the `creaky_*` / `debris_*` instance ids in A5.5 and the
`anchor_*` names; (3) a room's "ceiling light is on" test and the render-layer rule both key off the room
rectangles in A1.1; (4) open doors must not block the routes: parked positions in A2 are chosen so no open
leaf covers a switch, a hiding spot or another opening.
