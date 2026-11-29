# v56 Performance Notes (mobile optimization pass)

Baseline measurements (headless audit of the baked city, downtown sample at city center, far=280m):

| Metric | Before v56 | After v56 (low-end path) |
| --- | --- | --- |
| Draw calls downtown | ~7,800 | ~2,800 |
| MultiMesh nodes | 5,044 | ~381 (4,833 merged into 170) |
| Physics rate | 60 Hz | 30 Hz + interpolation |
| Traffic / pedestrians | 26 / 16 | 14 / 8 |
| Scene nodes (booted game) | 12,042 | 7,184 |
| APK size | 393 MB | 353 MB (arm64-only) |
| Static RAM after boot | ~1,031 MB | ~1,003 MB |

## What the game already had

Quality presets (0-3), a `low_end()` detector (RAM < 3.7 GB or Adreno 1xx-5xx /
Mali-T / Mali-G31-G72 / PowerVR), dynamic resolution (0.5-1.0), parked/traffic
car HLOD swap, per-mesh visibility ranges, lamp budget, distance-based traffic
sleep/recycle, VRAM texture compression (ETC2), 512px caps on character textures.

## What v56 added (low-end path only; strong devices untouched)

1. Physics at 30 Hz with `physics/common/physics_interpolation=true`
   (`boot.gd` sets `Engine.physics_ticks_per_second = 30` when `Save.low_end()`).
2. `max_physics_steps_per_frame` 4 -> 2 (no death spiral on hitches).
3. Traffic 26 -> 14, and the low-end traffic pool recycles 5 light models
   (corolla/fusion/hiace/vespa/sonic) so meshes and shaders stay cached.
4. Pedestrians 16 -> 8. Rain particles 700 -> 300.
5. Car HLOD swap distance 22 m -> 13 m (full-detail car bodies only up close).
6. Mesh LOD threshold 8 px -> 14 px; camera far 320 -> 280 m;
   render-scale ceiling 0.62 -> 0.58, dynamic floor 0.5 -> 0.45;
   detail visibility ranges shrunk 0.4x -> 0.32x, min 60 -> 45 m.
7. `_merge_city_multimeshes()`: merges the bake's ~5k scattered
   MultiMeshInstance3D nodes by (mesh, material, range, 150 m grid cell)
   into 170 merged nodes. Preserves per-instance colors and custom data
   (groups with custom data are skipped). Uncapped merged props get a
   140 m range cap on low-end.
8. HUD: money label re-shapes only on change; info label 4x/s
   (Arabic text shaping per frame was a real CPU cost).
9. Boot on low-end preloads only the selected car (was: all 13 vehicles).
10. Dropped armeabi-v7a (both target devices are arm64).

## Known remaining levers (need on-device profiling first)

- City vertex data (~700 MB buffers, 15.5M verts, no LODs in the bake):
  re-bake with ImporterMesh LODs or decimation; or split the city into
  streamable chunks. Biggest single remaining win.
- ~1,085 facade meshes at range 440 m are most of the remaining draws;
  merging them by material is possible but risky (they carry kit metadata).
- Optional 30 fps cap on low-end (matches 30 Hz physics, cuts thermals);
  dynamic-resolution thresholds would need matching changes.
- APK 353 MB: ~80 MB city_baked.scn, ~166 MB compressed textures,
  ~65 MB engine .so, ~50 MB baked cars. People GLB variants ship even
  when unused at runtime.

## Build

GitHub Actions (`.github/workflows/android.yml`): Godot 4.3 headless +
export templates, Android SDK 34, signed with `keys/release.keystore`,
published to the rolling `latest` release:
https://github.com/noorapp10000-web/asphalt/releases/download/latest/Asfalt.apk
