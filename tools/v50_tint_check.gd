extends Node
## v50 dev: proxy paint check. godot --path . res://tools/v50_tint_check.tscn
func _ready() -> void:
	run.call_deferred()
func run() -> void:
	for id in ["corolla", "fusion", "c8", "mustang", "gtr35", "hiace"]:
		for pi in [0, 3]:
			var c := Car.new()
			c.setup(id, {"paint": pi}, false)
			add_child(c)
			var px := c.get_node_or_null("Model/Proxy") as MeshInstance3D
			var paint: Color = Save.PAINTS[pi % Save.PAINTS.size()]
			var hit := 0; var tot := 0
			if px and px.mesh:
				for si in px.mesh.get_surface_count():
					var cols = px.mesh.surface_get_arrays(si)[Mesh.ARRAY_COLOR]
					if cols is PackedColorArray:
						for v in cols:
							tot += 1
							if absf(v.h - paint.h) < 0.04 and absf(v.s - paint.s) < 0.15: hit += 1
			print("TINT %s paint=%s proxy=%s painted_verts=%d/%d" % [id, paint.to_html(false), px != null, hit, tot])
			c.free()
	get_tree().quit()
