extends SceneTree
## Offline city baker (run once on desktop after changing the city scripts):
##   godot --path . -s tools/bake_city.gd
## NOTE: needs a real renderer (do not pass --headless: the dummy renderer
## drops mesh data). Generates the whole procedural city once — kit landmarks,
## merged per-chunk meshes, MultiMesh street furniture, all colliders
## (StaticBody3D with box/cylinder + ConcavePolygonShape3D for kit buildings) —
## and saves it to res://assets/city/city_baked.scn. main.gd then loads that
## scene instantly instead of generating the city at start-up.

const OUT := "res://assets/city/city_baked.scn"

func _initialize() -> void:
	call_deferred("run")

func _own(n: Node, root: Node) -> int:
	var c := 0
	for ch in n.get_children():
		ch.owner = root
		c += 1
		if ch.scene_file_path == "":
			c += _own(ch, root)
	return c

const REQUIRED := ["GrandMosque", "HospitalKit", "FireStationV18", "FireStationV18_detail",
	"FuelCanopyV18", "FuelCanopyV18_detail", "PricePylonV18", "FlyoverV18", "FlyoverV18_detail", "V47Terminal",
	# v48 Sayeda Zeinab district (V48PoliceStation replaces PoliceHQ, V48Church replaces V47Church)
	"V48PoliceStation", "V48Church", "V48Square", "V48School", "V48Market", "V48Metro", "V48BankPost",
	"V48GrandMosque", "V48FireStation", "V48Club", "V48Hospital", "V48Cinema", "V48DahabMosque", "V48Zawya", "V48Corniche"]

func _verify(city: Node) -> Array:
	var out := []
	var names := {}
	for ch in city.get_children():
		var nm := String(ch.name)
		names[nm] = int(names.get(nm, 0)) + 1
	for base in REQUIRED:
		if not names.has(base):
			out.append("missing landmark " + base)
		elif names[base] != 1:
			out.append("duplicated landmark %s x%d" % [base, names[base]])
	for base in REQUIRED:
		# Godot renames clashing siblings to e.g. "FlyoverV18@2" / "FlyoverV182"
		for nm in names.keys():
			if String(nm) != base and String(nm).begins_with(base) and String(nm).trim_prefix(base).trim_prefix("@").is_valid_int():
				out.append("duplicate copy of %s (%s)" % [base, nm])
	var l3 := city.find_children("*", "Label3D", true, false)
	if l3.size() > 0:
		out.append("%d floating Label3D nodes in the city" % l3.size())
	var banks := 0
	for nm in names.keys():
		if String(nm).begins_with("CanalBanks_"): banks += 1
	if banks < 10:
		out.append("canal banks missing (%d)" % banks)
	print("BAKE verify landmarks=", REQUIRED.size(), " canal_bank_segments=", banks, " label3d=", l3.size())
	return out


## v49: rebuilds every generated city mesh with Godot's 16-bit vertex
## attribute compression (positions/normals/tangents/UVs) — roughly halves the
## GPU memory of the city so 3 GB phones can hold it. Imported models
## (cars, people) are left untouched.
func _compress_meshes(city: Node) -> Array:
	var done := {}
	var before := 0
	var after := 0
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		if not (mesh is ArrayMesh) or done.has(mesh) or mesh.resource_path != "":
			continue
		done[mesh] = true
		var am := mesh as ArrayMesh
		if am.get_blend_shape_count() > 0:
			continue
		var surfs := []
		var ok := true
		for i in am.get_surface_count():
			var fmt := am.surface_get_format(i)
			if fmt & (Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS) or fmt & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES:
				ok = false
				break
			var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			for c in 4:
				var sh: int = Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS
				flags |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
			surfs.append([am.surface_get_primitive_type(i), am.surface_get_arrays(i), am.surface_get_material(i), am.surface_get_name(i), flags])
		if not ok:
			continue
		before += 1
		var aabb := am.custom_aabb
		am.clear_surfaces()
		for sf in surfs:
			am.add_surface_from_arrays(sf[0], sf[1], [], {}, sf[4])
			var idx := am.get_surface_count() - 1
			am.surface_set_material(idx, sf[2])
			am.surface_set_name(idx, sf[3])
		am.custom_aabb = aabb
		after += 1
	return [before, after]

func run() -> void:
	await process_frame
	# Load after autoload registration: Car relies on the Save singleton.
	var city_script := load("res://scripts/city.gd")
	var t0 := Time.get_ticks_msec()
	var city: Node3D = city_script.new()
	city.name = "City"
	root.add_child(city)
	await process_frame
	print("BAKE generated_ms=", Time.get_ticks_msec() - t0, " landmarks=", city.landmarks.stats, " v18=", city.v18.stats)
	# v18 integrity: every landmark exactly once, no floating Label3D text,
	# static kit meshes and dynamic nodes (cars / lights / areas) separate.
	var problems := _verify(city)
	if city.find_children("Body", "MeshInstance3D", true, false).size() < 10:
		problems.append("parked car bodies missing")
	if not problems.is_empty():
		for pr in problems:
			push_error("BAKE verify: " + pr)
		quit(1)
		return
	city.set_meta("bake_state", city.bake_state())
	if "--no-compress" in OS.get_cmdline_user_args():
		print("BAKE no-compress: audit bake, skipping 16-bit compression")
	else:
		var cm := _compress_meshes(city)
		print("BAKE compressed_meshes=", cm[1])
	var owned := _own(city, city)
	var ps := PackedScene.new()
	var err := ps.pack(city)
	if err != OK:
		push_error("pack failed %d" % err)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/city"))
	var save_flags := ResourceSaver.FLAG_COMPRESS
	if "--no-compress" in OS.get_cmdline_user_args():
		save_flags = ResourceSaver.FLAG_NONE
	err = ResourceSaver.save(ps, OUT, save_flags)
	if err != OK:
		push_error("save failed %d" % err)
		quit(1)
		return
	var f := FileAccess.open(OUT, FileAccess.READ)
	print("BAKE saved ", OUT, " nodes=", owned, " bytes=", f.get_length(), " total_ms=", Time.get_ticks_msec() - t0)
	quit(0)
