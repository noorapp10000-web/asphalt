extends MultiMeshInstance3D
class_name SkidMarks
## Ring buffer of tyre-mark quads laid on the road when wheels slide.

const MAX := 1600
var _idx := 0
var _count := 0

func _ready() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.26, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.03, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = pm
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func add_segment(a: Vector3, b: Vector3) -> void:
	var d := b - a
	d.y = 0.0
	var l := d.length()
	if l < 0.05 or l > 3.0:
		return
	var z := d / l
	var x := Vector3.UP.cross(z).normalized()
	var basis := Basis(x, Vector3.UP, z * l)
	var mid := (a + b) * 0.5
	mid.y = maxf(mid.y, 0.0) + 0.018 + float(_idx % 7) * 0.0006
	multimesh.set_instance_transform(_idx, Transform3D(basis, mid))
	_idx = (_idx + 1) % MAX
	_count = mini(_count + 1, MAX)
	multimesh.visible_instance_count = _count

func clear() -> void:
	_idx = 0
	_count = 0
	multimesh.visible_instance_count = 0
