# Build notes: gun (tech.md 10.6, owner G)

Built, then independently verified and repaired. Specs in docs/specs stay the source of truth.

## What others rely on

- `scenes/gun/pistol.tscn`, root `Pistol` (class `Pistol`, `scripts/gun/pistol.gd`). Seam 1: instance it as a
  child of `Head/Camera/Viewmodel/WeaponMount` with an identity transform (the parent must sit at the camera).
  Nodes: `Meshes` (gun, right hand, sleeve; layer 14 only, no shadow, `viewmodel_atlas`), `Muzzle`,
  `MuzzleFlash/{Light, Sprite}` (`muzzle_flash.gd`), `Casing`, `Impact`, `ImpactDecals/Dot1..4`.
- It finds the player with `Game.player` and uses only `PlayerBase` / `StalkerBase` / autoloads. Input: only
  `Controls.action_pressed` (`pistol`, `fire`, `reload`), handled in the next physics frame.
- Flags: the pistol sets `PFLAG_PISTOL_DRAWN` from the start of the 0.4 s draw to the end of the 0.3 s
  holster, and `PFLAG_RELOADING` for the 2.2 s reload. Magazine: `player.set_magazine` on pickup, each
  shot, each reload and every `Inventory.changed` (so `ammo_changed` carries the current reserve).
- Shot: `Sfx.play_noise(pistol_shot, muzzle, player, 1.0)`, then the hit test, then flash,
  `add_recoil(3, 0.3)` and the casing burst - all in one physics frame. A hit calls
  `Game.stalker.apply_hit(camera_position)` once, right after the shot's noise event.
- Hiding (`is_hiding()` or movement state `hiding`) holsters it at once with no sound and cancels a reload;
  the real player only clears the flags. A new run (`Inventory.reset`) makes it `absent` again.
- Public getters (`get_state`, `get_magazine`, `is_drawn`, `is_reloading`, `can_fire`, `can_reload`,
  `get_last_decal`) and signals (`state_changed`, `fired`, `dry_fired`, `reload_*`) are for tests and the
  owner; other packages should read the PlayerBase flags and signals.

## Sounds (sound.md 5; hooks = Appendix A)

Draw `pistol_draw` EVENT 0.05 pitch 1.0; holster same group EVENT 0.05, pitch 0.88, -3 dB; shot EVENT 1.0 at
the muzzle; `ear_ring` LAYER (`Sfx.play`) 0.05 s later (a ring still playing is stopped and restarted);
casing EVENT 0.06 at the feet 0.5 s later, surface from `SurfaceProbe` (carpet -> `casing_soft`; wood 0.90,
stairs 0.95, concrete / debris 1.00, tile 1.10 -> `casing_hard`); dry fire EVENT 0.10; reload
`reload_mag_out` EVENT 0.25 at t 0, `reload_mag_in` LAYER at 1.2 s, `reload_slide` LAYER at 1.95 s, rounds
moved at 2.2 s. Loudness is passed explicitly from exports holding the brief 6.3 values (identical to
the manifest today). `ear_ring_01` has no file yet (pending ruling): Sfx reports it silent.

## Verification fixes (this pass)

- Draw is refused while sprinting (5.5 "pressed and allowed"; brief 5.4). Holster stays allowed then.
- `Muzzle` now rides on the gun's pose and the flash quads follow it while visible (they stayed at the rest
  point while the gun kicked, drew or tilted).
- Reload pose: drops 0.12 m and tips 40 degrees down (the draw pose) instead of a straight 0.25 m drop;
  still fully below the frame from 0.3 s (tested), back in view at about 1.9 s.
- Four reusable soot dots (`ImpactDecals/Dot1..4`, level_art B4 "4 reusable dot decals"), used in turn,
  hidden on `run_started`; the builder had one.
- Casing speck: the instance sets `scale_amount` 0.12, so the look scene's 0.015 m cube shows as about
  2 px at the ejection port (level_art B5.1 "2 px"); unscaled it rendered as a large yellow square.
- Test extended (176 checks): no draw while sprinting, flash quads and Muzzle at the gun's muzzle, soot dot
  on the wall face, ear ring is not a noise event, gun out of frame mid-reload, partial reload (1 + 8 ->
  4, reserve 5), no reload with a full magazine, casing pitch on tile / concrete / stairs.

## Deviations

- Extra test file `scripts/test/test_gun_player.gd` (PlayerBase stand-in that records `add_recoil`; a
  .tscn cannot use an inner class as a node script). Extra node `ImpactDecals` (not in the 5.5 tree).
- Cooldown is a 0.6 s fire lock inside `ready`, not a separate state; reload and holster are allowed in it.
- The flash quads (0.12 m front quad) reach about 0.33 m from the camera for their 0.05 s, and the draw /
  reload poses (out of frame) go beyond 0.30 m; the 0.30 m rule is tested for the rest pose (gun, hand,
  sleeve). On end states the gun drops a pending casing / ear ring but does not stop a ring already
  playing (the audio runtime's end-state gate owns that).

## Not done / not verified

- P2 dazzle (B5.3: ambient and glow to 50 % for 0.4 s) is not implemented: ambient and glow belong to
  Main / LookSettings and the player.
- Seen only on lavapipe (`tools/render/render_gun.gd`, run like render_player.gd with `--fixed-fps 60`):
  with the real player.tscn the slide shows lower right at about 62 % across / 78 % down, the torch hand
  lower left, nothing covers the centre, no clipping 0.32 m from a wall, the flash lights the whole dark
  room. At the B5.1 rest pose the right hand and grip are below the frame; only the slide is visible.
- Not run in Xogot or on a phone, no listening test; not run with the real stalker or HUD.
