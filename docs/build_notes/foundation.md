# Build notes: foundation

Written after the package was built and independently verified (commit cb914db). Read this before coding against foundation classes. The specs in docs/specs stay the source of truth; this file records where the built code differs from them and what the next packages need to know.

## Notes for other packages

- Every subclass of Interactable, DoorBase, LightBase, HidingSpotBase, HazardZone, RoomVolume, RoomOpening, PlayerBase, StalkerBase or SfxEmitter3D that overrides _ready or _exit_tree must call super(): registration with Level and Game happens there.
- Sorting an Array[StringName] in Godot 4.4 does not sort alphabetically. Sort Strings, or use Level.get_points(), which now returns points sorted by id.
- Sfx.get_groups() now works when called normally (in no guaranteed order); Sfx.call(&"get_groups") returns the same names sorted.
- Sfx loads scenes/audio/audio_runtime.tscn as its child inside its own _ready, before Game's _ready has run. The Game object and its signals already exist then, but the backend should not rely on anything Game sets up in _ready. sound_played is emitted before backend.start_voice, so it fires even for a clip the end-state gate refuses.
- Interactable hold progress stays at 1.0 after a hold finishes, until the next hold_begin. While Controls is disabled (any state other than playing), held actions are cancelled with action_cancelled.
- HazardZone and RoomVolume set their own collision layer, mask and monitoring in _ready.
- test_integration expects: scenes/level/house.tscn with a NavigationRegion3D; points bank_point and title_camera (a Camera3D); interactables piggy_bank, door_cellar, door_front and hide_hall_closet.

## Deviations from the spec

- `Sfx.get_groups()` keeps the name tech.md 3.7 requires, but because of the engine name clash the Sfx node also joins one scene group per sound group so that a normal call works. A normal call returns the names in no guaranteed order; `Sfx.call(&"get_groups")` returns them sorted. A spec rename (for example `get_group_ids`) would be cleaner.
- Kept from the builder, beyond the section 3 listings: `Sfx.set_backend()` (lets tests swap the backend); `LookSettings.load_or_default()`; `Main._last_globals` (read by test 13 because headless cannot read shader globals back); `Level.can_stalker_reach` returns true for an empty or unknown room id; switching `Controls.enabled` off cancels held actions (except pause) and zeroes move and look; `PlayerBase.exit_hiding` in the base class does not move the player.
- Test 14 checks the missing-file case through `LookSettings.load_or_default()` with a path that does not exist, instead of deleting `look.tres`.
- The commit trailer uses the attribution line from the session's system instructions (`Claude Opus 5.5`), not the `Claude Fable 5.2` line in the task text. The commit staged everything untracked under P, including 5 generated `.import` files for stalker step sounds (the `.wav` files were already committed by the sound agent).

## Unfinished

- test_integration's stages after boot have never run; they need the other 8 packages' scenes and will probably need adjusting once those exist.
- test_foundation.gd is exactly at gdlint's 1,000-line limit, so any new check means compacting something first.
