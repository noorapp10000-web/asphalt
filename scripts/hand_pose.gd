extends SkeletonModifier3D
## v29 — natural hands. Runs after the animation / seated pose and curls the
## finger chains toward the palm so hands are never flat boards.
## `curl` 0 = open, ~0.3 = relaxed (walking), 1 = fist / gripping the wheel.
## The palm normal is measured once from the rest pose so it is correct for
## both hands of every rig.

const MIT_SIGN := -1.0   # +X bends the mitten fingers toward the palm
var curl := 0.32
var thumb_curl := 0.25
## v55: 0 = the old soft curl; 1 = a real closed fist round a bar / handle
## (knuckles bent ~90 deg, fingertips into the palm, thumb wrapped across the
## fingers instead of sticking out). Used by the microbus door hangers.
var fist := 0.0
var _hands := []
var _ready_ok := false

func _setup() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_hands = hands_of(sk)
	_ready_ok = true

static func hands_of(sk: Skeleton3D) -> Array:
	var _hands := []
	for side in ["Left", "Right"]:
		var h := sk.find_bone(side + "Hand")
		if h < 0:
			continue
		var fingers := []
		for f in ["Index", "Middle", "Ring", "Pinky"]:
			var ch := []
			for k in [1, 2, 3]:
				var b := sk.find_bone("%sHand%s%d" % [side, f, k])
				if b >= 0: ch.append(b)
			if ch.size() > 0: fingers.append(ch)
		var mit := sk.find_bone(side + "Fing1")
		if fingers.is_empty() and mit >= 0:
			_hands.append({"hand": h, "mitten": [mit, sk.find_bone(side + "Fing2")], "sg": float(sk.get_meta("mit_" + side, MIT_SIGN))})
			continue
		if fingers.is_empty():
			continue
		var th := []
		for k in [1, 2, 3]:
			var b := sk.find_bone("%sHandThumb%d" % [side, k])
			if b >= 0: th.append(b)
		var n_local := palm_normal_local(sk, side)
		_hands.append({"hand": h, "n": n_local, "fingers": fingers, "thumb": th})
	return _hands

## v40: palm normal measured from the hand's own joints (works for any rig and
## rest pose): perpendicular to the fingers and the knuckle line, on the side
## the thumb tip is on. Returned in the hand bone's rest frame.
static func palm_normal_local(sk: Skeleton3D, side: String) -> Vector3:
	var h := sk.find_bone(side + "Hand")
	var hr := sk.get_bone_global_rest(h)
	var fallback := (hr.basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var i1 := sk.find_bone(side + "HandIndex1")
	var p1 := sk.find_bone(side + "HandPinky1")
	var m1 := sk.find_bone(side + "HandMiddle1")
	var m3 := sk.find_bone(side + "HandMiddle3")
	var t3 := sk.find_bone(side + "HandThumb3")
	if i1 < 0 or p1 < 0 or m1 < 0:
		return fallback
	var H := hr.origin
	var I := sk.get_bone_global_rest(i1).origin
	var P := sk.get_bone_global_rest(p1).origin
	var M := sk.get_bone_global_rest(m1).origin
	var fd := (M - H).normalized()
	if m3 >= 0:
		fd = (sk.get_bone_global_rest(m3).origin - H).normalized()
	var n := (I - P).cross(fd).normalized()
	if n.length() < 0.5:
		return fallback
	# the curled fingers / thumb sit on the palm side
	if t3 >= 0:
		var T := sk.get_bone_global_rest(t3).origin
		var off := T - H
		off -= fd * off.dot(fd)
		off -= (I - P).normalized() * off.dot((I - P).normalized())
		if off.length() > 1e-4 and off.dot(n) < 0.0:
			n = -n
	return (hr.basis.orthonormalized().inverse() * n).normalized()

func _process_modification() -> void:
	if not _ready_ok:
		_setup()
	var sk := get_skeleton()
	if sk == null or _hands.is_empty():
		return
	apply(sk, _hands, curl, thumb_curl, fist)

## v55: the curl as a plain function, so a pose can also be baked straight
## into the bone poses (the door hangers hold a still pose).
static func apply(sk: Skeleton3D, hands: Array, curl: float, thumb_curl: float, fist: float) -> void:
	for H in hands:
		if H.has("mitten"):
			var sg: float = H.sg
			for k in 2:
				var b: int = H.mitten[k]
				sk.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, sg * minf(curl + 0.25 * fist, 1.2) * (1.25 if k == 0 else 1.45)))
			continue
		var hb: int = H.hand
		var hg := sk.get_bone_global_pose(hb).basis.orthonormalized()
		var n: Vector3 = (hg * H.n).normalized()
		var spread := [0.0, 0.0, 0.06, 0.12]
		var fi := 0
		var fx := clampf(fist, 0.0, 1.0)
		for ch in H.fingers:
			var c := clampf(curl + spread[fi], 0.0, 1.0)
			_curl_chain(sk, ch, hg, n, [1.15 * c + 0.42 * fx, 1.45 * c + 0.22 * fx, 1.0 * c + 0.12 * fx])
			fi += 1
		if H.thumb.size() > 1 and fx > 0.0:
			_thumb_wrap(sk, H, hg, n, fx)
		elif H.thumb.size() > 0:
			var t := thumb_curl
			_curl_chain(sk, H.thumb, hg, n, [0.35 * t, 0.7 * t, 0.8 * t])

static func _curl_chain(sk: Skeleton3D, ch: Array, hand_g: Basis, n: Vector3, angs: Array) -> void:
	var first: int = ch[0]
	var par := sk.get_bone_parent(first)
	var pg := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else hand_g
	for k in ch.size():
		var b: int = ch[k]
		var lq := sk.get_bone_pose_rotation(b)
		var g := (pg * Basis(lq)).orthonormalized()
		var d: Vector3 = g * sk.get_bone_pose_position(ch[k + 1]) if k + 1 < ch.size() else pg * sk.get_bone_pose_position(b)
		if d.length() < 1e-6: d = g.y
		d = d.normalized()
		var axis := d.cross(n)
		if axis.length() < 1e-4:
			pg = g
			continue
		axis = axis.normalized()
		var ang: float = angs[mini(k, angs.size() - 1)]
		var ng := (Basis(axis, ang) * g).orthonormalized()
		sk.set_bone_pose_rotation(b, (pg.inverse() * ng).get_rotation_quaternion())
		pg = ng

## v55: thumb opposed and wrapped over the curled index/middle fingers.
static func _thumb_wrap(sk: Skeleton3D, H: Dictionary, hand_g: Basis, n: Vector3, fx: float) -> void:
	var th: Array = H.thumb
	var t1: int = th[0]
	var t2: int = th[1]
	var tgt_b := -1
	var fingers: Array = H.fingers
	if fingers.size() > 1 and (fingers[1] as Array).size() > 1:
		tgt_b = fingers[1][1]          # middle finger, 2nd phalanx (folded in)
	elif fingers.size() > 0 and (fingers[0] as Array).size() > 1:
		tgt_b = fingers[0][1]
	if tgt_b < 0:
		return
	var p1 := sk.get_bone_global_pose(t1).origin
	var p2 := sk.get_bone_global_pose(t2).origin
	var tgt := sk.get_bone_global_pose(tgt_b).origin
	var d := (p2 - p1).normalized()
	var want := (tgt - p1).normalized()
	if d.length() < 0.5 or want.length() < 0.5:
		return
	var axis := d.cross(want)
	if axis.length() > 1e-4:
		var ang := d.angle_to(want) * 0.85 * fx
		var g1 := sk.get_bone_global_pose(t1).basis.orthonormalized()
		var par := sk.get_bone_parent(t1)
		var pg := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else hand_g
		var ng := (Basis(axis.normalized(), ang) * g1).orthonormalized()
		sk.set_bone_pose_rotation(t1, (pg.inverse() * ng).get_rotation_quaternion())
	# then the two outer joints fold over the fingers
	var rest := th.slice(1)
	var pg2 := sk.get_bone_global_pose(t1).basis.orthonormalized()
	_curl_chain(sk, rest, pg2, n, [0.45 * fx, 0.55 * fx])
