class_name FloorSurface
extends StaticBody3D
## A walkable floor body with its surface id (tech.md 3.9, 4.7). Layer `world` (1). A rug is its own
## thin FloorSurface lying on the floor; the stair ramp is `stairs`.

@export_enum("wood", "carpet", "tile", "concrete", "stairs", "debris")
var surface_id: String = "wood"
