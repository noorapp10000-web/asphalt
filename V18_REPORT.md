# Parking Master Open City — V18 Report

## What was built (real code, baked into assets/city/city_baked.scn)
- scripts/landmarks_v18.gd (new): fire station complex (brick/concrete 2-floor block, 3 sectional red bay doors with glazed top row + motors, caged ladder drill tower, siren/speakers/blinking beacons, brass slide pole in a glazed lobby, lit physical sign "الدفاع المدني - FIRE STATION", asphalt apron with crossed yellow hatching, drains).
- Fuel station: rounded-edge canopy on steel columns with yellow guards, built-in downlights, 4 islands x 2 dual dispensers (LED displays, 92/95/Diesel buttons, nozzles, hoses), LED price pylon, vacuum. Floating FUEL billboard removed.
- Flyover + ramps across park block (4,0): smooth Hermite vertical curves, jersey barriers + handrail, yellow/white markings, cat's eyes, expansion joints, piers with pour joints, double curved lamp posts, retaining walls, transition plates, approach signs. Concave colliders for deck/barriers, boxes for piers.
- Canal corniche: sloped stone banks, wet line, algae toe, granite coping, hedge strip, Arabic pergolas, stone/wood benches, planters, bollard lights. New water shader (green depth gradient, 2 fetches).
- Buildings: brick piers / marble corners / concrete fins / glass curtain walls, AC units with fans, clothes lines, downpipes, roof machine rooms & pipes, lobby intercoms/bells/mailboxes.
- Signs: city._label() no longer creates Label3D. All text is raised TextMesh geometry (Almarai Bold, OFL) on physical plates, merged per chunk (scripts/phys_sign.gd). Sign library road_sign(): stop, speed, no U-turn, mandatory, ramp, bumps, parking, emergency, direction.
- city_kit.gd: text(), sweep(), rrect_poly(), tri_poly(), indexed (welded) meshes.
- tools/bake_city.gd: verifies every landmark exists exactly once, 0 Label3D, canal banks present; fails the bake otherwise.

## Tests run (Godot 4.3, Vulkan Mobile on llvmpipe, Xvfb)
- tools/bake_city.gd: OK, verify passed, Label3D = 0, 19.8 MB bake.
- tests/city_v17_check.gd: 0 failures.
- tests/city_v18_check.gd (new): colliders for deck (y=5.20), barriers, fire station, canopy, canal railing PASS; no duplicates PASS.
- Measured draw calls: spawn 1149, fuel station 1113, flyover 800, fire station 697, corniche 806 (target <1000 NOT met at 2 viewpoints).

## Known open issues for V19
1. Drive test: player car stops at x≈95 at the west ramp mouth (does not climb) — check lip/curb collision at the ramp start.
2. Ramp step 0.134 m per 0.5 m sample (threshold 0.12) at the lip.
3. "baked as one kit mesh" check fails — likely the material_override comparison after bake (identity of ShaderMaterial), not geometry; verify.
4. Draw calls above 1000 at spawn and fuel station.
5. Not tested on a real Android device.
