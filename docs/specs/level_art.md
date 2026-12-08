# NOT A SOUND - Level and Art Direction (v1.1)

Author: Level/Art Director. Owns: floor plan, surfaces per room, props, lighting, the look, UI visuals.
Ids, mechanics and numbers come from `brief.md` (v1.1) and are not changed here. Where this document gives a
position for something the brief names, this document is the authority for the position only. How things
are built (scene files, node classes, shaders, the navigation bake, the texture tool) is `tech.md`'s; which
sound plays where is `sound.md`'s. Where this document names one of their mechanisms it says what the level
or the look needs from it; it does not redefine it.

Priority tags: **P0** required for the first playable, **P1** should have, **P2** cut first. Untagged = P0.
Every prop row in A4 and every effect row in B4 carries its tag. What changed since v1 is listed in Part D.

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
| Front and yaw | Every model and scene has its front on its local **-Z** (tech.md's convention). Yaw = `rotation_degrees.y`: 0 = front points north, +90 = west, 180 = south, -90 = east. "Faces east" in a table means yaw -90 |
| "Faces" | The direction the front of a prop points (the side the player uses) |
| Facing left/right | Always from the player standing in front of the prop, looking at it |
| Solid | Has a collider on the `world` layer: blocks player and stalker, sight tests and bullets, and is an obstacle for the navigation bake. The collider is a plain box (or cylinder) on the footprint given, **never lower than 0.35 m** (the bake steps over anything up to 0.3 m) |
| Deco | No collision, no interaction, not a navigation obstacle. Never an object underfoot: see the floor rule in A4 |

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
| `living_room` | 0.0..6.0 | 4.7..9.7 | 6.0 x 5.0 | 2.6 | Main surface (brief 3.1): the `carpet` rug at x 0.8..5.2, z 5.5..8.9. Round it a 0.8 m `wood` border |
| `foyer` | 6.2..9.7 | 4.7..8.2 | 3.5 x 3.5 | 2.6 | `wood` |
| `hallway` | 5.2..16.2 | 2.9..4.5 | 11.0 x 1.6 | 2.6 | `wood` |
| `bathroom` | 13.6..16.2 | 4.7..7.7 | 2.6 x 3.0 | 2.6 | `tile` |
| `child_bedroom` | 16.4..19.9 | 1.7..5.7 | 3.5 x 4.0 | 2.6 | `carpet` (wall to wall) |
| `master_bedroom` | 11.7..16.2 | -1.8..2.7 | 4.5 x 4.5 | 2.6 | Main surface `wood`, with a `carpet` rug at x 12.4..15.4, z 0.3..2.3 |
| `study` | 9.9..13.4 | 4.7..8.7 | 3.5 x 4.0 | 2.6 | `wood` |
| `cellar_stairs` (flight) | 5.2..9.2 | 0.0..1.1 | 4.0 x 1.1 | 2.6 (open shaft, see A1.4) | `stairs` |
| `cellar_stairs` (landing) | 9.2..10.3 | 0.0..1.1 | 1.1 x 1.1 | -0.4 | `concrete`, floor at y = -2.6 |
| `cellar` | 0.3..10.3 | 1.3..6.3 | 10.0 x 5.0 | -0.4 | `concrete`, floor at y = -2.6 (the nest is a `carpet` patch, A4) |
| hall closet niche (part of `hallway`) | 10.2..11.2 | 2.0..2.7 | 1.0 x 0.7 | 2.1 | Not walkable: filled by the solid body of `hide_hall_closet` |
| porch (outside, not a room id) | 6.2..9.7 | 8.4..9.9 | 3.5 x 1.5 | 2.4 | Looks like `wood` at y = -0.05. **Visual only**: no collision, no floor surface, not in the navigation (A3) |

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
                                   #treads 1 > 12     S #      stair flight: top (tread 1) at the west
               #####################################::::#      end, descending EAST; S = stair_foot_point
               #                   cccc         @@@     #      (9.75, 0.55) on the landing; :::: = opening
               #  north aisle >                 @@@     #      c = crates, @ = pressure tank
               #T        r                              #      T = tool wall + workbench, r = nest_route_a
               #            #################           #
               #     west   #               #  east     #
               #            #F   ISLAND     #     p     #      F = furnace (glow faces west), p = post
               #            #################           #
               #                                        #
               #    N          south aisle         KKKKK#      N = nest_point (1.3, 5.5), K = coal bin
               #        bb           nnn           KKKKK#      b = bulb crate, n = newspaper bundles
               ##########################################
```

### A1.4 The stairs (exact)

| Item | Value |
|---|---|
| Top | `door_cellar` in the kitchen's east wall. The kitchen `tile` floor runs through the 0.2 m door threshold (strip, A1.5); tread 1 starts at x = 5.2 |
| Treads | 12, numbered 1 (top) to 12 (bottom). Tread n occupies x = 5.2 + (n-1)/3 .. 5.2 + n/3, full width z 0.0..1.1, top surface at **y = -0.2 x n** |
| Risers | 13 x 0.2 m = 2.6 m total drop (the 13th is tread 12 down to the landing) |
| Creaky treads (`creaky_tread`) | Tread 3 (x 5.87..6.20, y -0.6), tread 6 (x 6.87..7.20, y -1.2), tread 10 (x 8.20..8.53, y -2.0). Visibly paler, split, sagging 2 cm at one end |
| Landing | x 9.2..10.3, z 0.0..1.1, y = -2.6. Opening into the cellar: the whole south side of the landing (x 9.2..10.3 in the wall z 1.1..1.3), 2.0 high, no door |
| Shaft | On the ground floor the stairwell is a closed box x 5.2..9.6, z 0.0..1.1 with its ceiling at y 2.6: the flight is open above all the way up (tall, narrow, black). The slab edge (y -0.4) starts at x = 9.6, so the stalker (2.0 m) has clearance on tread 12 |
| Under the flight | Solid. No walkable or visible space under the stairs |
| Side walls | Rough plaster above y = 0, brick below. A broken handrail on the north wall: bracket stubs only (P1 deco) |
| Collision | One smooth ramp (the `stairs` floor surface) from (x 5.2, y 0) down to (x 9.2, y -2.6), full width, under the visible treads, so neither body snags on risers. The visible treads have no collision |
| `stair_top_point` | (5.5, 0.55), on tread 1 (y -0.2), 0.3 m inside the doorway on the stairs side of `door_cellar` (the shaft is open above it; it stoops under the 2.05 m door head as it comes out). See A6.1 |
| `stair_foot_point` | (9.75, 0.55), the centre of the landing (y -2.6). See A6.1 |
| `dark_zone` volumes | Box A: x 5.87..10.3, z 0.0..1.1, y -2.6..2.6 (flight from tread 3 down, plus landing). Box B: the whole `cellar` rectangle, y -2.6..-0.4 |

### A1.5 Threshold strips and room volumes

The room rectangles leave a 0.2 m gap (the wall thickness) in every doorway. Each gap is floored by a
**threshold strip**: a floor piece exactly as wide as the opening and 0.2 m deep, its top flush with the
floors it joins (never a lip or a step), solid on the `world` layer and carrying a floor surface id. It is
walkable, part of the navigation and gives a footstep. Twelve strips, one per row:

| Opening | Strip (x.., z..) | Top y | Surface id | Material (B1.3) | Built with the Shell of | Room boundary on the strip |
|---|---|---|---|---|---|---|
| `door_utility` | x -0.2..0.0, z 1.3..2.2 | 0 | `tile` | `floor_tile` | `kitchen` | x = -0.1: west half `utility_room`, east half `kitchen` |
| `door_kitchen_hall` | x 5.0..5.2, z 3.25..4.15 | 0 | `wood` | `floor_wood` | `hallway` | x = 5.1: `kitchen` / `hallway` |
| `door_cellar` | x 5.0..5.2, z 0.1..1.0 | 0 | `tile` | `floor_tile` | `kitchen` | x = 5.1: `kitchen` / `cellar_stairs` |
| `door_bathroom` | x 14.3..15.2, z 4.5..4.7 | 0 | `wood` | `floor_wood` | `hallway` | z = 4.6: `hallway` / `bathroom` |
| `door_master_bedroom` | x 13.3..14.2, z 2.7..2.9 | 0 | `wood` | `floor_wood` | `hallway` | z = 2.8: `master_bedroom` / `hallway` |
| `door_child_bedroom` | x 16.2..16.4, z 3.25..4.15 | 0 | `wood` | `floor_wood` | `hallway` | x = 16.3: `hallway` / `child_bedroom` |
| `door_study` | x 9.7..9.9, z 5.9..6.8 | 0 | `wood` | `floor_wood` | `foyer` | x = 9.8: `foyer` / `study` |
| `door_front` | x 7.5..8.4, z 8.2..8.4 | 0 | `wood` | `floor_wood` | `foyer` | All `foyer` (nothing lies beyond it) |
| `kitchen` - `living_room` opening | x 1.6..3.4, z 4.5..4.7 | 0 | `wood` | `floor_wood` | `living_room` | z = 4.6: `kitchen` / `living_room` |
| `living_room` - `foyer` opening | x 6.0..6.2, z 5.55..7.35 | 0 | `wood` | `floor_wood` | `foyer` | x = 6.1: `living_room` / `foyer` |
| `foyer` - `hallway` opening | x 7.15..8.75, z 4.5..4.7 | 0 | `wood` | `floor_wood` | `hallway` | z = 4.6: `hallway` / `foyer` |
| landing - `cellar` opening | x 9.2..10.3, z 1.1..1.3 | -2.6 | `concrete` | `floor_concrete` | `cellar` | z = 1.2: `cellar_stairs` / `cellar` |

A strip is seen from both rooms, so it is on both rooms' render layers (B2.3).

Room volumes (what `Level.room_at`, the reverb zones, the per-room light test and the render-layer rule key
off): a room's volume is its A1.1 rectangle **grown 0.1 m on all four sides**, i.e. out to the centre line
of its walls, floor to ceiling (ground floor y 0..2.6, cellar y -2.6..-0.4). Neighbours then meet exactly
on the centre line of every shared wall and doorway, with no gap and no overlap, which is the "room
boundary" column above: a body or a sound is in the room whose half of the strip it is over.

| Room | Extra boxes beyond the grown rectangle |
|---|---|
| `hallway` | The closet niche: x 10.1..11.3, z 1.9..2.8, y 0..2.1, so the hidden camera of `hide_hall_closet` is in `hallway` |
| `foyer` | x 7.5..8.4, z 8.3..8.5, y 0..2.6: the outer half of the front threshold and the escape trigger are `foyer` |
| `cellar_stairs` | Two boxes: flight x 5.1..9.2, z -0.1..1.2, y -2.6..2.6; landing x 9.2..10.4, z -0.1..1.2, y -2.6..-0.4 |

## A2. Doorways and openings

Hinge side is the jamb the leaf pivots on. "Parks" = where the leaf rests when open: 90 degrees, i.e.
square to its wall. **A leaf opens one way only**, to the side listed, whoever opens it and from whichever
side, the stalker's shove included (parked on the other side, most of these leaves would stand across the
1.6 m hallway or over a creaky board the player has to be able to see). An open leaf blocks nothing.
Parked spans are measured from the wall face; with the leaf hung on the wall's centre line they are 0.1 m
shorter.
Every door leaf is hung 1-2 degrees out of true (sagging), paint blistered, and leaves a quarter-circle
scrape mark decal on the floor inside its swing (P1).

| Id | In wall | Opening span | Centre (x, z) | Joins | Hinge jamb | Swings into / parks | State at start |
|---|---|---|---|---|---|---|---|
| `door_utility` | x -0.2..0.0 | z 1.3..2.2 | (-0.1, 1.75) | `utility_room` - `kitchen` | south (z 2.2) | Into the kitchen; parks pointing east along z = 2.2 (x 0.0..0.9) | `closed` |
| `door_kitchen_hall` | x 5.0..5.2 | z 3.25..4.15 | (5.1, 3.7) | `kitchen` - `hallway` | north (z 3.25) | Into the hallway; parks pointing east along z = 3.25 (x 5.2..6.1), 0.35 m off the hallway's north wall and clear of its walking line | `closed` |
| `door_cellar` | x 5.0..5.2 | z 0.1..1.0 | (5.1, 0.55) | `kitchen` - `cellar_stairs` | north (z 0.1) | Never opens: it is burst into the kitchen in S2 | Padlocked: hasp + padlock on the kitchen face at the south jamb, y 1.15. Becomes `broken` in S2 |
| `door_bathroom` | z 4.5..4.7 | x 14.3..15.2 | (14.75, 4.6) | `hallway` - `bathroom` | east (x 15.2) | Into the bathroom; parks pointing south along x = 15.2 (z 4.7..5.6) | `open` |
| `door_master_bedroom` | z 2.7..2.9 | x 13.3..14.2 | (13.75, 2.8) | `hallway` - `master_bedroom` | west (x 13.3) | Into the bedroom; parks pointing north along x = 13.3 (z 1.8..2.7) | `open` |
| `door_child_bedroom` | x 16.2..16.4 | z 3.25..4.15 | (16.3, 3.7) | `hallway` - `child_bedroom` | north (z 3.25) | Into the bedroom; parks pointing east along z = 3.25 (x 16.4..17.3) | `closed` |
| `door_study` | x 9.7..9.9 | z 5.9..6.8 | (9.8, 6.35) | `foyer` - `study` | south (z 6.8) | Into the study; parks pointing east along z = 6.8 (x 9.9..10.8) | `locked` (`key_study`) |
| `door_front` | z 8.2..8.4 | x 7.5..8.4 | (7.95, 8.3) | `foyer` - porch (outside) | west (x 7.5) | INTO the foyer, dragging on the floor, stops at 80 degrees | 3 boards + deadbolted |

Cased openings (no leaf):

| Joins | In wall | Span | Centre (x, z) | Width |
|---|---|---|---|---|
| `kitchen` - `living_room` | z 4.5..4.7 | x 1.6..3.4 | (2.5, 4.6) | 1.8 |
| `living_room` - `foyer` | x 6.0..6.2 | z 5.55..7.35 | (6.1, 6.45) | 1.8 |
| `foyer` - `hallway` | z 4.5..4.7 | x 7.15..8.75 | (7.95, 4.6) | 1.6 |
| `cellar_stairs` landing - `cellar` | z 1.1..1.3 (cellar level) | x 9.2..10.3 | (9.75, 1.2) | 1.1, 2.0 high |

Door details the builder needs:

| Door | Detail |
|---|---|
| The 5 ordinary doors (`door_utility`, `door_kitchen_hall`, `door_bathroom`, `door_master_bedroom`, `door_child_bedroom`) | Four-panel interior door, material `door_panel`. Round dull-brass knob (6-sided cylinder, radius 0.03, brass cell of `pickup_atlas`) |
| `door_cellar` | Plank door with a Z-brace, material `door_cellar` (the texture has two frames; the leaf carries two face quads, one mapped to each frame, and shows one at a time). Padlock: 0.06 x 0.08 x 0.03 box + shackle, hasp plate 0.12 x 0.04 (iron cell of `pickup_atlas`). In S1 stirs the padlock swings +/-20 degrees for 0.6 s and a little dust drops from the door head. Tried by hand (brief: rattle, 0.30): the same padlock swing. `broken` look, set at S2 t 5.5: the leaf is gone; a 0.12-wide splintered strip stays on the north jamb; **two broken pieces of the leaf, each 0.45 x 0.85 x 0.03 (long side along z before the yaw), lie flat inside the debris patch** at centre (4.45, 0.55) yaw 25 and centre (4.05, 0.55) yaw -40, overlapping; they are part of the patch (stepping on them is stepping on `debris`), no collision. The padlock comes to rest against the foot of the counter at (2.6, 0.66), 2.4 m from the door. The `debris` patch (S2) is x 3.5..5.0, z 0.05..1.05 |
| `door_study` | Same four-panel door stained dark instead of painted (material `door_panel_study`). Old lever lock plate under the knob |
| `door_front` | Heavy six-panel door, material `door_front`, 0.06 thick, dark bottle-green. Deadbolt body (0.08 x 0.12 x 0.04, brass) at the east (latch) edge, y 1.25. Knob y 1.0. Three boards across it on the inside, material `wood_board`, each 1.3 x 0.15 x 0.03, centred on x 7.95, standing 0.03 proud of the leaf, ends nailed to the frame/wall: board 1 at y 0.55 rolled +4 degrees, board 2 at y 1.10 rolled -3, board 3 at y 1.65 rolled +5. Pry order is top to bottom (3, 2, 1). Tried by hand while boarded or bolted (brief 6.3: 0.30): the leaf jolts 5 mm twice in 0.3 s; the boards do not move. A freed board is tossed aside: in 0.4 s it travels from the door to its resting pose **standing on end against the foyer's west wall by the south-west corner**, leaning 10 degrees onto the wall, at (6.30, 8.12), (6.30, 7.98) and (6.30, 7.84) for boards 3, 2, 1 - all within 0.2 m of the wall, so no foot can land on one (deco, no collision). A 1 cm line of `flat_night` shows under the leaf |
| Light strip under `door_child_bedroom` | A 0.86 x 0.02 quad, material `flat_light_strip`, lying on the bedroom carpet along the door bottom, visible from inside the bedroom only while `light_hallway` is `on`; flickers with the bulb and vanishes when it bursts. (Needed because room lights do not spill between rooms, see B2.3) |

## A3. Windows, exits and what is seen through them

Every window except `window_utility` is boarded on the inside with 3-4 `wood_board` planks (each
window-width + 0.3 long, 0.15 high, 0.03 thick, 2-5 degree random roll, 3-6 cm gaps between). Behind the
boards: a flat unshaded quad, the **night gap**, material `flat_night` (#0E131A), with 0.3 m-deep reveal.
That is all that is ever seen through a boarded window. No glass geometry, no exterior modelling. Windows
and their boards are plain builder pieces (quads and boxes in the room's Shell), not prop scenes; P0 is
the night-gap quad and the boards, without the reveal.

| Window | Wall | Span | Sill..head y | Notes |
|---|---|---|---|---|
| `window_utility` (type `inspect`) | `utility_room` north (z 0.0) | x -2.2..-1.3 | 1.0..2.0 | The way in. NOT boarded. Sash window, lower sash dropped shut and skewed 3 degrees, frame swollen, flakes of paint on the sill. Dirty glass = quad with material `window_glass`. 0.4 m behind it a backdrop quad 2.0 x 1.4, material `backdrop_yard` (dead trees and a fence as black shapes on dark blue). Rain streaks (P1): two `rain_streak` quads sliding down the pane at 0.6 m/s and wrapping. Brightest window in the house, still very dark. Rattle animation on inspect: sash jolts 1 cm up/down 3 times in 0.5 s. Sound: `emit_utility_rain_window` (Part C) |
| `back_door_utility` (type `inspect`) | `utility_room` west (x -3.2) | z 1.3..2.2 | 0..2.05 | A door leaf (material `door_panel`) fixed shut: two `wood_board` planks nailed across at y 0.7 and y 1.5, plus an iron bar (0.04 x 0.04 x 1.2, `metal_rust`) in two brackets at y 1.1. Tried (brief 6.3: it rattles against its bar, 0.30): the leaf jolts 5 mm against the bar twice in 0.3 s and the bar hops in its brackets; nothing else moves |
| kitchen window | `kitchen` north (z 0.0) | x 1.3..2.3 | 1.1..2.0 | Over the sink |
| living room windows (2) | `living_room` south (z 9.7) | x 0.8..1.8 and x 4.2..5.2 | 0.9..2.1 | Rotten curtain rags hanging either side (P1 deco quads, `fabric_curtain`) |
| foyer sidelights (2) | `foyer` south (z 8.2) | x 7.1..7.35 and x 8.55..8.8 | 0.9..2.0 | Narrow strips either side of `door_front`, 2 short boards each. In play, the lightning shows through them |
| study window | `study` south (z 8.7) | x 11.2..12.1 | 1.1..2.0 | Behind the desk; heavy curtain half torn down (P1) |
| bathroom window | `bathroom` south (z 7.7) | x 14.2..14.8 | 1.5..2.0 | Small, over the bath |
| child bedroom window | `child_bedroom` south (z 5.7) | x 18.2..19.2 | 0.9..2.0 | Boards are painted over black (`wood_board_black`); a few crayon scribbles on them (P1) |
| master bedroom window | `master_bedroom` east (x 16.2) | z -1.2..-0.2 | 0.9..2.1 | The loose shutter knocks outside this one: `emit_master_shutter` (Part C) |

Lightning (P1, with the brief's thunder): 0.3 s before each thunder roll the `flat_night` material (shared
by every night-gap quad) and the `backdrop_yard` quad switch to #BFD4FF for 0.10 s, back to normal for
0.06 s, then #8FA6D6 for 0.08 s. No light is cast into the rooms (cheap, and the board gaps read as blades
of white). It follows the thunder, so it never happens during S2 or on the title screen.

The only exit is `door_front`. What is seen when it opens (S7 end, S8):

| Item | Value |
|---|---|
| Porch (P0 floor and backdrop; P1 roof, posts, steps) | Floor x 6.2..9.7, z 8.4..9.9 at y -0.05 (`floor_wood_porch`), roof at y 2.4, two square posts 0.12 at (6.4, 9.8) and (9.5, 9.8), three steps down to the south. **All of it is visual only: no collision, no floor surface, nothing for the navigation.** Nobody ever stands on it: the escape fires on the threshold |
| Outside light | One OmniLight at (7.95, 9.6, 1.9): colour #6F86A8, energy 1.0, range 6, no shadow, cull mask = foyer + porch + dynamic. Hidden until `door_front` starts to open. It is the coldest, brightest thing in the game |
| Backdrop | Quad 8 x 4 at z 12.5 facing north, material `backdrop_road` (a wet road, one bent mailbox, tree line, slightly lighter sky) |
| Rain (P1) | A 3.5 x 1.5 x 3 box of falling streak quads beyond the porch edge (z 9.9..11.4): 40 quads, material `rain_streak`, fall speed 9 m/s, looping. P0: none, the sound carries it |
| Escape trigger (S8) | Box x 7.5..8.4, z 8.25..8.45, y 0..2.0, across the threshold strip. The player's body touches it while their centre is still inside the foyer, 0.3 m south of the working spot, so the level ends before anyone can step off the strip. The straight step out may clip the east edge of `debris_foyer`; that is harmless (S8 ends the level at once) |

Title-screen view (`title_camera`, a Camera3D):

| Item | Value |
|---|---|
| Position | Eye at (7.95, 5.5, 1.45), in `foyer`, yaw 180 (looking south), aimed at the look target (7.95, 8.2, 1.25) = the middle board of `door_front` (pitch about -4 degrees). Vertical FOV 55 |
| Drift | The eye glides straight toward the door from z 5.5 to z 5.9 (0.4 m) over 24 s with a sine ease in and out, then back to z 5.5 over the next 24 s, for ever. The aim stays on the look target. No cut and no cross-fade |
| Its own light, `TitleGlow` | An OmniLight3D that is a child of the camera, at the eye: colour #5A6A82 (the player-glow colour), energy 0.5 *, range 4.5 m, attenuation 1.5, no shadow, light mask all layers. On only in game state `title` (the player and its glow are not in the scene then). The brightness option scales it like the player glow |
| What must read | Under the title screen's 30 % Ink wash: the door's outline, its three pale boards and the two sidelight strips, as dim grey-blue shapes; the plaster debris as a paler patch on the floor; the corners of the foyer stay black. The view must work with no lightning (thunder runs only in play) and with every bulb off |
| In frame | `door_front` dead centre; the sidelights; `debris_foyer` on the floor; the cracked mirror at the left edge (east wall); the south-west corner at the right edge. The chandelier hangs above the frame |

## A4. Props, room by room

Columns: **Prop** = its name and, in code font, its prop id where it is a scene of its own (the file is
`scenes/level/props/<prop_id>.tscn`, tech.md section 7; the same id may be placed more than once);
**Pri** = priority; **Footprint** = floor rectangle (x.., z..) or centre point; **Top** = height of the top
surface above that room's floor; **Class** = `solid`, `deco`, a floor surface, or an interactable type from
the brief with its id. Everything is built from boxes, low-segment cylinders (6-8 sides) and flat quads.
Target 12-60 triangles per prop.

| Priority | What it covers | How it is built |
|---|---|---|
| **P0** | Everything that shapes play: solid props (they shape navigation, cover and sight), hiding spots, drawers and the cabinet, pickups, notes, lights and switches, doors, hazards, the finale door, the tool wall and the furnace grate | A P0 solid prop is its collider box(es) carrying the listed material: 1-4 meshes, recognisable by silhouette and colour. Nothing else is needed for the first playable |
| **P1** | The parts that only dress a P0 prop (legs, handles, clutter on top - named "P1:" in the Notes) and every `deco` row: decals, cobwebs, pictures, table clutter, wall and ceiling damage | Each P1 deco item is a single textured quad or box put straight into the room's `Props` node: no scene of its own, no collision, no script. Added after the first playable |
| **P2** | Named where it occurs | Cut first |

Rules for solid props: the collider is the footprint x the top height unless the row says otherwise. A prop
that carries a drawer or cabinet front keeps its own collider 0.02 m short of that face, so the interaction
ray reaches the front. Furniture should not sit exactly square: give a free-standing prop a 2-8 degree
yaw, mesh and collider together (P1; the tables give the un-yawed footprint).

Rule for the floor: **nothing a foot could land on is left as bare deco.** Anything that would sound or
feel different underfoot is one of three things: (a) solid, (b) a floor surface or hazard with its own
surface id, or (c) tucked inside the 0.2 m strip nearest a wall or a solid prop, where neither the player's
centre (body radius 0.30) nor the stalker's (it keeps 0.2 m off every obstacle) can ever be. Flat painted
decals that do not suggest a different footing (stains, scrape arcs, scratches, footprints, shadows) may
lie anywhere.
Rule for floor clutter: **only the three `debris_patch` areas may look like rubble or broken glass.** Do not
scatter plaster, glass or splinters anywhere else, so the player can trust what the floor is telling them.
Rule for creaky boards: each `creaky_board` is a 0.6 x 1.0 patch of 3 short planks, material
`floor_wood_creaky` (paler, grey, cupped), raised 1 cm at one corner, with dark gaps round it.

### `utility_room` (start)

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Player start `player_spawn` | P0 | (-1.5, 0.8) | - | point | Standing, facing south (yaw 180), flashlight on. The beam lands on the washing machine and `note_01` |
| Washing machine `washing_machine` | P0 | x -1.7..-1.0, z 2.9..3.5 | 0.9 | solid | `appliance_white`. P1: round door on the north face, rust streaks |
| `note_01` | P0 | (-1.35, 3.15, 0.91) | - | `note` | Lies on the washing machine, corner curled |
| `hide_utility_locker` | P0 | x -3.2..-2.7, z 2.85..3.45 | 1.9 | `hiding_spot` (locker) | South-west corner, faces EAST. Stand point (-2.2, 3.15) in the 1.0 m gap between locker and washing machine. See A5.1 |
| Water heater `water_heater` | P0 | cylinder r 0.28 at (-0.6, 0.5) | 1.6 | solid | `metal_rust`. P1: 0.1 plinth, flue pipe r 0.06 to the ceiling |
| Utility sink `utility_sink` | P0 | x -0.8..-0.2, z 2.6..3.2 | 0.85 | solid | `appliance_white`. P1: two legs, brown stain down the front |
| Mop and bucket `mop_bucket` | P1 | 0.35 x 0.35 at (-2.75, 0.45) | 0.4 | solid | One box collider on the bucket (`metal_rust`); the mop handle leans into the corner above it |
| Wall shelf | P1 | x -3.2..-2.95, z 0.2..1.1, at y 1.5 | - | deco | Three soap boxes (small boxes, `label_tins`) |
| Dead ceiling socket | P1 | (-1.7, 1.75, 2.5) | - | deco | Bare socket and 0.15 m flex, no bulb. Never lights |
| Wet footprints | P1 | From (-1.75, 0.2) to (-1.5, 0.8) | - | deco | 4 dark print decals: the player's own, coming from the window |
| `window_utility`, `back_door_utility` | P0 | A3 | - | `inspect` | |
| Sound | - | `emit_utility_rain_window`, `emit_utility_heater` | | | Positions in Part C |

### `kitchen`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Counter run `kitchen_counter` | P0 | x 0.2..2.8, z 0.0..0.6 | 0.9 | solid | One box body (collider to z 0.58), `kitchen_cabinet` fronts facing south, worktop slab 0.04 thick overhanging 0.03 (`trim_wood`) |
| `drawer_kitchen_1` | P0 | x 0.25..0.75 (in the counter front, z 0.6) | y 0.65..0.80 | `drawer` | Empty. All counter drawers: front 0.5 x 0.15, slide 0.35 south |
| `drawer_kitchen_2` | P0 | x 0.85..1.35 | y 0.65..0.80 | `drawer` | Holds `battery_01` |
| Sink | P1 | x 1.4..2.2 (in the counter) | 0.9 | part of the counter | Steel basin sunk 0.15, tap (bent cylinder). Boarded window above |
| `drawer_kitchen_3` | P0 | x 2.25..2.75 | y 0.65..0.80 | `drawer` | Empty |
| Stove `stove` | P0 | x 2.8..3.4, z 0.0..0.6 | 0.9 | solid | `appliance_white`. P1: four black rings (`flat_soot`), a rusted kettle on top |
| Wall cupboards | P1 | x 0.2..1.2 and x 2.4..3.4, z 0.0..0.35, y 1.45..2.1 | - | deco (above head height, behind the counter line) | `kitchen_cabinet`. One door hangs from a single hinge, rolled 25 degrees |
| Fridge `fridge` | P0 | x 0.05..0.75, z 3.75..4.45 | 1.7 | solid | `appliance_white`. P1: door 5 degrees ajar, black mould round the seal |
| Table `kitchen_table` | P0 | x 1.8..3.2, z 2.0..2.8 | 0.75 | solid | One box collider on the whole footprint (nobody goes under it). Top `fabric_oilcloth`, four legs `furniture_wood` |
| `note_02` | P0 | (2.5, 2.4, 0.76) | - | `note` | On the table. P1: a chipped mug beside it |
| Chair A `chair_wood` | P0 | 0.4 x 0.4 at (2.5, 3.15) | seat 0.45, back 0.9 | solid | Collider 0.4 x 0.4 x 0.9. Pulled out, facing north |
| Chair B `chair_wood` | P0 | 0.9 x 0.4 at (3.3, 3.45) | 0.4 | solid | The same scene rolled 90 degrees onto its side. Clear of the route from `door_cellar` to `door_kitchen_hall` |
| Hutch `hutch` | P0 | x 4.6..5.0, z 1.3..2.2 | 1.9 | solid | `furniture_wood`. P1: open shelves, a few broken plates (quads) |
| `light_kitchen` fixture | P0 | (2.5, 2.3, 2.4) | - | fixture | Enamel shade on a 0.2 m cord. ON at start. See A5.4 |
| `light_kitchen` switch | P0 | (0.0, 1.05, 1.3) on the west wall | - | `light_switch` | North of `door_utility` (its latch side), clear of the parked door |
| Seep stain | P1 | x 4.2..5.0, z 0.1..1.0 | - | deco | Dark fan-shaped stain decal spreading from under `door_cellar` |
| Remains of `door_cellar` | P0 | Inside `debris_kitchen` | - | part of the debris patch | From S2 t 5.5: the two leaf pieces and the padlock, A2 |
| Sound | - | `emit_kitchen_fridge`, `emit_kitchen_fridge_shudder`, `emit_kitchen_tap`; `anchor_cellar_door` | | | Positions in Part C |

### `living_room`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Rug | P0 | x 0.8..5.2, z 5.5..8.9 | 0.01 | floor surface `carpet` | Material `rug_pattern`. P1: north-east corner folded over (a triangle) |
| Fireplace `fireplace` | P0 | x 0.0..0.45, z 6.4..8.0 | 1.2 | solid | `brick_plain` surround, firebox opening 0.8 wide x 0.7 high (`flat_ink` inside), wooden mantel shelf 0.55 deep at y 1.2, chimney breast x 0.0..0.3 continuing to the ceiling. P1: ash fan decal on the hearth |
| Sofa `sofa` | P0 | x 1.7..3.7, z 8.85..9.65 | seat 0.45, back 0.85 | solid | Faces north. `fabric_sofa`. P1: one seat cushion missing |
| Side table `side_table` | P0 | x 3.85..4.35, z 9.15..9.65 | 0.55 | solid | `furniture_wood`. P1: dead table lamp on top, shade crushed |
| `drawer_living_room` | P0 | Front 0.4 x 0.12 at y 0.36..0.48 on the side table's north face | - | `drawer` | Holds `battery_03` |
| Armchair `armchair` | P0 | 0.8 x 0.8 at (4.9, 8.2), front toward the room centre (yaw +62) | seat 0.45, back 0.9 | solid | `fabric_sofa` |
| Coffee table `coffee_table` | P0 | x 2.1..3.3, z 7.0..7.6 | 0.4 | solid | `furniture_wood`. P1: stack of swollen magazines (a box) |
| TV on cabinet `tv_cabinet` | P0 | x 4.0..5.0, z 4.7..5.2 | cabinet 0.5, TV to 1.0 | solid | Wooden-case CRT, screen cracked (`mirror_cracked`), never on |
| Bookcase `bookcase` | P0 | x 0.05..0.45, z 4.8..5.9 | 1.9 | solid | `books` on the front; leaning 4 degrees. P1: two short stacks of books on the floor tight against its foot, inside x 0.45..0.65, z 5.0..5.7 |
| `light_living_room` fixture | P0 | (3.0, 7.2, 2.35) | - | fixture | Three-arm lamp, one shade missing. OFF at start |
| `light_living_room` switch | P0 | (6.0, 7.6, 1.3) on the east wall | - | `light_switch` | South of the foyer opening, living-room side |
| `creaky_board` x2 | P0 | `creaky_living_1` x 1.6..2.6, z 4.7..5.3; `creaky_living_2` x 5.3..5.9, z 5.55..6.55 | - | `creaky_board` | 1: just inside the kitchen opening, leaves x 2.6..3.4 clear. 2: just inside the foyer opening, leaves z 6.55..7.35 clear |
| Ceiling damage | P1 | above (4.6, 6.4) | - | deco | 1.0 x 0.8 brown ring stain and a bulge; nothing on the floor |
| Sound | - | `emit_living_chimney` | | | Position in Part C |

### `foyer`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| `door_front` | P0 | see A2 | | `front_door` | Player's working spot: (8.45, 7.65), on the clear strip |
| `debris_patch` (plaster) | P0 | x 7.0..8.2, z 7.2..8.2 | 0.03 | `debris_patch` | Material `debris_plaster` on a floor quad. Clear strip x 8.2..8.7 beside it. P1: 6 small plaster chunks on the patch (boxes 0.05-0.12, `wall_plaster`) and, above it, a ceiling hole 1.0 x 0.8 showing lath (`ceiling_lath`) |
| `hide_foyer_closet` | P0 | x 8.8..9.7, z 4.7..5.35 | 2.05 | `hiding_spot` (closet) | Faces south. Stand point (9.25, 5.85). Distances to the door: A5.1 |
| Coat stand `coat_stand` | P0 | cylinder r 0.18 at (6.5, 5.0) | 1.7 | solid | `furniture_wood`. P1: a rotted coat (two bent quads, `fabric_curtain`) |
| Cracked mirror | P1 | On the east wall, z 7.1..7.8, y 1.0..1.8 | - | deco | Flat quad `mirror_cracked`, dull grey, does not reflect |
| Dead chandelier | P1 | (7.95, 6.45), hangs from y 2.6 to y 2.05 | - | deco | 6 arms (`metal_rust`), tilted 12 degrees, cobweb quads. Never lights |
| Freed boards | P0 | Standing against the west wall at (6.30, 7.84..8.12) | 1.28 | deco | Where the three door boards end up (A2). Three hidden twins placed here at build time are the simplest way |
| `creaky_board` x2 | P0 | `creaky_foyer_1` x 7.3..7.9, z 4.7..5.7; `creaky_foyer_2` x 8.9..9.5, z 6.9..7.9 | - | `creaky_board` | 1: west half of the hallway opening (x 7.9..8.75 stays clear). 2: beside the direct line from the closet to the door |
| Sound | - | `emit_foyer_door_wind`, `emit_foyer_porch_rain` | | | Positions in Part C |

### `hallway`

The floor stays empty apart from the hazards: nothing solid may narrow the 1.6 m width.

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| `light_hallway` fixture | P0 | (10.0, 3.7, 2.5) | - | fixture | Flush frosted-glass dome. ON at start |
| `light_hallway` switch | P0 | (5.65, 4.5, 1.3) on the south wall | - | `light_switch` | 0.45 m from `door_kitchen_hall`, on the far side of the hallway from its parked leaf |
| `hide_hall_closet` | P0 | Niche x 10.2..11.2, z 2.0..2.7; louvred door in the north wall at z 2.7..2.9 | 2.05 | `hiding_spot` (closet) | Faces south. Stand point (10.7, 3.4). See A5.1 |
| `debris_patch` (glass) | P0 | x 11.6..12.8, z 2.9..3.86 | 0.02 | `debris_patch` | Material `debris_glass` on a floor quad. Clear strip along the south wall z 3.86..4.5 (0.64 wide). P1: 8 flat glass shards (triangles) and 2 frame splinters on the patch |
| Fallen picture | P1 | Leaning on the north wall at (12.2, 2.95), inside the glass patch | 0.5 | deco | Empty frame; a pale rectangle + bare hook on the wallpaper above it at y 1.5 |
| `creaky_board` x4 | P0 | `creaky_hall_1` x 6.2..6.8, z 2.9..3.9; `creaky_hall_2` x 9.2..9.8, z 3.5..4.5; `creaky_hall_3` x 13.6..14.2, z 3.5..4.5; `creaky_hall_4` x 15.3..15.9, z 2.9..3.9 | - | `creaky_board` | They alternate sides: 1 north, 2 south, (glass north), 3 south, 4 north. A careful player weaves S-N-S-N-S |
| Pictures | P1 | North wall x 7.6, 8.9, 14.8; south wall x 10.6, 12.4, 15.7; all at y 1.5 | - | deco | 0.4 x 0.5 quads from `picture_frames`; roll -8, +3, +11, -4, +6, -14 degrees |
| Peeling wallpaper | P1 | North wall x 9.0 and x 12.9; south wall x 11.5 | - | deco | 0.5 x 0.9 bent two-quad strips curling off the top of the wall, pale back side showing |
| Ceiling stain | P1 | (13.0, 3.7) | - | deco | Brown ring decal 1.2 across |
| Sound | - | `emit_hallway_settle_a`, `emit_hallway_settle_b` | | | On the ceiling, positions in Part C |

### `bathroom`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Bath `bath` | P0 | x 13.7..15.3, z 6.95..7.65 | 0.55 | solid | `appliance_white`, rust-brown tide line. P1: a torn curtain remnant on a rail at y 1.9 (0.4 long) |
| Toilet `toilet` | P0 | x 15.6..16.1, z 6.9..7.6 | bowl 0.4, cistern 0.9 | solid | `appliance_white`. Lid missing |
| Basin `basin` | P0 | x 13.6..14.05, z 5.5..6.1 | 0.85 | solid | `appliance_white`, on a pedestal |
| `cabinet_bathroom` | P0 | On the west wall: x 13.6..13.75, z 5.5..6.1, y 1.30..1.85 | - | `cabinet` | Mirror-front cabinet (`mirror_cracked`). Door hinged on its south edge, opens 100 degrees. Holds `battery_02` on the lower shelf |
| `light_bathroom` fixture | P0 | (14.9, 6.2, 2.5) | - | fixture | Bare fluorescent tube 0.6 long. OFF at start. Cosmetic flutter when on (A5.4) |
| `light_bathroom` switch | P0 | (14.1, 4.7, 1.3) on the north wall, inside | - | `light_switch` | West of the door |
| Pipes | P1 | Along the WEST wall at y 2.2, z 4.8..7.6, with a feed dropping to the basin at z 5.8 | - | deco | r 0.04, `metal_rust`. The knocking comes from the wall behind the basin |
| Walls | P0 | - | - | - | `wall_tile` up to y 1.4, `wall_plaster` above. P1: black mould bloom decals in the two south corners |
| Sound | - | `emit_bathroom_tap`, `emit_bathroom_pipes` | | | Positions in Part C |

### `child_bedroom`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Bed `bed_child` | P0 | x 18.95..19.85, z 1.8..3.7 | mattress 0.5; open gap under it 0.32 | solid | Iron frame (`metal_rust`), headboard at the north end (h 0.9), `fabric_bed` mattress, `fabric_blanket_child` (faded stars) pulled to the EAST side so the west side is open. The gap under the frame is really there to look through; the collider is one solid box on the footprint, floor to mattress top (A5.1) |
| `hide_child_bed` | P0 | Under the bed; open side = west edge (x 18.95) | - | `hiding_spot` (under_bed) | Stand point (18.5, 2.8). Player lies with head to the west edge, looking west across the room toward the door |
| `note_03` | P0 | (19.4, 1.7, 1.35) on the north wall above the headboard | - | `note` | 0.30 x 0.22 quad, material `crayon_drawing`, four tape squares |
| Dresser `dresser` | P0 | x 17.0..17.9, z 1.7..2.15 | 0.8 | solid | `furniture_wood`. Three drawer fronts on the south face |
| `drawer_child_dresser` | P0 | Top drawer front 0.8 x 0.18 at y 0.56..0.74 | - | `drawer` | Empty |
| Shelf | P0 | x 19.65..19.9, z 4.3..5.3 at y 1.25 | - | deco (no collision; it sticks out less than the player's radius) | Plank on two brackets on the east wall: it carries the bank. P1: two books and a 4-block tower |
| `piggy_bank` | P0 | (19.75, 4.8, 1.27) | - | `breakable` | Pink ceramic pig 0.16 long x 0.11 wide x 0.12 high (box body, 4 stub legs, snout box, 2 ear triangles), material `piggy_bank`, facing west. The player stands at `bank_point` (19.0, 4.8). Smashed: the pig vanishes; 3 shard triangles stay on the shelf and 3 lie at the foot of the east wall under it (inside x 19.7..19.9, z 4.5..5.1; the only non-debris shards allowed); `key_study` appears at (19.3, 4.7, 0.02) |
| `hide_child_closet` | P0 | x 16.55..17.55, z 5.05..5.7 | 2.05 | `hiding_spot` (closet) | Faces north. Stand point (17.05, 4.55). 2.0 m from `bank_point` |
| Toy chest `toy_chest` | P0 | x 18.2..19.0, z 5.3..5.7 | 0.45 | solid | `furniture_wood`. P1: lid open against the wall; a one-eyed teddy sits in it |
| Rocking horse `rocking_horse` | P0 | 0.3 x 0.8 at (16.85, 2.5), yaw 20 | 0.8 | solid | `furniture_wood`. Paint flaked off its face |
| `light_child_bedroom` fixture | P0 | (18.15, 3.7, 2.4) | - | fixture | Torn paper globe. OFF at start |
| `light_child_bedroom` switch | P0 | (16.4, 4.35, 1.3) on the west wall, inside | - | `light_switch` | South of the door |
| Light strip | P0 | Along the bottom of `door_child_bedroom`, inside | - | deco | A2 |
| Walls / floor | P0 | - | - | - | `wall_wallpaper_b`; carpet `floor_carpet_child` (cold blue-grey). P1: crayon scribble decals low on the west wall |

### `master_bedroom`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Bed `bed_master` | P0 | x 13.15..14.75, z -1.8..0.2 | mattress 0.55; open gap under it 0.32 | solid | Wooden frame (`furniture_wood`), headboard at the north wall (h 1.1), `fabric_bed`, `fabric_blanket_master` dragged half off the west side. Collider as for the child's bed |
| `hide_master_bed` | P0 | Under the bed; open side = the foot (south edge, z 0.2) | - | `hiding_spot` (under_bed) | Stand point (13.95, 0.65). Player lies looking south at the door |
| `note_05` | P0 | (13.6, -1.45, 0.60) | - | `note` | On the west pillow |
| Nightstand L `nightstand` | P0 | x 12.6..13.05, z -1.8..-1.35 | 0.55 | solid | `furniture_wood`. "L" = left when standing at the foot of the bed facing the headboard = west |
| `drawer_master_nightstand_l` | P0 | Front 0.38 x 0.12 at y 0.36..0.48, south face of nightstand L | - | `drawer` | Holds `battery_04` |
| Nightstand R `nightstand` | P0 | x 14.85..15.3, z -1.8..-1.35 | 0.55 | solid | East side |
| `drawer_master_nightstand_r` | P0 | Same, on nightstand R | - | `drawer` | Holds `ammo_01` |
| `hide_master_wardrobe` | P0 | x 15.55..16.2, z 0.7..1.7 | 2.05 | `hiding_spot` (closet) | Faces west. Stand point (15.05, 1.2) |
| Dressing table `dressing_table` | P0 | x 11.7..12.2, z 0.4..1.6 | 0.75 | solid | `furniture_wood`. P1: `mirror_cracked` quad above it, y 0.8..1.6 |
| Stool `stool` | P0 | 0.45 x 0.4 at (12.55, 1.0) | 0.4 | solid | A round stool lying on its side; box collider |
| Rocking chair `rocking_chair` | P0 | 0.6 x 0.8 at (12.3, 2.15), yaw 40 | seat 0.45, back 1.0 | solid | `furniture_wood` |
| Rug | P0 | x 12.4..15.4, z 0.3..2.3 | 0.01 | floor surface `carpet` | Material `rug_pattern_master` |
| `creaky_board` | P0 | `creaky_master_1` x 14.8..15.4, z -1.2..-0.2 | - | `creaky_board` | In front of nightstand R: the ammo costs a creak unless the player reaches in from x > 15.4 |
| `light_master_bedroom` fixture | P0 | (13.95, 0.9, 2.35) | - | fixture | Fringed fabric shade. OFF at start |
| `light_master_bedroom` switch | P0 | (14.4, 2.7, 1.3) on the south wall, inside | - | `light_switch` | East of the door |
| Sagging wallpaper | P1 | West wall, z -1.4..-0.2 | - | deco | One big sheet (1.2 x 1.6, two bent quads) hanging off the wall |
| Sound | - | `emit_master_shutter` | | | Position in Part C |

### `study`

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Desk `desk` | P0 | x 10.9..12.4, z 8.0..8.7 | 0.76 | solid | One box collider over the whole footprint, kneehole included (to z 8.02 behind the drawer fronts). Two pedestals with a kneehole x 11.45..11.85. `furniture_wood`, green blotter (`flat_green`) |
| `drawer_study_desk_l` | P0 | Front x 11.9..12.35, y 0.52..0.68 on the desk's north face (z 8.0) | - | `drawer` | "L" = left when facing the desk from the room = EAST pedestal. Holds `key_front_door` |
| `drawer_study_desk_r` | P0 | Front x 10.95..11.4, same height | - | `drawer` | WEST pedestal. Holds `pistol` |
| `note_04` | P0 | (11.65, 8.3, 0.77) | - | `note` | On the blotter. P1: six spent brass casings stand in a row beside it (cylinders r 0.006, h 0.02) |
| Desk chair `chair_wood` | P0 | 0.4 x 0.9 at (10.18, 7.9) | 0.4 | solid | The kitchen chair scene on its side, lying along the west wall, off the approach to the desk and clear of the door swing |
| Bookshelves `bookshelves` | P0 | x 13.0..13.4, z 5.0..8.0 | 2.1 | solid | `books` on the west face. P1: one shelf collapsed, books slumped |
| Filing cabinet `filing_cabinet` | P0 | x 9.95..10.4, z 4.75..5.4 | 1.3 | solid | `metal_locker`. Its top drawer stands 0.1 open on the south face, inside the collider |
| Armchair `armchair_leather` | P0 | 0.8 x 0.8 at (12.3, 5.5), front toward the desk, turned a little east (yaw 200) | seat 0.45, back 0.95 | solid | `fabric_leather` |
| Empty gun rack | P1 | North wall x 11.0..12.2, y 1.2..1.7 | - | deco | Two brackets and the pale outline of a long gun on the wall |
| `creaky_board` | P0 | `creaky_study_1` x 11.35..11.95, z 7.0..8.0 | - | `creaky_board` | Dead centre in front of the kneehole. Both drawers can be reached from the sides: (12.35, 7.5) and (10.95, 7.5) |
| `light_study` fixture | P0 | (11.65, 6.7, 2.3) | - | fixture | Green glass pendant on a 0.3 m chain. OFF at start |
| `light_study` switch | P0 | (9.9, 5.7, 1.3) on the west wall, inside | - | `light_switch` | North of the door (latch side) |
| Walls | P0 | - | - | - | `wall_wood_panel` up to y 1.0, `wall_plaster_study` above |

### `cellar` (heights in this table are ABOVE THE CELLAR FLOOR, which is at y -2.6)

| Prop | Pri | Footprint | Top | Class | Notes |
|---|---|---|---|---|---|
| Island: furnace `furnace` | P0 | x 3.4..4.6, z 3.2..4.6 | 1.7 | solid | `metal_rust` box. Fire door on the WEST face: grate 0.5 wide x 0.4 high at 0.5..0.9, material `furnace_grate` (unshaded, glowing; P0, it is the beacon). P1: riveted bands, flue r 0.12 from the top to the ceiling |
| Island: shelving `cellar_shelving` | P0 | x 4.6..7.4, z 3.1..4.7 | 1.9 | solid (one box collider) | Sight-blocking, 0.3 m gap to the ceiling. P0: one box, `label_tins` on its two long faces. P1: two steel racks back to back, 4 shelves each, loaded with jars, paint tins and boxes |
| Tool wall | P0 | West wall, z 1.6..3.2, from 1.0 to 2.0 | - | deco | Pegboard quad, material `tool_wall` (painted outlines of saw, hammer, wrenches). P1: some tools present as flat quads |
| `crowbar` | P0 | Hangs horizontal on two hooks, centre (0.36, 2.4, 1.35), 0.75 long | - | `pickup` | Once taken, its pale outline shows on the pegboard. Taken from `tool_wall_point` (1.4, 2.4) |
| Workbench `workbench` | P0 | x 0.3..0.9, z 1.6..3.2 | 0.9 | solid | Thick plank top (`furniture_wood`). P1: vise at z 1.8 |
| `ammo_02` | P0 | (0.6, 2.95, 0.91) | - | `pickup` | A torn cardboard cartridge box on the bench |
| Nest | P0 | x 0.4..2.3, z 4.9..6.2 | slab 0.03; heap to 0.25 | floor surface `carpet` | A thin floor slab over the whole rectangle (top 0.03 above the concrete, material `nest_rags`) with surface id `carpet`: whoever treads on the nest is heard on cloth. The heap on it - a gutted mattress, 3 squashed rag boxes up to 0.25 high (`nest_rags`), shredded wallpaper strips - has no collision; feet sink into it. P1: long scratch decals on the floor round it and on both walls. `nest_point` = (1.3, 5.5) |
| Bulb crate `bulb_crate` | P0 | x 2.3..2.8, z 5.8..6.3 | 0.4 | solid | An open plank crate (`wood_board`) against the south wall. P1: heaped with about 15 dull dead light bulbs (6-sided spheres r 0.03, `flat_bulb_off`): it takes them |
| Coal bin `coal_bin` | P0 | x 9.0..10.3, z 5.3..6.3 | 1.0 | solid | Plank walls (`trim_wood`), black heap inside (`flat_soot`) |
| Support post `support_post` | P0 | 0.15 x 0.15 at (8.7, 3.9) | to ceiling | solid | `trim_wood` |
| Crates `crates` | P0 | x 5.0..6.0, z 1.3..1.7 | 0.6 | solid | `wood_board`. Against the north wall; north aisle stays 1.4 wide here, 1.8 elsewhere |
| Newspaper bundles `newspaper_bundles` | P0 | x 5.5..6.3, z 6.1..6.3 | 0.5 | solid | `label_tins` (carton cell: grey-brown, not paper-cream). Against the south wall; south aisle stays 1.4 wide here, 1.6 elsewhere |
| Pressure tank `pressure_tank` | P0 | cylinder r 0.4 at (8.8, 1.75) | 1.6 | solid | `metal_rust`, stands just west of the stair opening so nobody can cut straight from the landing into the north aisle |
| Leaking pipe + puddle | P1 | Pipe on the north wall at 2.0 high, x 6.0..8.8, into the tank. Puddle: a dark decal strip x 7.85..8.35, z 1.3..1.46, hard against the north wall | - | deco | The puddle is inside the 0.2 m wall strip: nobody can step in it. The drip lands at (8.1, 1.4): `emit_cellar_drip` |
| Dead caged bulb | P1 | (5.4, 2.2) on the ceiling | - | deco | Never lights |
| Ceiling | P0 | - | - | - | `ceiling_joists`. P1: cobweb quads in all four corners and on the flue |
| Walls | P0 | - | - | - | `wall_brick`. P1: white salt bloom decals near the floor |
| Sound | - | `emit_cellar_furnace`, `emit_cellar_furnace_tick`, `emit_cellar_drip` | | | Positions in Part C |

Cellar measurements (check against brief 3.2): island 4.0 x 1.6; north aisle 1.8 (1.4 at the crates);
south aisle 1.6 (1.4 at the bundles). Walk from `stair_foot_point` (9.75, 0.55) through the opening and
round the pressure tank to `tool_wall_point` (1.4, 2.4): **9.6 m by the north aisle, 12.3 m by the south
aisle** (requirement >= 9; measured along the shortest path a body of radius 0.2 can take). `nest_point` to
the crowbar 3.2 m, to `tool_wall_point` 3.1 m (requirement 3-4); furnace glow centre to the crowbar 3.0 m.
`nest_point` is the corner farthest from the stairs: 10.9 m of path from `stair_foot_point`.

## A5. Hiding spots, pickups, notes, lights, hazards (index tables)

### A5.1 Hiding spots

Hidden camera = where the player's eyes are while inside (eye heights from brief section 7). Stand point =
where the player stands to enter and is put back on exit; it is the stalker's `inspect` standing point and
the point brief 6.7 (b) measures to ("within 3 m of the spot's stand point ... a point 1.0 m above it").

| Id | Kind | Room | Footprint | Faces | Stand point | Hidden camera (x, z, y) -> looks | In the normal view / only when peeking |
|---|---|---|---|---|---|---|---|
| `hide_utility_locker` | locker | `utility_room` | x -3.2..-2.7, z 2.85..3.45 | east | (-2.2, 3.15) | (-2.95, 3.15, 1.55) -> east | Washing machine top, far wall / `door_utility` (27 degrees left) |
| `hide_hall_closet` | closet | `hallway` | niche x 10.2..11.2, z 2.0..2.7 | south | (10.7, 3.4) | (10.7, 2.45, 1.55) -> south | A 1.8 m slice of hallway dead ahead / up and down the hallway |
| `hide_foyer_closet` | closet | `foyer` | x 8.8..9.7, z 4.7..5.35 | south | (9.25, 5.85) | (9.25, 5.0, 1.55) -> south | `door_front` (22 degrees right), `door_study` (left) / living-room opening. The hallway opening is beside and behind: it arrives unseen from the right |
| `hide_child_bed` | under_bed | `child_bedroom` | under bed x 18.95..19.85, z 1.8..3.7 | west | (18.5, 2.8) | (19.15, 2.8, 0.25) -> west | Carpet and the bottom of `door_child_bedroom` (18 degrees left) / the closet |
| `hide_child_closet` | closet | `child_bedroom` | x 16.55..17.55, z 5.05..5.7 | north | (17.05, 4.55) | (17.05, 5.4, 1.55) -> north | `door_child_bedroom` (21 degrees left), dresser / the bed and shelf |
| `hide_master_bed` | under_bed | `master_bedroom` | under bed x 13.15..14.75, z -1.8..0.2 | south | (13.95, 0.65) | (13.95, -0.1, 0.25) -> south | Rug and the bottom of `door_master_bedroom` dead ahead / wardrobe, dressing table |
| `hide_master_wardrobe` | closet | `master_bedroom` | x 15.55..16.2, z 0.7..1.7 | west | (15.05, 1.2) | (15.9, 1.2, 1.55) -> west | Dressing table, rug / the door (35 degrees left), the bed (right) |

Placement numbers for the builder (the hiding scenes have their origin at the floor centre of the front
face, front = -Z, body behind it; these are the per-instance values of the anchors tech.md 5.6 names):

| Id | Origin = front-face centre (x, z) | Yaw | Stand point: metres in front | Hidden camera: metres behind the front face |
|---|---|---|---|---|
| `hide_utility_locker` | (-2.7, 3.15) | -90 | 0.5 | 0.25 |
| `hide_hall_closet` | (10.7, 2.9) = the hallway face of the wall | 180 | 0.5 | 0.45 |
| `hide_foyer_closet` | (9.25, 5.35) | 180 | 0.5 | 0.35 |
| `hide_child_bed` | (18.95, 2.8) | +90 | 0.45 | 0.20 |
| `hide_child_closet` | (17.05, 5.05) | 0 | 0.5 | 0.35 |
| `hide_master_bed` | (13.95, 0.2) | 180 | 0.45 | 0.30 |
| `hide_master_wardrobe` | (15.55, 1.2) | +90 | 0.5 | 0.35 |

The exit point and the stalker's inspect point are both the stand point (closets and the locker: 0.5 m in
front; beds: 0.45 m), not a general default. Each spot's body is one solid box on its footprint (for
`hide_hall_closet` the box fills the niche): there is no walkable floor inside any of them, and the body
blocks sight, so nothing is seen "going in" through it (brief 6.7).

`hide_foyer_closet` and `door_front` (brief 3.2: 2-3 m apart; tech.md test 10.7.9): from the closet's
stand point to the centre of the front doorway (7.95, 8.3) is **2.77 m** in a straight line; nearest edge
of the closet front to nearest edge of the door leaf 2.88 m; closet front centre to the working spot
(8.45, 7.65) 2.43 m; stand point to working spot 1.97 m of walking, which is the brief's "1.0 s to turn and
walk". (Origin to origin - closet front centre to the door's centre inside the wall - reads 3.22 m and is
not the measure: use the stand point.)

Looks:

| Kind | Build |
|---|---|
| closet | Dark wooden wardrobe box (`closet_body`, double-sided so its inside shows), size = footprint x 2.05 high, one door covering the whole front, material `closet_slats` (horizontal louvres, opaque in the world), knob on the right, hinged left. `hide_hall_closet` is the same door set flush in the hallway wall with a 0.08 frame; `hide_foyer_closet` looks built-in (frame meets the ceiling with a 0.55 blank panel above the door). Door opens 100 degrees for entry/exit and when torn open; eases 15 degrees for peeking |
| locker | Steel locker 0.5 deep x 0.6 wide x 1.9 high, material `metal_locker` (grey-green, rust at the foot; double-sided), three vent slits across the door at y 1.50..1.62, bent handle. Dented. Door opens 100 degrees / 15 for peeking |
| under_bed | Nothing extra: the bed frames already leave a real 0.32 m gap on the open side. A dust-ruffle of shadow: the floor under each bed is a darker decal (P1) |
| View from inside | A full-screen overlay per kind (B6.6) over the hidden camera. While the player is inside, the spot's own front is not drawn for the player's camera, so the slats seen are the overlay's and never both (B6.6) |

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
| `light_study` | (11.65, 6.7, 2.3) | (9.9, 5.7, 1.3) | `off` | 5.0 | 1.2 | #E8D9A0 | Green glass pendant (shade `flat_green`) |

| State | Look |
|---|---|
| `off` | Bulb mesh dull grey (`flat_bulb_off`). Switch nub down |
| `on` | Bulb mesh unshaded (`flat_bulb_on`), light enabled. Switch nub up |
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
| Title glow | on `title_camera` (A3) | Omni, no shadow | 4.5 | 0.5 | #5A6A82 | Only in game state `title` |
| Flashlight, player glow, hand fill, muzzle flash | on the player | | | | | B2.4, B2.5, B5.2, B5.3 |

That is 15 light nodes: 11 in the level (7 bulbs, furnace glow, stair slit, porch light, title glow) and 4 on
the player. Only the flashlight casts shadows.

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

Every hazard except the `dark_zone` is a patch of floor, flush with the floor round it (the stalker walks
straight over them and is heard doing it). `debris_kitchen` includes the two door pieces that lie in it (A2).

## A6. Stalker placement, patrol and scripted moments

Required reading for whoever builds the stalker: the points, routes and standing places below are the
level's half of its behaviour. Rules, speeds and timings are the brief's (2.6, section 6).

### A6.1 Spawn, navigation and named points

| Item | Value |
|---|---|
| Spawn | `nest_point` (1.3, 5.5), cellar floor (y -2.6). State `dormant`: lying curled in the nest, head to the west, not visible to the player before S2 (the cellar cannot be entered) |
| Walkable for it | Every room floor, every threshold strip (A1.5), the stair ramp and landing. NOT: closet/locker interiors and the hall-closet niche (solid bodies), under beds (solid), the porch (no collision at all), `study` while `door_study` is `locked` |
| Navigation | **Baked by code, as tech.md section 6 defines it** (its agent sizes, its settings). This document gives only the level-side facts the bake relies on: every `solid` prop is an obstacle and is at least 0.35 m high; `deco` is never an obstacle; rugs, the nest slab, creaky boards and debris patches are flush floor (it walks straight over hazards and its own steps on them are heard); the stairs are one ramp; nothing walkable lies outside `door_front` |
| Clear widths | Doors 0.9. Cellar aisles 1.4 at their narrowest. No gap between two solids on any route is under 0.9 m. Its body radius is 0.35 (brief), so all are passable |

Named points. Each is a marker node in the level at the position given (y = the floor it stands on), so it
can be nudged in Xogot. A marker's local -Z points the way its "Facing" says (A0, "Front and yaw"). These
are the same ids tech.md's point list carries.

| Point id | (x, z) | Floor y | Room | Facing | Used for |
|---|---|---|---|---|---|
| `player_spawn` | (-1.5, 0.8) | 0 | `utility_room` | South (yaw 180), level gaze | Start of every run: standing, torch on. The washing machine top and `note_01` sit in the lower half of the beam |
| `title_camera` | eye (7.95, 5.5, 1.45) | - | `foyer` | South (yaw 180) at `door_front` | Title screen. A Camera3D with its own light: A3 |
| `nest_point` | (1.3, 5.5) | -2.6 | `cellar` | - | Spawn, S6 destination, and `retreat_point_3` |
| `stair_top_point` | (5.5, 0.55) | -0.2 (on tread 1) | `cellar_stairs` | S2: west (yaw +90), at the door. S6: east (yaw -90), down the flight | **On the stairs side of `door_cellar`**, 0.3 m inside the doorway. S2: it stands here behind the padlocked door for the blows and, once the leaf is gone, in the open doorway until t 7.0. S6: its 3 s pause "at the top of the stairs" |
| `stair_foot_point` | (9.75, 0.55) | -2.6 | `cellar_stairs` (centre of the landing) | - | Foot of the stairs. The brief's "walk from stair foot to tool wall" is measured from here |
| `tool_wall_point` | (1.4, 2.4) | -2.6 | `cellar` | West (yaw +90), at the pegboard | Where the player stands to take the `crowbar` (1.04 m from it, east of the workbench). End of the "stair foot to tool wall" measurement |
| `nest_route_a` | (2.6, 2.3) | -2.6 | `cellar` | - | Waypoint that forces the S6 route along the NORTH aisle in both directions (without it the two aisles differ by only about 0.3 m to the nest, and the shortest path may flip) |
| `bank_point` | (19.0, 4.8) | 0 | `child_bedroom` | East (yaw -90), at the shelf | The floor position of "the bank": the stalker's first target in the quiet case of S2, and where the player stands to smash it |
| `nest_search_1` | (1.5, 2.7) | -2.6 | `cellar` | - | S6 search wander point, by the workbench (2.8 m from `nest_point`) |
| `nest_search_2` | (2.8, 4.6) | -2.6 | `cellar` | - | S6 search wander point, in front of the furnace door (1.75 m) |
| `nest_search_3` | (1.3, 5.5) | -2.6 | `cellar` | - | S6 search wander point, on the nest itself (same spot as `nest_point`) |
| `nest_search_4` | (3.0, 5.4) | -2.6 | `cellar` | - | S6 search wander point, by the bulb crate (1.7 m) |

There is no kitchen-side `breakout_point`: in S2 it stands at `stair_top_point` until t 7.0 (A6.3), and
no code reads any other emerge spot.

### A6.2 Patrol and retreat points

"Floor under it" is what a surface probe finds at the point. Each marker is turned to the yaw given, so
its local -Z is the direction it faces while paused (yaw 0 north, +90 west, 180 south, -90 east: A0).

| Id | Position (x, z) | Level | Floor under it | Yaw | While paused it faces |
|---|---|---|---|---|---|
| `patrol_utility_room_1` | (-1.6, 1.9) | ground | `tile` | +135 | The locker (south-west) |
| `patrol_kitchen_1` | (1.2, 3.3) | ground | `tile` | -45 | North-east, toward the table and `door_cellar` |
| `patrol_living_room_1` | (3.0, 6.3) | ground | `carpet` (the rug) | 180 | South, across the rug |
| `patrol_living_room_2` | (1.4, 8.3) | ground | `carpet` (the rug) | -90 | East, toward the foyer opening |
| `patrol_foyer_1` | (7.95, 6.3) | ground | `wood` | 180 | South, at `door_front`. Not used at menace 3 |
| `patrol_hallway_1` | (7.95, 3.7) | ground | `wood` | -90 | East, down the hallway. Not used at menace 3 |
| `patrol_hallway_2` | (11.4, 3.2) | ground | `wood` | +90 | West (it stands between the hall closet and the glass) |
| `patrol_hallway_3` | (14.9, 3.7) | ground | `wood` | -90 | East, at `door_child_bedroom` |
| `patrol_bathroom_1` | (14.9, 5.9) | ground | `tile` | 180 | South |
| `patrol_child_bedroom_1` | (18.0, 4.1) | ground | `carpet` | -90 | East, between bed and shelf |
| `patrol_master_bedroom_1` | (15.8, -0.7) | ground | `wood` (east of the rug) | -90 | East, at the boarded window where the shutter knocks |
| `patrol_study_1` | (11.6, 6.3) | ground | `wood` | 180 | South, at the desk. Usable only after `study_unlocked` |
| `retreat_point_1` | (-2.5, 0.9) | ground | `tile` | +45 | `utility_room`, facing the north-west corner |
| `retreat_point_2` | (12.3, -0.8) | ground | `wood` | +90 | `master_bedroom`, facing the west wall |
| `retreat_point_3` | = `nest_point` (1.3, 5.5) | cellar | `carpet` (the nest) | +135 | Facing the south-west corner |
| `nest_point` | (1.3, 5.5) | cellar | `carpet` (the nest) | - | - |

No patrol point stands on a creaky board or a debris patch.

**Menace-3 horseshoe (brief 3.2, 6.5).** The ordered list, walked end to end and back again, pausing at
each point; there is no lap and no direction rule:

| Order | Point | Gets there from the previous one | Walking path from the `door_front` working spot (8.45, 7.65) |
|---|---|---|---|
| 1 (east end) | `patrol_hallway_2` (11.4, 3.2) | - | 6.35 m |
| 2 | `patrol_kitchen_1` (1.2, 3.3) | West along the hallway, through `door_kitchen_hall`: 10.5 m | 8.6 m |
| 3 (west end) | `patrol_living_room_2` (1.4, 8.3) | Through the kitchen - living-room opening: 5.2 m | 7.3 m |

One-way length 15.7 m (brief: 12-20). Every listed point is at least 6 m of path from the working spot,
and none has a line of sight to it (walls in between). The route never enters `foyer`, but between points
1 and 2 it walks past the foyer's hallway opening, 3.95 m from the working spot with a clear line to it -
the "nearer" case of the brief's S7 table, which the player hears coming. `patrol_living_room_1` (5.6 m), `patrol_hallway_1` (4.0 m)
and `patrol_foyer_1` are too close to the door and are not on the list.

### A6.3 Scripted moments - where things happen (timings and rules are the brief's S1-S8)

| Sequence | Level direction |
|---|---|
| S1 stirs | Its sounds are placed by sound.md (8.1, 8.2), behind the door on the stairs side. Visible part, at the door: the padlock swings, the `door_cellar` leaf jolts 1 cm toward the kitchen, a few dust specks drop from the door head. If `light_kitchen` is on it dips to 80 % for 0.15 s (P1) |
| S2 breakout (the quiet case: the player made no noise >= 0.30, so the first target is the bank) | Before the first blow it is brought, unseen behind the padlocked door, to `stair_top_point`, facing west. Blows 1 and 2 (t 2.5, 4.0): the leaf jolts 3 cm toward the kitchen; at t 4.0 the leaf shows its split face (A2). Blow 3 (t 5.5): leaf removed, pieces and padlock placed as in A2, `debris_kitchen` appears, 12 splinter specks fly west for 0.4 s. From t 5.5 it is standing in the open doorway at `stair_top_point`: while `light_kitchen` gutters (t 5.5-6.5) anyone looking gets a few strobe glimpses of a tall shape one step down; after the bulb bursts at 6.5 it is a black cut-out. `breakout_stand` plays t 6.0-7.0 and ends on the inhale. From t 7.0 its path to the bank comes out as: through the doorway and over `debris_kitchen` -> (4.4, 0.55) -> (4.4, 3.7) -> `door_kitchen_hall` -> the hallway centre line z 3.7 -> `door_child_bedroom` -> `bank_point` (19.0, 4.8). This is what the navigation gives; it is not a scripted spline. Path lengths: `stair_top_point` to the `door_child_bedroom` doorway 15.1 m (centre of `door_cellar` to centre of `door_child_bedroom`: 14.8 m; requirement >= 13), to `bank_point` 18.2 m. At 2.6 m/s it is in the bedroom doorway at t 12.8 s if both doors stand open and about t 14.8 s if both are closed (one 1.0 s shove each); never before t 12. `light_hallway` (x 10.0) starts dying when it reaches about x 6.0 (t 8.9-9.9) and bursts as it passes underneath (t 10.4-11.4). If the player did make a noise, it goes there instead (brief 2.6) and none of these times apply |
| S3 first inspect | It goes straight to the stand point of the player's spot from the doorway it came in by. Closet/locker: bends until its face is level with the slats, 0.35 m from the door (`inspect_bend`). Bed: stands at the open side with both feet 0.4 m from the bed edge, toes toward the bed (`inspect_stand`); the player sees feet and shins only |
| S5 dark zone | Boxes A and B (A1.4). The grey of the stair slit and the orange of the furnace are the only two things visible from the landing |
| S6 nest return | Pause at `stair_top_point`, facing east down the flight, 3 s: silent and still, only the head ticking. Then down the ramp to `stair_foot_point`, through the opening, round the pressure tank, west along the NORTH aisle to `nest_route_a` (2.6, 2.3) - passing 1.2 m from `tool_wall_point`, where it heard the scrape - then south to `nest_point` (11.9 m from the foot of the stairs). Search wander points, all within 3.5 m of the nest, in this order: `nest_search_1` (1.5, 2.7), `nest_search_2` (2.8, 4.6), `nest_search_3` (1.3, 5.5), `nest_search_4` (3.0, 5.4). At the nest it crouches and paws through the heap (`nest_paw`). It leaves the way it came: `nest_route_a`, north aisle, `stair_foot_point`, `stair_top_point`. The player's intended escape: slip down the west side to the SOUTH aisle as it comes along the north one, wait at the east end of the island, then take the stairs |
| S7 finale | Working spot (8.45, 7.65). Boards come off top first and are tossed to the west wall (A2). The answer (brief S7): wherever it is on the horseshoe it stops, turns its body to face `door_front` (by direction, through the walls) and holds the `listen` pose for 3.0 s (B3.3). When the door drags open the porch light and rain appear (A3) and cold light floods the foyer floor |
| S8 escape | Trigger box on the threshold (A3) |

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
| Carpet red | #5A2A26 | Rug ground |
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

How they are made: by the project's own texture generator, `scenes/tools/build_textures.tscn` (GDScript on
Godot's `Image` class, fixed seed; tech.md section 8). No Python or other outside tool, no photos, no
downloads, no AI image generation. The table below is that generator's brief: one row per PNG, giving its
name (= the file name), its size, what it must show, and how to paint it from rectangles, lines, noise and
the palette of B1.1. The PNGs are written into the project's texture folder and committed, so the game
never runs the generator. 55 world textures, none larger than 128 px on a side. Shared recipe steps: **(n)** per-pixel value noise +/-6-10 %; **(b)** soft blotches
(3-6 random blurred discs multiplied in); **(c)** cracks = 1 px random-walk lines in Soot; **(q)** finish by
snapping every pixel to the nearest of at most 16 colours taken from B1.1 and their 25 % darker / lighter
shades. Textures tile on both axes unless marked "single". No mipmaps, no compression artefacts (import
lossless, see B2.2). "Frames" = side by side in one PNG.

| Name | Size | Shows | Recipe |
|---|---|---|---|
| `floor_wood` | 64x64 | Floorboards, 4 boards across (16 px each) running along V | Board brown, each board shifted +/-10 % value; 1 px Soot gaps; staggered butt joints; 2 nail dots per joint; streak noise along the board; (b)(q) |
| `floor_wood_creaky` | 64x64 | Three cupped, grey, split boards | As above in Pale board greyed 20 %; 2 px black gaps; one diagonal split; light edges, dark middles |
| `floor_tile` | 64x64 | 4x4 checker of 16 px tiles | Tile cream / Tile green; 1 px grout #2B2A26; 3 tiles with (c); one tile missing (Concrete); grime darkening along grout; (n)(q) |
| `floor_carpet` | 64x64 | Dense worn carpet, greyscale (tinted by its material) | Light grey #B4B4B4; strong (n); 4 dark (b); one paler threadbare oval |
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
| `door_cellar` | 64x64, 2 frames of 32x64 | Plank door intact / split, single | 5 vertical planks in Board brown, Z-brace, two iron strap hinges; frame 2 adds a jagged pale split down the middle. The leaf has one face quad mapped to each frame (A2) |
| `door_front` | 32x64 | Six-panel front door, single | Door green, peeling to Board brown, brass letter slot |
| `wood_board` | 64x16 | Raw nailing plank, single | Pale board; saw-mark streaks; 2 dark nail heads each end; one split end |
| `closet_slats` | 32x64 | Louvred door, single | Rot brown frame 3 px; louvres on a 4 px pitch (3 px slat, 1 px Soot gap) |
| `metal_locker` | 32x64 | Locker door, single | Tile green paint; 3 black slits near the top; Rust rising from the bottom and round the slits |
| `metal_rust` | 32x32 | Rusted iron | Rust and #2B2A26 mottle; rivet dots every 16 px |
| `appliance_white` | 32x32 | Yellowed enamel | Enamel; Rust streaks running down; black chips |
| `kitchen_cabinet` | 32x32 | Cabinet front, single | Top 8 rows: drawer front with a brass (Accent brass) pull. Rest: a panelled door in Wallpaper faded paint |
| `fabric_bed` | 32x32 | Mattress ticking | Plaster ground with thin blue-grey stripes; Stain blotches |
| `fabric_blanket` | 32x32 | Woven check, greyscale (tinted by its materials) | 8 px check, (n) |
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
| `cobweb` | 32x32 RGBA | Corner web | Pale grey 1 px lines fanning from one corner with a few cross threads. Every pixel is fully opaque or fully clear (it is drawn alpha-scissor) |
| `debris_glass`, `debris_plaster`, `debris_splinters` | 64x64 RGBA each | The three debris patches | Glass: pale blue-white shards with dark outlines. Plaster: Plaster-coloured chunks and dust. Splinters: Pale board slivers. Ragged alpha edge so the patch has an irregular outline |
| `pickup_atlas` | 32x32, 2x2 atlas | Battery (black + Accent orange), brass, dark iron, cardboard | Flat colours with one highlight row |
| `stalker_skin` | 32x32 | Its hide | Stalker skin with faint lighter vertical streaks (wet), rib lines hinted on one half |
| `stalker_face` | 32x32 | Its face, single | Bone, smooth, slightly darker toward the edge; a hair-thin vertical seam; nothing else |
| `viewmodel_atlas` | 64x32, 4 cells of 16x32 | Sleeve cloth, knit glove, gunmetal, torch body | Dark canvas; fingerless grey glove; blue-black steel with worn edges; yellow with two black bands |
| `muzzle_flash` | 32x32 RGBA | Flash | 6-point irregular star, white core to Furnace orange tips |
| `flashlight_cookie` | 64x64 greyscale | Beam pattern | White disc to 45 % radius, a slightly brighter thin ring at 50 %, then falling to 30 % grey at the rim; two faint darker blotches (dirty lens) |

UI textures are listed in B6.7. Which material uses which texture: B1.3.

### B1.3 Materials

| Rule | Value |
|---|---|
| One shader family | Every world, prop, character and viewmodel surface uses the retro surface shader (B2; tech.md section 8) or its unlit twin. A material = one texture + one tint + flags, nothing else |
| Lighting model | Diffuse only. Specular 0, roughness 1, metallic 0, no normal/roughness/AO maps, no reflections |
| Texel density | Architecture 32 px per metre (a 64 px tile covers 2 m). Props 32-64 px/m. Viewmodels about 128 px/m |
| Architecture UVs | Taken from world position (the `world` flag below), picked by the face's dominant axis, so any wall, floor or ceiling box tiles correctly with one shared material and no per-mesh UV work |
| Prop UVs | Stretch a single texture or atlas cell over each box face; visible stretching is in style |
| Transparency | Alpha-scissor (hard edge) for decals, cobwebs, curtains, debris. Blended alpha only for window glass, rain, the light strip, muzzle flash and falling specks |
| Unshaded | Night gaps, backdrops, furnace grate, lit bulb meshes, light strip, muzzle flash, specks |
| Tints | Variation comes from tinting a shared texture, not from new textures. A tinted use is its own material in the list below |
| Budgets | Whole level under 25 000 triangles; under 12 000 in any view. Stalker under 450. Viewmodels under 350 together. Merge each room's static architecture into few meshes |

**The material list.** One row = one material file; the id is the file name:
`assets/materials/<material_id>.tres`. 85 materials. Nothing else is created: a surface not named anywhere
takes the nearest of these. "Texture" is a B1.2 name; "-" means a flat colour with no texture. Tint
multiplies the texture: `x0.8` = every channel times 0.8, a hex value = that colour.

| Flag | Meaning |
|---|---|
| `world` | UVs from world position at 32 texture pixels per metre (0.5 UV per metre for a 64 px texture, 1.0 for a 32 px one). Where a row says "64 px/m" use twice that |
| `mesh` | The mesh's own UVs: one texture or one atlas cell stretched over each face |
| `grime` | Wall grime gradient of B1.4 between the material's storey heights: y 0 and 2.6 for every ground-floor wall material, y -2.6 and -0.4 for `wall_brick` |
| `unlit` | Unshaded: shows its texture x tint at full strength whatever the light |
| `scissor` | Alpha-scissor at 0.5 (hard edge) |
| `blend` | Blended alpha |
| `add` | Additive |
| `double` | Drawn on both faces (no back-face culling) |
| `view` | Viewmodel rules of B5: vertex snap at 360 rows, minimum brightness 6 %, render layer 14 |

If `scissor` or `blend` is not available for the first playable, draw those materials opaque: decals are P1
anyway, a debris patch then reads as a plain rectangle, and the window glass quad is left out.

| Material id | Texture | Tint | Flags | Used on |
|---|---|---|---|---|
| `floor_wood` | `floor_wood` | - | `world` | Floors of `foyer`, `hallway`, `master_bedroom`, the `living_room` border; the nine `wood` threshold strips |
| `floor_wood_study` | `floor_wood` | x0.8 | `world` | `study` floor |
| `floor_wood_porch` | `floor_wood` | #8A9098 | `world` | Porch floor |
| `floor_wood_creaky` | `floor_wood_creaky` | - | `mesh` | The ten `creaky_board` patches; tread tops 3, 6, 10 |
| `stairs_wood` | `stairs_wood` | - | `mesh` | The other nine tread tops |
| `floor_tile` | `floor_tile` | - | `world` | `kitchen` floor; the two `tile` threshold strips |
| `floor_tile_utility` | `floor_tile` | x0.8 | `world` | `utility_room` floor |
| `floor_tile_bathroom` | `floor_tile` | #A8B4B4 | `world` | `bathroom` floor |
| `floor_carpet_child` | `floor_carpet` | #5A6470 | `world` | `child_bedroom` floor |
| `rug_pattern` | `rug_pattern` | - | `world` | `living_room` rug |
| `rug_pattern_master` | `rug_pattern` | x0.7 | `world` | `master_bedroom` rug |
| `floor_concrete` | `floor_concrete` | - | `world` | `cellar` floor, stair landing, the cellar threshold strip |
| `wall_plaster` | `wall_plaster` | - | `world`, `grime` | Walls: `kitchen`, `bathroom` above y 1.4, `cellar_stairs` above y 0; plaster chunks |
| `wall_plaster_utility` | `wall_plaster` | #C8D0C0 | `world`, `grime` | `utility_room` walls |
| `wall_plaster_study` | `wall_plaster` | x0.7 | `world`, `grime` | `study` walls above y 1.0 |
| `wall_wallpaper_a` | `wall_wallpaper_a` | - | `world`, `grime` | `living_room`, `foyer` walls |
| `wall_wallpaper_a_hall` | `wall_wallpaper_a` | x0.9 | `world`, `grime` | `hallway` walls |
| `wall_wallpaper_b` | `wall_wallpaper_b` | - | `world`, `grime` | `child_bedroom` walls |
| `wall_wallpaper_b_master` | `wall_wallpaper_b` | #C8B8A0 | `world`, `grime` | `master_bedroom` walls |
| `wall_tile` | `wall_tile` | - | `world`, `grime` | `bathroom` walls to y 1.4; `kitchen` band behind the counter |
| `wall_brick` | `wall_brick` | - | `world`, `grime` | `cellar` walls; `cellar_stairs` walls below y 0 |
| `brick_plain` | `wall_brick` | - | `world` | Fireplace surround and chimney breast |
| `wall_wood_panel` | `wall_wood_panel` | - | `world` (64 px/m), `grime` | `study` walls up to y 1.0 |
| `ceiling_plaster` | `ceiling_plaster` | - | `world` | Ceilings of all ground-floor rooms but two; stair shaft ceiling |
| `ceiling_plaster_dark` | `ceiling_plaster` | x0.8 | `world` | `bathroom`, `study` ceilings |
| `ceiling_lath` | `ceiling_lath` | - | `world` | The hole in the `foyer` ceiling |
| `ceiling_joists` | `ceiling_joists` | - | `world` | `cellar` and landing ceilings |
| `trim_wood` | `trim_wood` | - | `world` | Skirting, door and opening trim and reveals, stair risers, porch roof and posts, support post, coal bin, worktop |
| `furniture_wood` | `trim_wood` | - | `mesh` | All dark wooden furniture: tables, chairs, hutch, cabinets, bookcase bodies, nightstands, dresser, dressing table, desk, bed frame, toy chest, rocking horse and chair, coat stand, mantel, workbench |
| `door_panel` | `door_panel` | - | `mesh` | The 5 ordinary door leaves; the `back_door_utility` leaf |
| `door_panel_study` | `door_panel` | x0.55 | `mesh` | `door_study` leaf |
| `door_cellar` | `door_cellar` | - | `mesh` | `door_cellar` leaf (intact and split faces) and its two broken pieces |
| `door_front` | `door_front` | - | `mesh` | `door_front` leaf |
| `wood_board` | `wood_board` | - | `mesh` | Window boards, the three door boards, back-door planks, crates, bulb crate |
| `wood_board_black` | `wood_board` | x0.3 | `mesh` | `child_bedroom` window boards |
| `closet_slats` | `closet_slats` | - | `mesh` | Doors of the four closet-kind hiding spots |
| `closet_body` | `trim_wood` | x0.6 | `mesh`, `double` | Bodies of the closets and the wardrobe, inside and out |
| `metal_locker` | `metal_locker` | - | `mesh`, `double` | `hide_utility_locker`; filing cabinet |
| `metal_rust` | `metal_rust` | - | `mesh` | Water heater, bucket, iron bar, pipes, furnace, flue, pressure tank, shelving racks, child's bed frame, chandelier, handrail stubs, kettle |
| `appliance_white` | `appliance_white` | - | `mesh` | Washing machine, utility sink, stove, fridge, bath, toilet, basin, enamel lamp shade, mug, plates |
| `kitchen_cabinet` | `kitchen_cabinet` | - | `mesh` | Counter fronts, the three kitchen drawer fronts, wall cupboards |
| `light_switch` | `light_switch` | - | `mesh` | The seven switch plates |
| `fabric_bed` | `fabric_bed` | - | `mesh` | Mattresses, pillows |
| `nest_rags` | `fabric_bed` | x0.6 | `world` | Nest slab and rag heaps |
| `fabric_blanket_child` | `fabric_blanket` | #4A5A78 | `mesh` | Child's blanket |
| `fabric_blanket_master` | `fabric_blanket` | #6A5E50 | `mesh` | Master bed blanket |
| `fabric_oilcloth` | `fabric_blanket` | #8A8A63 | `mesh` | Kitchen table top |
| `fabric_sofa` | `fabric_sofa` | - | `mesh` | Sofa, living-room armchair, teddy |
| `fabric_leather` | `fabric_sofa` | #FF9A80 | `mesh` | Study armchair (comes out a dark red-brown, about #2F2315) |
| `fabric_curtain` | `fabric_curtain` | - | `mesh`, `scissor`, `double` | Curtain rags, rotted coat, bath curtain, fringed lamp shade |
| `books` | `books` | - | `mesh` | Bookcase front, bookshelves, loose books |
| `label_tins` | `label_tins` | - | `mesh` | Soap boxes, jars, tins, cartons, shelving faces, newspaper bundles |
| `tool_wall` | `tool_wall` | - | `mesh` | Pegboard |
| `picture_frames` | `picture_frames` | - | `mesh` | Hallway pictures, fallen frame |
| `mirror_cracked` | `mirror_cracked` | - | `mesh` | Foyer mirror, `cabinet_bathroom` front, dressing-table mirror, TV screen |
| `crayon_drawing` | `crayon_drawing` | - | `mesh` | `note_03` on the wall |
| `paper_note` | `paper_note` | - | `mesh`, `double` | The four paper notes |
| `piggy_bank` | `piggy_bank` | - | `mesh` | The bank and its shards |
| `furnace_grate` | `furnace_grate` | - | `mesh`, `unlit` | Furnace fire door |
| `window_glass` | `window_glass` | - | `mesh`, `blend`, `double` | `window_utility` pane |
| `rain_streak` | `rain_streak` | - | `mesh`, `unlit`, `blend`, `double` | Porch rain, streaks on the utility window (both P1) |
| `backdrop_yard` | `backdrop_yard` | - | `mesh`, `unlit` | Behind `window_utility` |
| `backdrop_road` | `backdrop_road` | x0.7 | `mesh`, `unlit` | Beyond the porch |
| `decal_atlas` | `decal_atlas` | - | `mesh`, `scissor` | Every decal quad (one atlas cell each) |
| `cobweb` | `cobweb` | - | `mesh`, `scissor`, `double` | Cobweb quads |
| `debris_glass` | `debris_glass` | - | `mesh`, `scissor` | `debris_hall` |
| `debris_plaster` | `debris_plaster` | - | `mesh`, `scissor` | `debris_foyer` |
| `debris_splinters` | `debris_splinters` | - | `mesh`, `scissor` | `debris_kitchen` |
| `pickup_atlas` | `pickup_atlas` | - | `mesh` | Batteries, rounds, cartridge box, both keys, crowbar, door knobs, deadbolt, padlock and hasp, spent casings |
| `stalker_skin` | `stalker_skin` | - | `mesh` | Its body |
| `stalker_skin_pale` | `stalker_skin` | x1.8 | `mesh` | Its hands, shins and feet |
| `stalker_face` | `stalker_face` | - | `mesh` | The front half of its head |
| `viewmodel_atlas` | `viewmodel_atlas` | - | `mesh`, `view` | Hands, sleeves, pistol and torch in the player's view |
| `viewmodel_atlas_world` | `viewmodel_atlas` | - | `mesh` | The `pistol` pickup lying in its drawer |
| `muzzle_flash` | `muzzle_flash` | - | `mesh`, `unlit`, `add`, `double` | Muzzle flash quads |
| `flat_ink` | - | #050608 | `unlit` | Firebox interior, the stalker's seam, vent slits, any gap that must read as a hole |
| `flat_night` | - | #0E131A | `unlit` | Every night-gap quad behind window boards; the line under `door_front`. The lightning recolours this one material |
| `flat_soot` | - | #1E140E | - | Stove rings, coal heap, lamp arms and cords |
| `flat_bulb_on` | - | #FFE2B0 | `unlit` | Bulb or tube of a fixture that is `on` |
| `flat_bulb_off` | - | #4A4A44 | - | Bulb of a fixture that is `off` or `burst`; dead bulbs |
| `flat_light_strip` | - | #FFC98A at 60 % | `unlit`, `blend` | Light strip under `door_child_bedroom` |
| `flat_lens_on` | - | #FFF1D0 | `unlit`, `view` | Torch lens while the torch is lit |
| `flat_green` | - | #3F6B4A | `double` | `light_study` pendant shade, desk blotter |
| `flat_speck` | - | per speck | `unlit` | Every particle speck (colour set per effect, B4) |
| `flat_spill` | - | #FFC98A at 12 % | `unlit`, `blend` | P2 light-spill decals (B2.3) |

Finishes per room (material ids):

| Room | Walls | Floor | Ceiling |
|---|---|---|---|
| `utility_room` | `wall_plaster_utility` | `floor_tile_utility` | `ceiling_plaster` |
| `kitchen` | `wall_plaster`; P1: `wall_tile` from y 0.9 to 1.5 on the north wall behind the counter and stove | `floor_tile` | `ceiling_plaster` |
| `living_room` | `wall_wallpaper_a` | `floor_wood` + rug `rug_pattern` | `ceiling_plaster` |
| `foyer` | `wall_wallpaper_a` | `floor_wood` | `ceiling_plaster` (P1: + `ceiling_lath` hole) |
| `hallway` (and the outside of its closet niche) | `wall_wallpaper_a_hall` | `floor_wood` | `ceiling_plaster` |
| `bathroom` | `wall_tile` to y 1.4, `wall_plaster` above | `floor_tile_bathroom` | `ceiling_plaster_dark` |
| `child_bedroom` | `wall_wallpaper_b` | `floor_carpet_child` | `ceiling_plaster` |
| `master_bedroom` | `wall_wallpaper_b_master` | `floor_wood` + rug `rug_pattern_master` | `ceiling_plaster` |
| `study` | `wall_wood_panel` to y 1.0, `wall_plaster_study` above | `floor_wood_study` | `ceiling_plaster_dark` |
| `cellar_stairs` | `wall_plaster` above y 0, `wall_brick` below | Tread tops `stairs_wood` (`floor_wood_creaky` on 3, 6, 10), risers `trim_wood`, landing `floor_concrete` | `ceiling_plaster` at y 2.6 over the flight, `ceiling_joists` over the landing |
| `cellar` | `wall_brick` | `floor_concrete` (nest slab `nest_rags`) | `ceiling_joists` |
| porch | - | `floor_wood_porch` | `trim_wood` |

Each room sees its own finish. A wall between two rooms is one collider of the full 0.2 m and two visual
halves, each 0.1 m thick, each with its own room's wall material and on its own room's render layer (B2.3);
where a room has two finishes on one wall (bathroom, study, the kitchen band) the visual half is split at
that height. The inside faces of every doorway and cased opening (the 0.2 m reveal) are lined with
`trim_wood`. All ground-floor rooms: `trim_wood` skirting board 0.12 high x 0.02 proud (P1), and 0.08
door/opening trim.

### B1.4 How grime and decay are shown

| Method | Use |
|---|---|
| In the textures | Stains, cracks, mould and chipped paint are painted into every texture (recipes above). Nothing is clean |
| Wall grime gradient | The shader darkens wall materials (flag `grime`, B1.3) toward the floor and the ceiling: up to 35 % darker in the bottom 0.4 m and the top 0.3 m (by world height within the storey). Sells damp for free |
| Decal quads (P1) | Flat alpha-scissor quads from `decal_atlas`, floated 3 mm off the surface: water rings on ceilings, drip streaks under windows, mould in corners, scrape arcs under doors, claw scratches (nest, kitchen after S2), seep under `door_cellar`. 4-8 per room |
| Geometry that has failed | Doors hung out of true; pictures crooked or fallen; wallpaper strips curling away; a cupboard door on one hinge; ceiling holes showing lath (foyer); ceiling bulge (living room); toppled chairs; a leaning bookcase |
| Things nailed shut | Every window and the two outer doors carry raw pale boards: the newest, palest wood in the house, so they read as recent and deliberate |
| Cobwebs (P1) | `cobweb` quads in upper corners, on the chandelier, on the cellar flue. 2-3 per room |
| Absence | Pale rectangles where pictures and the long gun hung; a missing sofa cushion; dead bulbs; empty drawers |
| Not used | Blood, gore, corpses, writing on walls other than the child's crayon |

## B2. Retro rendering

### B2.1 What a frame goes through

| Step | What happens |
|---|---|
| 1. Low-resolution 3D | The 3D world is drawn at **one third of the reference canvas: 360 rows at 1920 x 1080** (640 x 360 at 16:9, about 780 x 360 on a wide phone; an iPad's taller canvas, 1920 x 1440, gives 640 x 480). How the viewport is sized on a real device is tech.md's business; what the look needs from it is a whole number of device pixels per internal pixel (no uneven columns beating against the dither) and a pixel as close to this size as that allows. No MSAA, FXAA, TAA, glow, SSAO, SSR, volumetric fog or depth of field |
| 2. Surface shader | Vertex snapping, nearest-neighbour textures, diffuse-only lighting, wall grime gradient, fog |
| 3. Colour pass | Still at 360 rows: reduce to 15-bit colour with an ordered dither |
| 4. Upscale | Nearest-neighbour to the screen. Hard square pixels, never blurred |
| 5. HUD | Drawn on top at full screen resolution, not dithered, not snapped (B6) |

### B2.2 Values

Expose every row marked * as an `@export` on one easy-to-find node/resource so the owner can tune on the phone.

| Setting | Value |
|---|---|
| Internal resolution * | 360 rows at the 1080-row reference: one internal pixel = 3 reference pixels (range 240-540 rows) |
| Vertex snapping * | Screen positions snap to a grid of **180 rows** (= 2 internal pixels; same pixel size horizontally). Range 120 (violent) - 360 (subtle). Viewmodels (hands, pistol, torch) snap at 360 rows so they do not swim |
| Affine texture warp * | 0.0 (off). Big wall quads tear badly with it. May be raised to at most 0.25 for flavour |
| Texture filtering | Nearest. Repeat on. No mipmaps, no anisotropy. PNGs imported lossless with "detect 3D" off, so the editor never converts them to compressed/mipmapped |
| Colour depth * | 5 bits per channel (32 levels) |
| Dither * | 4x4 Bayer ordered dither, strength exactly one colour step, fixed pattern locked to internal pixels (not animated). Can be switched off |
| Tonemap | Linear, exposure 1.0 |
| Camera | Vertical FOV 68 degrees, near 0.05 m, far 30 m. Props may be culled beyond 24 m (nothing shows past 18 m, test T3) |
| Background / clear colour | #050608 |
| Fog mode | Exponential (`FOG_MODE_EXPONENTIAL`) |
| Fog density * | 0.045. A lit surface keeps about 80 % at 5 m, 58 % at 12 m, 40 % at 20 m |
| Fog colour | #050608, fog light energy 1.0, sun scatter 0, sky affect 1.0, aerial perspective 0 |
| Fog, if only depth fog can be used | Exponential is the look. Its nearest straight-line match is depth fog from 0 m to 30 m, curve 1.0 (83 % at 5 m, 60 % at 12 m, 33 % at 20 m). Camera far and prop culling stay as in the Camera row whichever fog is used |
| Ambient light * | Source: flat colour #1A2230, energy **0.10**, no sky contribution, no reflected light |
| Shadows | Only the flashlight casts shadows. Hard-edged (lowest filter quality), positional shadow atlas 1024; as the only caster the torch should get a shadow map of 512 px or more. Room bulbs, furnace, glow, muzzle flash: no shadows |
| Light count | 15 light nodes in all (A5.4). At most 2 non-shadow lights reach any one mesh in normal play (its room bulb + the player glow), plus the torch; the muzzle flash is a fourth for 0.08 s. A room light whose room cannot be seen from where the player stands (other storey, or behind closed doors) may be switched off for speed: the look never depends on a light the player cannot see, and its `on` state for the rules is not affected |
| Frame rate | Target 60 fps on an iPhone, never below 30 |
| Brightness option | Slider 0.5x-2.0x (default 1.0) multiplies ambient energy and player-glow energy only (and the title glow, A3). It never changes the torch, bulbs or fog |

### B2.3 Room light layers (stops unshadowed bulbs shining through walls)

| Render layer | Holds |
|---|---|
| 1 `dynamic` | Stalker, doors, drawers, cabinets, pickups, notes, hiding-spot doors, debris that appears, freed boards, particles |
| 2-12 | One per room in this order: `utility_room`, `kitchen`, `living_room`, `foyer`, `hallway`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar_stairs`, `cellar` |
| 13 | Porch and backdrops |
| 14 | Viewmodels (hands, torch, pistol; lighting rules in B5) |
| 15 | The front of the hiding spot the player is inside: left out of the player camera's view (tech.md; B6.6) |

| Rule | Value |
|---|---|
| Room meshes | Floor, ceiling, props and fixtures of a room are on that room's layer only. A wall between two rooms is two visual halves, each on its own room's layer and in its own room's finish (B1.3). Threshold strips and the trim and reveals of doorways are on both rooms' layers |
| Room bulbs, furnace glow, stair slit | Light mask = own room layer + layer 1 |
| Flashlight, player glow, title glow, muzzle flash | Light mask = all layers |
| Consequence | A lit room is seen through its doorway as a bright box, but throws no light onto the next room's floor. That matches the brief's rule that "in a lit room" is decided per room. The one place spill matters is handled by hand: the light strip under `door_child_bedroom` (A2) |
| P2 nicety | For each cased opening and open door of a lit room, a soft warm trapezoid decal (material `flat_spill`) on the neighbouring floor, 1.2 m long |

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

Origin at the floor between the feet. **-Z of the model is its front** (the convention of A0 and tech.md),
+X is its own right, +Y is up. Sizes are width (X) x height (Y) x depth (Z); "forward" = toward -Z.
Limbs are 5- or 6-sided cylinders (1 ring); the head is an 8 x 5 sphere, scaled. About 420 triangles.

| Pivot (parent) | Pivot height / offset | Mesh on it | Size | Material |
|---|---|---|---|---|
| `Hips` (root) | y 0.95 | Pelvis box | 0.24 x 0.14 x 0.14 | `stalker_skin` |
| `Spine` (Hips) | y 1.02 | Abdomen: tapered cylinder | radius 0.10 bottom, 0.085 top, h 0.26; depth scaled x0.7 | `stalker_skin` |
| `Chest` (Spine) | y 1.28 | Ribcage: tapered cylinder, wide end UP | radius 0.11 bottom, 0.20 top, h 0.30; depth scaled x0.5. Rest pose pitched 12 degrees forward | `stalker_skin` (rib half) |
| `Neck` (Chest) | y 1.58, z -0.03 (forward) | Cylinder | radius 0.04, h 0.16, pitched 25 degrees forward | `stalker_skin` |
| `Head` (Neck) | y 1.72, z -0.08 (forward) | Ovoid | 0.17 x 0.28 x 0.21 | Front (-Z) half `stalker_face`, back half `stalker_skin` |
| `Seam` (Head) | On the -Z face of the head, lower two thirds | Black box | 0.004 x 0.16 x 0.02; its width animates up to 0.05 | `flat_ink` |
| `ShoulderL/R` (Chest) | y 1.54, x -0.21 (L) / +0.21 (R) | Upper arm | radius 0.035 to 0.03, length 0.44 | `stalker_skin` |
| `ElbowL/R` | end of upper arm | Forearm | radius 0.03 to 0.022, length 0.44 | `stalker_skin` |
| `WristL/R` | end of forearm | Palm box + 3 fingers + thumb | Palm 0.07 x 0.09 x 0.025; each finger two boxes 0.014 x 0.075 x 0.014 end to end (0.15 long); thumb 0.08 | `stalker_skin_pale` |
| `HipL/R` (Hips) | y 0.93, x -0.09 (L) / +0.09 (R) | Thigh | radius 0.05 to 0.04, length 0.45 | `stalker_skin` |
| `KneeL/R` | y 0.48 | Shin | radius 0.04 to 0.03, length 0.42 | `stalker_skin_pale` |
| `AnkleL/R` | y 0.06 | Foot box | 0.08 x 0.05 x 0.26: toes toward -Z, the heel ends 0.06 behind the ankle (+Z) | `stalker_skin_pale` |

Hanging straight, the fingertips are at y 0.42 (knees are at 0.48). Shins, feet and hands are paler
(`stalker_skin_pale`) on purpose: they are what the player sees from under a bed (feet, shins and twitching fingertips all
sit below the 0.5 m sight line) and they must read in near darkness. It is lit like any other object and
casts a shadow in the torch beam. It never glows.

### B3.3 How it moves

| Rule | Value |
|---|---|
| Pose rate | Limb poses are keyed at **10 poses per second with stepped (no) interpolation**: stop-motion jerk. (The walk-type loops step by footfall instead, see Feet and sound.) The body's travel across the floor stays smooth. This mismatch is the creature's signature |
| Head | Not part of the limb animation: it snaps to a new direction every 0.4-1.2 s (limits per state below). The one exception is `inspect_bend`, where the head moves slowly and smoothly - the only smooth thing it ever does |
| Arms | While walking the arms do NOT swing. They hang, and only the fingers flex. Arms move only with intent (reaching, dragging, grabbing) |
| Feet and sound | **A foot plants on every `stalker_step_*` sound.** How far apart those sounds fall in each state is sound.md 3.2 (its stride table, and its shorter step on the stair ramp); this document sets no stride. Each walk-type loop (`walk`, `walk_alert`, `prowl`, `run`, `flee`) holds exactly two plants, left then right, and its playback is driven by the footsteps, not by a clock: each footstep event carries the loop on by half a cycle, so one plant coincides with each footstep event and the feet never slide, whatever the speed and whatever stride sound.md sets. Within a half cycle the pose still jumps in steps (4 poses) |
| Doorways | Passing any door opening it dips its head 0.15 m and turns its face to the room it is entering (P1) |

Animation set (names are for the animation player; the Technical Director may rename):

| Name | Loop | Length (s, or plants for walk-type loops) | Pose |
|---|---|---|---|
| `sleep_curl` | yes | 4.0 | Curled on its side in the nest, ribs rising and falling. (`dormant`; unseen) |
| `breakout_stand` | no | 1.0 | S2 t 6.0-7.0, at `stair_top_point`: hunched in the doorway, it unfolds as far as the door head allows and its head snaps toward its first target; ends on the inhale |
| `walk` | yes | 2 plants | Hunched 12 degrees, knees soft, arms hanging, head scanning +/-40 degrees |
| `listen` | no | 2.0, last pose held | Freezes mid-step, rises to 2.0 m, head tilts 20 degrees to one side then snaps to face the noise, fingers spread. The last pose is held for as long as the state lasts. The S7 answer is this pose held to 3.0 s with the whole body turned to face `door_front` |
| `walk_alert` | yes | 2 plants | Torso pitched 15 degrees, head locked on its target, forearms lifted 20 degrees |
| `prowl` | yes | 2 plants | Hunched 30 degrees, knees bent (head at 1.7 m), one arm held out sideways with fingertips dragging along the nearest wall or furniture, head sweeping +/-70 degrees |
| `inspect_bend` | no | 0.6 in, hold, 0.5 out | Bends at the waist until the face is at y 1.55, 0.35 m from the slats; one palm flat on the door; head tilts slowly left and right |
| `inspect_stand` | yes | 1.5 | Stands at the bedside, toes turned toward the bed, fingertips twitching at knee height. It shifts its weight from one foot to the other exactly once per inspection, on the one mid-inspect step sound.md 3.2 plays; otherwise both feet stay planted |
| `shove_door` | no | 1.0 | Wind-up 0.3, forearm hits at 0.5 (door flies open here), recover |
| `run` | yes | 2 plants | Pitched 35 degrees, both arms straight out in front with fingers splayed, head fixed on the player, seam open 3 cm |
| `attack_grab` | no | 0.6 | Hands shoot forward to frame the camera; at 0.5 s the face is 0.3 m from the lens and the seam is open 5 cm |
| `tear_open` | no | 1.0 | Closet/locker: hand on the door at 0.4, door ripped to 100 degrees by 0.55, face fills the opening at 0.8. Bed: it drops to all fours and its face comes down to floor level at 0.8. This is the 1.0 s of brief 6.7: it plays in full, and the death sequence (brief 5.5) starts when it ends |
| `stagger` | no | 2.5 | Reels back two steps, spine arched back 40 degrees, both hands clawing at its own face, head whipping side to side every pose; ends in a crouch |
| `flee` | yes | 2 plants | Runs low (head at 1.4 m), one hand slapping the floor every second step, face turned away |
| `cower` | yes | 2.0 | At a retreat point: crouched facing the corner, rocking, hands over its head |
| `nest_paw` | yes | 1.5 | Crouched at the nest, raking through the heap with both hands |

### B3.4 What the player sees, state by state

| State | Seen |
|---|---|
| `dormant` | Nothing. The padlock moves; dust falls |
| `breakout` | Nothing directly (the player is at the far end of the house). If the player has run back to look: from t 5.5 it stands just inside the broken doorway, a tall shape caught in a few strobes of the dying `light_kitchen`; the bulb bursts at 6.5, and it is a black cut-out when it unfolds and inhales at 7.0 |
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

All particles are tiny unshaded square quads (2-3 internal pixels), material `flat_speck`, no textures, no
soft blending. **Nothing is created while the game runs:** every effect is a node that already sits,
switched off, in the scene named under "Home" and is only switched on, moved or restarted. (Home says which
scene should carry it; tech.md owns the node names.)

| Effect | Pri | Where / when | Look | Home |
|---|---|---|---|---|
| Head bob | P0 | Camera, while moving | Vertical 0.02 m per walk step, 0.04 sprint, 0.012 crouch; none while idle | Player scene, camera rig |
| Blow shake | P0 | S2 blows at t 2.5, 4.0, 5.5 | 0.4 degree camera roll, 0.15 s each, felt anywhere in the house | Player scene, camera rig |
| Gunshot recoil | P0 | Each shot | The brief's 3 degree kick (B5.1 for the gun) | Player scene, camera rig |
| Death camera | P0 | Brief 5.5 | Camera is turned to its face in 0.3 s; at 0.9 s hard cut to #000000 (true black, not Ink) | Player scene, camera rig |
| Bulb burst | P0 | A fixture, on `burst` | The 0.05 s flash at 2.5x energy and the bulb-to-stub swap of A5.4 | Ceiling bulb scene |
| Light strip | P0 | Under `door_child_bedroom` (A2) | Shown, flickering or gone with `light_hallway` | `child_bedroom` Props |
| Cellar door remains | P0 | S2 t 5.5 | Leaf pieces, padlock and `debris_kitchen` appear (A2) | Hidden in the level from the start |
| Freed boards | P0 | S7, each board | Tossed to the west wall in 0.4 s (A2) | Front door scene / `foyer` Props |
| Bulb burst specks | P1 | A fixture, on `burst` | 6 white specks fall 0.5 s and vanish at the floor | Ceiling bulb scene |
| Splinter burst | P1 | `door_cellar`, S2 t 5.5 | 12 Pale-board specks thrown west, 0.4 s | Cellar door scene |
| Ceiling dust | P1 | S1 at the cellar door head; V1 in the cellar | 4-6 Plaster specks drifting down 0.8 s | Cellar door scene; for V1 one emitter under `cellar` Props, moved under each overhead footstep |
| Bank burst | P1 | `piggy_bank` smash | 8 pink specks burst outward 0.3 s (the 6 static shards that remain are P0, A4) | Piggy bank scene |
| Board dust | P1 | Each freed board in S7 | 8 Pale-board specks and a 0.2 s puff at both nail ends | Front door scene |
| Door-slam shake | P1 | A door flung open by the stalker within 6 m | 0.3 degree camera roll, 0.1 s | Player scene, camera rig |
| S1 light dip | P1 | Each stir while `light_kitchen` is `on` | Energy to 80 % for 0.15 s | `light_kitchen` bulb |
| Lightning | P1 | A3 | The `flat_night` flash | Level script |
| Rain | P1 | Porch (A3); streaks on `window_utility` | `rain_streak` quads | Porch prop; the window |
| Bullet impact | P1 | B5.3 | 4 Plaster specks + a Soot dot decal; 6 Ink specks on the stalker | Gun scene (one reusable emitter and 4 reusable dot decals) |
| Dust in the beam | P2 | In the torch cone within 3 m of the camera | 12 slow specks at 25 % alpha | Player scene |
| Light spill | P2 | B2.3 | Warm trapezoid decals | Level |

Shakes are small, sharp and never continuous.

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
| Lens | Flat disc: material `flat_lens_on` while the torch is lit; when off it takes the black of the torch head | radius 0.021 |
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

Element positions, sizes and behaviour are the brief's (9.1, 9.2 as revised in v1.1, 9.4). This section is
how they look. All pixel values are for the 1920 x 1080 reference. On other screen shapes nothing is
stretched: the canvas grows (wider on a phone, taller on an iPad: 1920 x 1440) and every element keeps its
reference distance from the edge it belongs to.

| Element | Keeps its distance from |
|---|---|
| Move-stick zone, PEEK, EXIT | The left safe edge and the bottom edge |
| Every round button on the right except PAUSE, with the ammo text, stamina arc and breath ring | The right safe edge and the bottom edge. The brief's "nothing below y 1000" therefore reads "nothing within 80 px of the bottom edge" on every screen |
| PAUSE | The right safe edge and the top edge |
| Battery, carried key items | The left safe edge and the top edge |
| Objective line | The top edge, centred |
| Thought line, tutorial prompt | The bottom edge, centred |
| Centre dot, interaction prompt, hold ring, noise ring; the text and buttons of every screen (B6.4, B6.5) | The screen centre (a y given below is kept as its offset from 540) |

### B6.1 Style

| Rule | Value |
|---|---|
| Colour | One colour, UI white #E8E4D8, on nothing: no panels, boxes or bars during play. Accent red #A32A22 only for "about to fail" (battery under 20 %, breath under 2 s, winded, empty magazine, house-wide noise ring) |
| Line | 3 px outlines, round shapes, flat pictogram icons. No gradients, bevels, drop shadows or glows |
| Opacity | Idle 35 %; active toggle 80 %; pressed 90 % with a 15 % fill and scale 0.94; unavailable 15 %. Appear/disappear with a 0.15 s fade |
| Font | Godot's built-in font, set once in a shared Theme (no font files to import; opens cleanly in Xogot). Headings and buttons in CAPITALS with extra letter spacing; lines and notes in sentence case |
| In-game text | UI white with a 4 px Ink outline at 60 % so it survives over a lit wall; 0.3 s fades |
| Rings, arcs, dots | Drawn by code (no textures), so they stay crisp at any size |
| Icons | 64 x 64 one-colour PNGs (white on transparent, 4 px strokes), drawn by the texture generator (B1.2) from lines, arcs and polygons, shown with nearest filtering |

Text sizes: title 132; "YOU GOT OUT." 96; death line and PAUSED 64; buttons 40; note body 36; ammo 34;
chapter and sub-lines 34; objective, thought, battery count 30; prompts and tutorial 28; small print 24.

### B6.2 HUD elements

| Element | Look |
|---|---|
| Centre dot | Filled 6 px disc at 60 %. Targeting an interactable: becomes a 22 px ring, 3 px line, 80 %. Pistol drawn: a cross of four 10 px arms, 2 px thick, with a 6 px gap in the middle |
| Interaction prompt | Centred at y 630, 28 px. The verb only ("Open / hold: quietly") |
| Hold progress ring | 64 px ring round the centre dot, 5 px line: a 20 % track, filled clockwise from 12 o'clock at 90 % |
| Noise ring | A 3 px ring that grows from 30 px to (30 + 330 x loudness) px across in 0.4 s while fading from 50 % to 0. So a crouch step is a twitch, a slammed door fills a third of the height. Loudness >= 0.85 (house-wide): Accent red, double line |
| Battery | Icon 88 x 40, its top-left corner at (96, 72): outline cell with a terminal nub and 4 segments, one per 25 %. Under 20 %: the last segment turns Accent red and blinks at 2 Hz. Spares: "x 2" in 30 px to its right |
| Carried key items | 48 px icons in a row from (96, 132), 12 px apart, 70 %: `key_study`, `key_front_door`, `crowbar`. Each pops in at scale 1.3 and settles in 0.2 s |
| Ammo | "2 / 2" (magazine / reserve), 34 px, beside FIRE on its left: right-aligned with its right edge at x 1290 (the FIRE ring starts at x 1314), vertically centred on y 820. Magazine number Accent red at 0 |
| Stamina | Arc of radius 52 drawn INSIDE the SPRINT ring (the ring's radius is 62, the icon's 31), 4 px, 60 %, emptying anticlockwise. Its lowest pixel is y 992, so nothing passes y 1000, and it cannot crowd INTERACT. Winded: Accent red, blinking 2 Hz |
| Breath | Ring of radius 112 round HOLD BREATH (centre (1620, 820); lowest pixel y 935), 6 px. Under 2 s left: Accent red, pulsing 4 Hz |
| Objective line | Top centre, y 72, 30 px |
| Thought line | Bottom centre, y 900, 30 px, 85 %. At most 640 px wide; a longer line wraps upward, so it never reaches FIRE or the ammo text |
| Tutorial prompt | Bottom centre, y 968, 28 px, at most 640 px wide, on a rounded Ink pill at 50 % whose lower edge is at y 990 (the only backed text in play). The thought line sits above it, which is how the brief's "above the prompt" is read |
| Vignette | `ui_vignette` over the 3D view at 25 % in play, 70 % while hiding, 85 % and beating (scale 1.00-1.03) while holding breath: one beat on each heartbeat the audio plays if that event is available to the HUD, otherwise a steady 1.5 Hz. tech.md may produce the vignette in its screen pass instead of drawing this texture; the percentages and the dithered, unsmooth falloff are what count |

### B6.3 Touch controls

| Control | Look |
|---|---|
| Move stick | Base: ring of radius 120, 3 px, 25 %. Knob: filled disc of radius 56 at 30 %. Appears under the thumb, fades out 0.15 s after release |
| Look zone | Nothing drawn |
| Round buttons | A ring (3 px, idle 35 %) of the brief's diameter at the brief's centre, with an icon at half the button's diameter. Brief 9.2 (v1.1) centres and diameters, repeated for the artist; the brief wins if they ever differ: INTERACT (1650, 770) 172; FIRE (1400, 820) 172; RELOAD (1610, 560) 124; CROUCH (1786, 938) 124; SPRINT (1560, 938) 124; FLASHLIGHT (1786, 590) 124; PISTOL (1786, 420) 124; PAUSE (1786, 110) 124; PEEK (300, 820) 200; HOLD BREATH (1620, 820) 200; EXIT (150, 600) 124 |
| INTERACT | Icon follows the target: open hand (default, pickups, switches, smash, pry, unlock), door (doors, drawers, cabinets), page (notes, inspect), figure-behind-bars (hiding spots) |
| FIRE | Bullet icon. Ring turns Accent red for 0.1 s on a dry fire |
| RELOAD | Circular arrow. On screen only when the brief says: pistol drawn, magazine not full, reserve above 0 |
| CROUCH | Crouched figure; 80 % while crouched |
| SPRINT | Double chevron; 80 % while sprinting; the stamina arc sits inside its ring (B6.2) |
| FLASHLIGHT | Torch with three rays; 80 % while on; during the 0.5 s swap hold a thin arc (radius 52, inside the ring) fills |
| PISTOL | Pistol side view; 80 % while drawn |
| PAUSE | Two bars, 25 % |
| PEEK (hiding) | Eye icon, 200 px ring |
| HOLD BREATH (hiding) | Lungs icon, 200 px ring with the breath ring outside it. S3 lesson only: it pulses in scale 1.0-1.08 at 1.5 Hz from the moment the one-time "Hold to hold your breath" prompt appears - the stalker comes into the player's room and is within 6 m of the spot, or its search starts with it already in the room - until that inspection ends. Never earlier, and never in a later search |
| EXIT (hiding) | Arrow leaving a bracket. On the LEFT, above PEEK, at (150, 600): the far side of the screen from HOLD BREATH |

### B6.4 Screens

| Screen | Layout |
|---|---|
| Title | Live 3D behind (title camera, A3) under a 30 % Ink wash. "NOT A SOUND" centred at y 330, 132 px, letter spacing 28; every 9-14 s one letter drops to 30 % for 0.1 s, like a failing bulb. A 2 px rule 520 wide at y 420. "Chapter One: The Coyle House" at y 470, 34 px, 70 %. BEGIN at y 640 and OPTIONS at y 740: 40 px text, letter spacing 8, each in a 360 x 84 outline box (2 px, 35 %; 90 % when pressed). "Headphones strongly recommended" at y 976, 26 px, 50 %, with a small headphones icon |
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
| Close hint | "tap to close", 24 px, UI white 50 %, at y 980 |

### B6.6 Views from inside hiding spots

Full-screen overlays (320 x 180 textures stretched with nearest filtering) between the 3D view and the HUD.
The brief's look limits and timings apply; the overlays make the restricted view certain whatever the
geometry does. On a screen that is not 16:9 the overlay is scaled to cover it (cropped, never letterboxed).

| Kind | Normal | While peeking (0.3 s in, 0.2 s out) |
|---|---|---|
| closet | `ui_slats_closet`: Ink bars 14 rows high with 6-row clear gaps between (9 gaps), a 24 px solid frame at each side | The whole overlay slides aside until a clear vertical opening 28 % of the screen width shows on the latch side |
| locker | `ui_slats_locker`: solid Ink except three slits, each 200 x 8 px, centred, at rows 60, 80 and 100 | A clear vertical opening 22 % of the screen width on the latch side |
| under_bed | `ui_underbed`: the top 55 % solid Ink (underside of the bed, two faint board lines) with a ragged blanket fringe along its lower edge; the bottom 45 % clear | The mask lifts until it covers only the top 15 % |

| Rule | Value |
|---|---|
| The spot's own front | While the player is inside a closet or the locker, that spot's door is left out of the player camera's view (render layer 15, B2.3) and the overlay stands in for it, so the slats on screen are always the overlay's and never doubled. Its body stays visible: in the peek opening the player sees the inside of the box (`closet_body`, `metal_locker`, both double-sided) |
| Torn open (`tear_open`, B3.3) | Closet/locker: the overlay is ripped off toward the hinge side in 0.15 s, starting 0.4 s into the animation (hand on the door) and gone at 0.55 s. Bed: the mask lifts clear in 0.15 s from 0.65 s, as the face comes down |
| V4 (P2) | While it stands at the spot during `inspect`, the closet/locker overlay's clear gaps darken by 40 % |

### B6.7 UI textures

| Name | Size | Shows |
|---|---|---|
| `ui_icon_hand`, `_door`, `_page`, `_hide`, `_fire`, `_reload`, `_crouch`, `_sprint`, `_flashlight`, `_pistol`, `_pause`, `_peek`, `_breath`, `_exit`, `_headphones` | 64x64 each | Button pictograms as described in B6.3 |
| `ui_icon_key_study`, `ui_icon_key_front_door`, `ui_icon_crowbar` | 64x64 each | Key with a ribbon loop; key with a square tag; hooked bar |
| `ui_vignette` | 320x180 | Black, transparent in the middle, dithered (not smooth) falloff to 100 % at the corners |
| `ui_paper` | 96x96, nine-patch with 24 px borders | Note paper |
| `ui_slats_closet`, `ui_slats_locker`, `ui_underbed` | 320x180 each | B6.6 |

23 UI textures (18 icons, `ui_paper`, 4 overlays), drawn by the same generator as the world textures (B1.2).

---

# PART C - HAND-OFFS

## C1. Where the sound sources sit

sound.md 9.2 lists 16 positioned emitters by node name and says in words where each one is; this table gives
each its coordinate, one row per emitter, nothing missing and nothing extra. The emitter node goes at the
coordinate, in its room's `Audio` node. Every position is inside its own room's volume (A1.5), which is what
makes its reverb and its muffling behind doors come out right. y is height above the ground floor.

| Emitter (sound.md 9.2) | Room | Position (x, z, y) | Where that is | v1 name, now retired |
|---|---|---|---|---|
| `emit_utility_rain_window` | `utility_room` | (-1.75, 0.05, 1.4) | On the inside of the glass of `window_utility` | `anchor_rain_window` |
| `emit_utility_heater` | `utility_room` | (-0.6, 0.5, 1.0) | Water heater tank | `anchor_water_heater` |
| `emit_kitchen_fridge` | `kitchen` | (0.4, 4.1, 1.0) | Fridge | `anchor_fridge` |
| `emit_kitchen_fridge_shudder` | `kitchen` | (0.4, 4.1, 1.0) | Fridge, the same point | - |
| `emit_kitchen_tap` | `kitchen` | (1.8, 0.3, 1.0) | Sink tap | `anchor_tap_kitchen` |
| `emit_living_chimney` | `living_room` | (0.5, 7.2, 0.8) | Mouth of the fireplace | `anchor_chimney` |
| `emit_foyer_door_wind` | `foyer` | (7.95, 8.1, 1.2) | On the boards of `door_front`, foyer side | `anchor_front_door_wind` |
| `emit_foyer_porch_rain` | `foyer` | (7.95, 8.0, 2.4) | Under the foyer ceiling just inside `door_front`: the rain on the porch roof | `anchor_porch_rain` (was out on the porch) |
| `emit_hallway_settle_a` | `hallway` | (8.85, 3.7, 2.5) | Ceiling, one third of the way from the kitchen end | new |
| `emit_hallway_settle_b` | `hallway` | (12.55, 3.7, 2.5) | Ceiling, two thirds of the way | new |
| `emit_bathroom_tap` | `bathroom` | (13.8, 5.8, 0.95) | Basin tap | `anchor_tap_bathroom` |
| `emit_bathroom_pipes` | `bathroom` | (13.8, 5.8, 1.5) | West wall behind the basin, 0.2 m inside the room | `anchor_pipes` (was on the east wall) |
| `emit_master_shutter` | `master_bedroom` | (16.0, -0.7, 1.5) | East wall at the window, 0.2 m inside the room | `anchor_shutter` (was outside the wall) |
| `emit_cellar_furnace` | `cellar` | (3.35, 3.9, -2.0) | Furnace mouth on its west face, 0.6 above the cellar floor | `anchor_furnace` |
| `emit_cellar_furnace_tick` | `cellar` | (4.0, 3.9, -1.6) | Middle of the furnace body, 1.0 above the cellar floor | new |
| `emit_cellar_drip` | `cellar` | (8.1, 1.4, -2.55) | On the floor at the north wall, under the leaking pipe | `anchor_drip` |

The drip is 1.1 m west of the stair opening, just past the pressure tank, and 1.9 m from `stair_foot_point`
(sound.md's "1.5 m" was written against the v1 foot point; the coordinate here stands). It still "marks the
way back to the stairs". `child_bedroom`, `study` and `cellar_stairs` have no emitters.

Other places sounds are played from:

| Place | Position (x, z, y) | What is played there |
|---|---|---|
| `anchor_cellar_door` | (5.0, 0.55, 1.0), the kitchen face of the door | S2 blows, burst and the hasp rattle only. Dormant breathing and S1 stirs are placed by sound.md 8.1 / 8.2 on the stairs side of the door |
| Dormant breath (sound.md 8.1) | (5.5, 0.55, 0.1) | "0.4 m inside `door_cellar`, stairs side, 0.3 m up" = 0.3 m above `stair_top_point`. In `cellar_stairs`, so the padlocked door dulls it |
| S1 stir (sound.md 8.2) | (5.5, 0.55, -1.6) | "1.6 m below the doorway on the stairs side". In `cellar_stairs`, on the cellar level |
| Padlock and hasp | (5.0, 0.95, 1.15) | The rattle (S1, and when the player tries the door) |
| Padlock at rest | (2.6, 0.66, 0.02) | Where `padlock_skitter` ends: 2.4 m into the kitchen, against the counter foot |
| Bank drop point | (19.3, 4.7, 0.02) | `key_drop`; where `key_study` lies |
| Light fixtures | A5.4 fixture positions | Hum, flicker and burst of each working bulb |
| `anchor_porch_rain` | (7.95, 8.0, 2.4) | Now the node `emit_foyer_porch_rain` of the table above (sound.md 9.2 added it): under the foyer ceiling just inside `door_front`, inside the `foyer` volume. The v1 position out on the porch lay outside every room and is dropped |

## C2. Names this document is the source for

| Kind | Where listed | Note |
|---|---|---|
| Point ids | A6.1, A6.2 | `player_spawn`, `title_camera`, `nest_point`, `stair_top_point`, `stair_foot_point`, `tool_wall_point`, `nest_route_a`, `nest_search_1..4`, `bank_point`, the twelve `patrol_*`, the three `retreat_point_*`. There is no `breakout_point` |
| Hazard instance ids | A5.5 | `creaky_*`, `debris_*` |
| Prop ids | A4 | File names under `scenes/level/props/` |
| Material ids | B1.3 | File names under `assets/materials/` (85) |
| Texture names | B1.2, B6.7 | File names: 55 world textures, none larger than 128 px on a side, and 23 UI textures (18 icons of 64 px, `ui_paper` 96 px, four 320 x 180 overlays). About 1.8 MB uncompressed in all |

Every other id in this document is the brief's and is used exactly as written there.

## C3. What the level needs from the build (for the Technical Director)

1. Interactables, hazards, emitters, points and lights are real nodes in the level scene at these
   coordinates, so they can be nudged in Xogot.
2. Room volumes follow A1.5 (rectangles grown to the wall centre lines, plus the three extra boxes); the
   "ceiling light is on" test and the render-layer rule key off the same rooms.
3. Twelve threshold strips (A1.5) floor the doorways; the porch has no collision; the escape trigger sits
   on the front threshold (A3).
4. Door leaves open one way, to the parked positions of A2, which are chosen so that no open leaf covers a
   switch, a hiding spot, a hazard or another opening.
5. Hiding spots use the per-instance stand point and camera depth of A5.1; each body, and each bed, is
   exactly one solid box.
6. Navigation is tech.md section 6 unchanged; A6.1 lists the level-side facts it relies on. `nest_route_a`,
   `nest_search_1..4` and `bank_point` are registered like the other points; patrol and retreat markers
   carry the yaws of A6.2; the menace-3 list is the horseshoe of A6.2, in that order.
7. Rendering values are B2.2: 360 rows at the reference, exponential fog (or the stated depth-fog
   fallback), shared walls in two visual halves (B1.3).
8. Textures come from the project's own generator from the B1.2 and B6.7 tables; the PNGs are committed.
9. Effects are pre-placed nodes (B4); P1 deco is single quads and boxes in each room's `Props` (A4).

---

# PART D - CHANGES SINCE v1

1. **Stair points (A1.4, A6.1, A6.3).** `stair_top_point` moved from the kitchen (4.5, 0.55) to tread 1 at
   (5.5, 0.55), on the stairs side of `door_cellar`; it is where the stalker stands in S2 and pauses in S6.
   `breakout_point` is deleted: nothing uses it. `stair_foot_point` moved from (9.75, 1.9) to the landing
   (9.75, 0.55): foot to tool wall is 9.6 m (was 8.5 from the old point). New rows for `tool_wall_point`,
   `player_spawn`, `title_camera`, `bank_point`, `nest_route_a` and the four S6 search points
   `nest_search_1..4`.
2. **Menace-3 horseshoe (A6.2).** Replaces the loop and its 50 % reversal: `patrol_hallway_2` -
   `patrol_kitchen_1` - `patrol_living_room_2`. `patrol_hallway_2` moved to (11.4, 3.2) to be clearly past
   6 m. `patrol_master_bedroom_1` moved off the rug to (15.8, -0.7) so every patrol point stands on its
   room's main surface (tech.md test 10.7.10). Every patrol and retreat marker now has a yaw.
3. **Threshold strips and room volumes (A1.5, new).** Twelve strips with surface ids; volumes grown to wall
   centre lines.
4. **Porch and exit (A3).** Porch is visual only; escape trigger moved onto the threshold (z 8.25..8.45).
5. **Title camera (A3).** Drift is a ping-pong glide; it has its own light, `TitleGlow`.
6. **Doors (A2).** Centres added. All leaves park at 90 degrees and open one way; `door_kitchen_hall` now
   opens into the hallway, `door_utility` parks square to its wall. Try-the-door jolts for `door_front` and
   `back_door_utility`.
7. **Props (A4).** Every row has a priority; solid props have prop ids. Nothing a foot can land on is bare
   deco: the nest is a `carpet` floor patch, the bulb pile is a solid crate, the puddle and the books are
   against a wall, the cellar-door pieces lie inside `debris_kitchen`, freed boards stand against the foyer
   wall, the bank shards lie under the shelf, the mop bucket is solid. Counter and stove no longer overlap.
8. **Hiding spots (A5.1).** Front-face origin, yaw, stand-point and camera depths per spot; how the
   closet-to-door distance is measured.
9. **Sound positions (Part C).** One coordinate per sound.md 9.2 emitter (16); two hallway emitters added;
   pipes moved behind the basin, shutter moved inside the room; `anchor_cellar_door` is for the blows, burst
   and rattle only; `anchor_porch_rain` moved inside the foyer and used by `emit_foyer_porch_rain`.
10. **Textures and materials (B1.2, B1.3).** The Python tool is gone: recipes feed the project's GDScript
    generator. `floor_carpet` is greyscale, `cobweb` is hard-edged. New material table (85 ids = file names).
    Shared walls show each room its own finish.
11. **Rendering (B2).** 360 rows stated against the 1080 reference, with iPad numbers; depth-fog fallback;
    culling distances; light count.
12. **Stalker (B3).** Front is -Z, offsets restated. Stride lengths removed: feet plant on sound.md's
    footstep events. `listen` holds 3.0 s for the S7 answer; `breakout_stand` timed.
13. **Effects (B4).** Priority and home scene per effect; nothing created at run time.
14. **UI (B6).** Brief v1.1 touch layout; ammo text left of FIRE; stamina arc inside the SPRINT ring; HOLD
    BREATH pulse only from the S3 prompt to the end of that inspection; vertical anchoring for taller
    screens; hiding overlays replace the spot's own front; two bottom text lines lifted above y 1000.

---

# First review of the joined game - rulings

Written after the first review of the joined game (`docs/reviews/qa1_art.md`, findings ART-01 to ART-18).
Everything above stays as the record of what was first asked. **Where a ruling below differs from the text
above, the ruling wins.** Each one names the lines it replaces and the finding that explains why.

## R1. Player glow and test T1 (replaces the "Player glow" row and the T1 row of B2.4; ART-01, ART-02)

The first values (energy 0.12, range 3.2 m, attenuation 1.5, halved in hiding spots) could not meet T1:
everything past 1 m fell under the smallest step the renderer keeps.

| Item | Value |
|---|---|
| Player glow * | OmniLight on the camera: colour #5A6A82, **energy 0.6, range 5.0 m, attenuation 0.5**, no shadow, no specular. Always on. **Not halved inside hiding spots** (`glow_hiding_factor` 1.0): the mask restricts the view, the eyes do not close |
| Brightness slider | 0.5-2.0. Multiplies ambient energy, player glow energy and title glow energy, and nothing else |
| Title glow | Unchanged: 0.5, range 4.5, attenuation 1.5 |

| Test | Must be true at brightness 1.0 |
|---|---|
| T1 Upstairs, torch off, unlit room | A plaster wall facing the camera has a mean luma (of 255) of 24-40 at 1 m, 14-26 at 2.5 m, 2 or less at 5 m and beyond. Door frames and pale furniture are readable out to 2.5 m; dark wood and dark cloth show as black shapes against the walls. A wall the player leans on (0.3 m) stays under luma 55. In the renderer's frames `02_start_torch_off` and `16_dark_room_torch_off` between 45 % and 92 % of the pixels are under 5 % luma |

The earlier cap "a plaster wall 1 m away is no brighter than about #14171C" is withdrawn (the new figure is
about #20242A). "At 4 m and beyond the screen is black" becomes 5 m.

## R2. Test T3 (replaces the last clause of the T3 row of B2.4)

"At 18 m nothing shows" is withdrawn: no sight line in the house is longer than 14 m. T3 is: the hot spot on
plaster at 3 m is cream-white and not clipped; a door at 12 m is clearly lit.

## R3. Internal resolution on taller screens (replaces "an iPad's taller canvas, 1920 x 1440, gives 640 x 480" in B2.1 row 1)

The 3D world is always 360 rows. On a 1920 x 1440 screen that is 480 x 360, four device pixels to one. Accepted
as built (frame 38).

## R4. Hiding masks are true black (replaces "Ink" in the B6.6 table rows for `ui_slats_closet`, `ui_slats_locker`, `ui_underbed`; ART-03)

Every texel of the three masks that is not fully clear is **#000000**. The two faint board lines of
`ui_underbed` are #0A0C10. Ink (#050608) is lighter than the world's own black and made the mask glow.

## R5. The stalker's head, seam and pale parts (replaces the `Head` and `Seam` rows of B3.2, "the head is an 8 x 5 sphere, scaled. About 420 triangles", the `stalker_skin_pale` row of B1 "x1.8", and "Stalker under 450" in the budgets; ART-04, ART-05, ART-07)

| Item | Value |
|---|---|
| Head | Two domes on the `Head` pivot, each a hemisphere of radius 0.085 and dome height **0.105**, stretched 1.647 vertically: 0.17 wide, 0.28 high, 0.21 deep. Front dome (`stalker_face`) 10 segments x 5 rings; back dome (`stalker_skin`) 10 x 3. Ring counts are odd so that one ring lies on the join |
| Seam | A pivot at the head's centre whose width scale the animation sets, holding two `flat_ink` boxes 0.004 x 0.072 x 0.012 that lie along the face's centre ridge: upper at (0, 0.0344, -0.0950) tilted +11.4 degrees about X, lower at (0, -0.0344, -0.0950) tilted -11.4. They stand 3 mm proud of the face. The seam is 0.14 long, centred on the face. Width 0.004 at rest, 0.03 in `run`, 0.05 in `attack_grab` and `tear_open`; the change is a snap |
| `stalker_skin_pale` | The `stalker_face` texture with tint (0.63, 0.63, 0.63): dirty bone, about #7A766B in full light. Lit, never unshaded |
| Budget | Stalker under **560** triangles |

How it reads in the dark, with no glow of its own: the bone face, the pale hands, shins and feet, and a
black body against walls the player glow now reaches. T5 stands as written.

## R6. Where the face points (adds to the "Head" row of B3.3; replaces "head fixed on the player" in the `run` row; ART-06)

The head no longer inherits the trunk's pitch. Each step the face's forward axis, measured in the world,
points: in `run` and `attack_grab` straight at the player's camera, within 8 degrees; in `tear_open` and
`inspect_bend` straight at the hidden camera of the spot; in `listen`, `breakout_stand`, `inspect_stand`
and `shove_door` level; in `stand`, `walk`, `walk_alert`, `prowl` and `nest_paw` 10 degrees below level;
in `flee`, `stagger`, `cower` and `sleep_curl` as keyed. The neck bends back at most 70 degrees from the
chest line. Yaw ticking is unchanged.

## R7. The grab and the death picture (replaces the `attack_grab` row of B3.3; ART-08, ART-09)

For a standing victim 1.0 m in front of the root. Six keys of 0.1 s.

| Time | Picture |
|---|---|
| 0.0 s | Seam snaps to 5 cm; the face locks on the camera |
| 0.0-0.2 s | Trunk 15 degrees forward; arms reach straight at the victim at chest height |
| 0.2-0.3 s | Trunk 22 degrees; elbows fold, forearms swing up |
| 0.3-0.6 s | Trunk 30 degrees. Held: upper arms 34 degrees forward of straight down, elbows bent 131 degrees; both forearms upright 0.30-0.35 m in front of the lens and 0.21 m either side of it, palms at lens height, fingers up and splayed. Front of the face 0.35-0.45 m from the lens (the earlier 0.3 m is withdrawn) |
| 0.6 s | Death; the pose holds |
| 0.6-0.9 s | The camera is wrenched onto the centre of the visual head (the animated `Head` pivot, not a fixed marker) |
| 0.9-1.5 s | Face centred, 45-60 % of the screen height, seam a black gap down its middle, a forearm and hand standing in each outer quarter. Then black |

## R8. HUD under pause, options and notes (adds to the Pause and Options rows of B6.4 and to B6.5)

While the game is `paused` or `reading`, no HUD element is drawn: status, objective, prompt, reticle, ammo,
thought line, tutorial pill, stamina arc, breath ring. The hiding mask and the vignette stay (ART-10).

## R9. Window boards (replaces "3-6 cm gaps between" in A3)

Three or four planks of 0.15 spread evenly over the window's height; gaps up to 0.20 m. Accepted as built.

## R10. Dust in the beam (replaces the "Dust in the beam" row of B4; ART-11)

Twelve specks of 0.008 m, 25 % strength, born 1.0-3.0 m ahead of the lens and no further from the beam's
axis than 0.30 of their depth; shown only while the torch gives light.

## R11. Pistol rest pose and ammo text (replaces the "Rest pose" row of B5.1 and the position in the "Ammo" row of B6.2; ART-13, ART-14; after the first play-test, both together)

Pistol: muzzle at (0.07, -0.06, 0.28), toed in 10 degrees, rolled 4 degrees inward, level. On screen the
muzzle is about 60 % across and 66 % down and the fist shows from 86 % down. Ammo text: centred on
(1400, 700), above the FIRE ring.

## R12. Key icons (replaces "Key with a ribbon loop; key with a square tag" in B6.7; ART-15)

`ui_icon_key_study`: open ring bow with a ribbon of two strokes 4 px wide, 20 px long.
`ui_icon_key_front_door`: solid square bow 22 x 22 px with no hole, two teeth. Told apart by shape alone.

## R13. Withdrawn and deferred

The dazzle after a shot (B5.3, P2) is withdrawn. Not needed before the first play-test, then in this
order: V2 scratch decals; skirting and door-face trims; the stalker's doorway head dip; deco; porch roof,
posts and steps; kitchen tile band, window reveals, rain streaks on `window_utility` (ART-16).
`wall_brick`: no fleck brighter than #8C8578 or larger than 2 x 2 texels (ART-17).
