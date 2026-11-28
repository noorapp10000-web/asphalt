extends Node
## v46 — life inside the microbus:
##  • 14 seated passengers you can see (front bench + 4 rows)
##  • the sliding door opens at every stop, riders step out / walk in, then
##    it closes again
##  • Egyptian voices: "على جنب هنا يا أسطى" before a stop, the driver's fixed
##    "حاضر، ثانية واحدة أركن على جنب" / fare line, riders asking the fare,
##    and chats between riders while driving.
## Voices play on their own players and never stop or duck the music/radio.

const People := preload("res://scripts/people.gd")
const HandPose := preload("res://scripts/hand_pose.gd")
const VanKit := preload("res://scripts/van_kit.gd")
const VoiceData := preload("res://scripts/micro_voice_data.gd")
const VOICE_DIR := "res://assets/voice/micro/"

var main: Node
var car: Node3D
var busy := false            # a stop sequence is running
var asked_stop := false      # "على جنب هنا" already said for the next stop
var seats: Array = []        # per seat: {} empty or {"node":, "voice":}
var _chat_t := 14.0
var _voice_busy := 0.0
var _rng := RandomNumberGenerator.new()
var _streams := {}
var _flat: AudioStreamPlayer
var _door_sfx: AudioStreamPlayer3D
var _walkers: Array = []
## v53: men hanging on the open door when the van is full (max 2)
var hang: Array = []
const MAX_HANG := 2

func setup(m: Node, c: Node3D) -> void:
	main = m
	_rng.randomize()
	_flat = AudioStreamPlayer.new()
	_flat.volume_db = -3.0
	add_child(_flat)
	attach(c)

func attach(c: Node3D) -> void:
	if c == car:
		return
	clear_all()
	car = c
	seats.clear()
	for p in VanKit.seat_points():
		seats.append({})
	if _door_sfx and is_instance_valid(_door_sfx):
		_door_sfx.queue_free()
	_door_sfx = AudioStreamPlayer3D.new()
	_door_sfx.unit_size = 6.0
	_door_sfx.volume_db = -2.0
	car.add_child(_door_sfx)
	_door_sfx.position = Vector3(-1.0, 1.0, 0.0)
	# dim cabin lamp so the riders are not lost in the dark van
	var lamp := OmniLight3D.new()
	lamp.name = "CabinLamp"
	lamp.light_color = Color(1.0, 0.96, 0.88)
	lamp.light_energy = 0.55
	lamp.omni_range = 2.6
	lamp.shadow_enabled = false
	car.add_child(lamp)
	lamp.position = Vector3(0.0, 1.75, -0.8)

func pax() -> int:
	var n := 0
	for s in seats:
		if not (s as Dictionary).is_empty(): n += 1
	return n

func clear_all() -> void:
	for s in seats:
		var d: Dictionary = s
		if d.has("node") and is_instance_valid(d.node):
			(d.node as Node).queue_free()
	for i in seats.size():
		seats[i] = {}
	for w in _walkers:
		if is_instance_valid(w): (w as Node).queue_free()
	_walkers.clear()
	for h in hang:
		if is_instance_valid(h.node): (h.node as Node).queue_free()
	hang.clear()
	busy = false
	asked_stop = false
	if car and is_instance_valid(car) and "door_lock" in car:
		car.door_lock = 0
	if car and is_instance_valid(car) and car.has_method("set_door"):
		car.set_door(false)

# ------------------------------------------------------------------ voices
func _stream(f: String) -> AudioStream:
	if not _streams.has(f):
		var p := VOICE_DIR + f
		_streams[f] = load(p) if ResourceLoader.exists(p) else null
	return _streams[f]

func _gender(voice: String) -> String:
	return "f" if voice.begins_with("f") else "m"

## Plays one line. Riders' lines come from the matching seated passenger
## (3D, inside the van); the driver is the player, so his voice is flat.
func say(line: Dictionary, from: Node3D = null) -> float:
	var st := _stream(String(line.get("f", "")))
	if st == null:
		return 0.0
	var len := st.get_length()
	if from and is_instance_valid(from):
		var p := AudioStreamPlayer3D.new()
		p.stream = st
		p.unit_size = 5.0
		p.volume_db = 1.0
		p.max_db = 3.0
		from.add_child(p)
		p.position = Vector3(0, 1.1, 0)
		p.play()
		p.finished.connect(p.queue_free)
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = st
		p2.volume_db = -2.0
		add_child(p2)
		p2.play()
		p2.finished.connect(p2.queue_free)
	_voice_busy = maxf(_voice_busy, len + 0.25)
	return len

func _pick(cat: String, voice := "") -> Dictionary:
	var all: Array = VoiceData.PAX.get(cat, [])
	if all.is_empty():
		return {}
	if voice != "":
		var mine := all.filter(func(l): return String(l.v) == voice)
		if not mine.is_empty():
			return mine[_rng.randi() % mine.size()]
		var same := all.filter(func(l): return _gender(String(l.v)) == _gender(voice))
		if not same.is_empty():
			return same[_rng.randi() % same.size()]
	return all[_rng.randi() % all.size()]

func _driver(cat: String) -> float:
	var all: Array = VoiceData.DRIVER.get(cat, [])
	if all.is_empty():
		return 0.0
	return say(all[_rng.randi() % all.size()])

## The seated rider whose voice fits `voice` (same speaker, else same gender).
func _speaker_for(voice: String) -> Node3D:
	var best: Node3D = null
	for s in seats:
		var d: Dictionary = s
		if d.is_empty(): continue
		if String(d.voice) == voice:
			return d.node
		if best == null and _gender(String(d.voice)) == _gender(voice):
			best = d.node
	return best

func _dbg(t: String) -> void:
	if OS.has_environment("PM_DBG"):
		print("MLDBG %.2f %s" % [Time.get_ticks_msec() / 1000.0, t])

func _wait(t: float) -> void:
	if t > 0.0:
		await get_tree().create_timer(t, false).timeout

# ---------------------------------------------------------- seated riders
func _free_seat() -> int:
	var free := []
	for i in seats.size():
		if (seats[i] as Dictionary).is_empty(): free.append(i)
	if free.is_empty():
		return -1
	# rear rows first (like real riders), the front bench last
	var rear := free.filter(func(i): return int(i) >= 2)
	var pool: Array = rear if not rear.is_empty() else free
	return pool[_rng.randi() % pool.size()]

func _seat_rider(i: int, id: String, voice: String) -> void:
	var n := People.make(id)
	car.add_child(n)
	var xf := car.global_transform
	People.pose_seated(n, xf.basis.z.normalized(), xf.basis.y.normalized(), xf.basis.x.normalized() * -1.0)
	var ap := People.anim_player(n)
	if ap: ap.stop()
	var sk := People.skeleton(n)
	var want: Vector3 = VanKit.seat_points()[i]
	if sk:
		var hb := sk.find_bone("Hips")
		if hb >= 0:
			var hip_local := car.global_transform.affine_inverse() * People.bone_world(sk, hb)
			n.position += want - hip_local
	else:
		n.position = want
	seats[i] = {"node": n, "voice": voice}

func _unseat(i: int) -> Dictionary:
	var d: Dictionary = seats[i]
	if d.has("node") and is_instance_valid(d.node):
		(d.node as Node).queue_free()
	seats[i] = {}
	return d

## Fills the van with `n` riders straight away (no walking) — used when a
## save / test starts with people already on board.
func seat_now(n: int) -> void:
	for k in n:
		var i := _free_seat()
		if i < 0: return
		var id := _rand_ped()
		_seat_rider(i, id, _voice_for(id))

func _rand_ped() -> String:
	var ids: Array = People.ped_ids()
	return ids[_rng.randi() % ids.size()]

func _voice_for(id: String) -> String:
	var g := "f" if id.begins_with("f") else "m"
	var vs: Array = VoiceData.VOICES.filter(func(v): return String(v).begins_with(g))
	return vs[_rng.randi() % vs.size()] if not vs.is_empty() else "m1"

# ------------------------------------------------------------ the stop
func door_world(out := 0.0) -> Vector3:
	var p := car.global_transform * Vector3(-1.05 - out, 0.0, 0.0)
	return _ground(p)

func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 3.0, 1)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit.position
	p.y = car.global_position.y
	return p

## Called every frame on the way to a stop. ~60 m before it a rider who is
## getting off asks the driver to pull over, and the driver answers.
func approaching(d: float, will_alight: bool) -> void:
	if busy or asked_stop or not will_alight or pax() == 0:
		return
	if d < 70.0 and d > 12.0 and _voice_busy <= 0.0:
		asked_stop = true
		_ask_stop()

func _ask_stop() -> void:
	var occ := []
	for s in seats:
		if not (s as Dictionary).is_empty(): occ.append(s)
	if occ.is_empty():
		return
	var who: Dictionary = occ[_rng.randi() % occ.size()]
	var line := _pick("stop", String(who.voice))
	var t := say(line, who.node)
	await _wait(t + 0.35)
	_driver("ok_stop")

## Runs a full stop: door opens, `off` riders get out and walk away, `on`
## riders walk in and pay, the driver calls the fare, door closes.
## `pay` is called once per rider who boards. Returns how many got on.
func run_stop(off: int, on: int, pay: Callable) -> int:
	busy = true
	asked_stop = false
	var boarded := 0
	# people waiting on the kerb, beside the door
	var waiting := []
	for k in on:
		var id := _rand_ped()
		var w := People.make(id)
		main.add_child(w)
		var side := Vector3(-2.1 - _rng.randf() * 0.9, 0.0, -1.3 + _rng.randf() * 2.8)
		w.global_position = _ground(car.global_transform * side)
		w.look_at(w.global_position + (car.global_position - w.global_position) * Vector3(1, 0, 1), Vector3.UP, true)
		People.play_idle(w)
		_walkers.append(w)
		waiting.append([w, id])
	if _door_sfx:
		_door_sfx.stream = _stream("sfx_door_open.ogg")
		if _door_sfx.stream: _door_sfx.play()
	await _wait(car.set_door(true))
	if off == 0 and _rng.randf() < 0.45:
		_driver("misc")
	# riders get off one by one
	var occupied := []
	for i in seats.size():
		if not (seats[i] as Dictionary).is_empty(): occupied.append(i)
	occupied.shuffle()
	for k in mini(off, occupied.size()):
		if not _still():
			break
		var d := _unseat(occupied[k])
		if k == 0 and _rng.randf() < 0.6:
			say(_pick("thanks", String(d.get("voice", "m1"))), car)
		_walk_off(String(d.get("voice", "m1")).begins_with("f"))
		await _wait(0.85)
	# riders get on
	var asked := false
	for e in waiting:
		if not _still():
			break
		var w: Node3D = e[0]
		if not is_instance_valid(w):
			continue
		await _walk(w, door_world(0.35), 1.35)
		if not is_instance_valid(w) or not _still():
			break
		var i := _free_seat()
		if i < 0:
			break
		_walkers.erase(w)
		w.queue_free()
		var id: String = e[1]
		var voice := _voice_for(id)
		_seat_rider(i, id, voice)
		boarded += 1
		pay.call()
		if not asked and _rng.randf() < 0.75:
			asked = true
			var t := say(_pick("fare_q", voice), seats[i].node)
			await _wait(t + 0.25)
			_driver("fare")
		elif _rng.randf() < 0.35:
			say(_pick("board", voice), seats[i].node)
	if boarded > 0 and not asked:
		_driver("fare")
	# whoever did not make it walks away
	for w in _walkers.duplicate():
		if is_instance_valid(w) and w.get_parent() == main and not w.has_meta("leaving"):
			_wander(w)
	await _wait(0.6)
	if _door_sfx:
		_door_sfx.stream = _stream("sfx_door_close.ogg")
		if _door_sfx.stream: _door_sfx.play()
	await _wait(car.set_door(false))
	busy = false
	_chat_t = _rng.randf_range(8.0, 16.0)
	return boarded

func _still() -> bool:
	return car and is_instance_valid(car) and float(car.get("speed_kmh")) < 6.0

func _walk(w: Node3D, to: Vector3, speed: float) -> void:
	var from := w.global_position
	var d := from.distance_to(to)
	if d < 0.05:
		return
	w.look_at(w.global_position + (to - from) * Vector3(1, 0, 1), Vector3.UP, true)
	People.play_walk(w, speed)
	var tw := create_tween()
	tw.tween_property(w, "global_position", to, d / speed)
	await tw.finished
	if is_instance_valid(w):
		People.play_idle(w)

func _walk_off(female: bool) -> void:
	var ids: Array = People.ped_ids().filter(func(x): return String(x).begins_with("f") == female)
	var id: String = ids[_rng.randi() % ids.size()] if not ids.is_empty() else _rand_ped()
	var w := People.make(id)
	main.add_child(w)
	_walkers.append(w)
	w.global_position = door_world(0.3)
	_wander(w)

func _wander(w: Node3D) -> void:
	w.set_meta("leaving", true)
	var away := car.global_transform * Vector3(-4.5, 0.0, _rng.randf_range(-6.0, 6.0))
	await _walk(w, _ground(away), 1.3)
	if is_instance_valid(w):
		var far := _ground(car.global_transform * Vector3(-5.0, 0.0, _rng.randf_range(-25.0, 25.0)))
		await _walk(w, far, 1.3)
	if is_instance_valid(w):
		_walkers.erase(w)
		w.queue_free()

# ------------------------------------------------------- life on the road
func tick(dt: float) -> void:
	_voice_busy = maxf(_voice_busy - dt, 0.0)
	if busy or car == null or not is_instance_valid(car):
		return
	_chat_t -= dt
	if _chat_t > 0.0 or _voice_busy > 0.0:
		return
	_chat_t = _rng.randf_range(16.0, 32.0)
	var n := pax()
	if n == 0:
		return
	var r := _rng.randf()
	if n >= 2 and r < 0.55 and not VoiceData.CONVOS.is_empty():
		_play_convo(VoiceData.CONVOS[_rng.randi() % VoiceData.CONVOS.size()])
	elif r < 0.75 and float(car.get("speed_kmh")) > 45.0:
		say(_pick("slow"), _any_rider())
	else:
		var cat: String = ["phone", "chat", "misc"][_rng.randi() % 3]
		var l := _pick(cat)
		if not l.is_empty():
			say(l, _speaker_for(String(l.v)))

func _any_rider() -> Node3D:
	for s in seats:
		if not (s as Dictionary).is_empty(): return s.node
	return null

func _play_convo(c: Array) -> void:
	for l in c:
		if busy:
			return
		var line: Dictionary = l
		var t: float
		if String(line.v) == "driver":
			t = say(line)
		else:
			t = say(line, _speaker_for(String(line.v)))
		await _wait(t + 0.3)


# ================================================================ v53 line
## Total people on board (seated + hanging on the door).
func total() -> int:
	return pax() + hang.size()

## v54: metres a rider has ridden since boarding. A tiny step BACK (the van
## rolls back / the projection jitters by a millimetre) used to wrap around to
## almost a whole lap -> everybody "wanted off" at the stop they boarded.
static func _ridden(s_now: float, bs: float, L: float) -> float:
	var r := fposmod(s_now - bs, L)
	return 0.0 if r > L - 60.0 else r

## Riders (seat index or "h<k>") whose own stop is close / already passed.
func wanting_off(s_now: float, L: float, margin := 45.0) -> Array:
	var out := []
	for i in seats.size():
		var d: Dictionary = seats[i]
		if d.has("ride") and _ridden(s_now, float(d.bs), L) >= float(d.ride) - margin:
			out.append(i)
	for k in hang.size():
		var h: Dictionary = hang[k]
		if _ridden(s_now, float(h.bs), L) >= float(h.ride) - margin:
			out.append("h%d" % k)
	return out

## ~80 m before a rider's stop, he / she asks the driver to pull over.
func line_tick(s_now: float, L: float) -> void:
	if busy or _voice_busy > 0.0:
		return
	for i in seats.size():
		var d: Dictionary = seats[i]
		if d.has("ride") and not d.get("asked", false) and _ridden(s_now, float(d.bs), L) >= float(d.ride) - 90.0:
			d.asked = true
			var t := say(_pick("stop", String(d.voice)), d.node)
			await _wait(t + 0.35)
			_driver("ok_stop")
			return

func _give_ride(d: Dictionary, s_now: float, L: float) -> void:
	d.bs = s_now
	# v54: every rider has a different stop -- short hops to most of the line
	d.ride = minf(_rng.randf_range(160.0, maxf(L * 0.85, 400.0)), L - 90.0)
	d.asked = false

## v54 -- the real Egyptian "تشعلق" on a HiAce door:
##  • both feet (or one, the other leg hanging) on the door STEP, toes in;
##  • back to the street, chest to the van, the whole body OUTSIDE the van
##    side and leaning out a little -- the head is beside the roof line,
##    never inside the roof;
##  • one hand hooked over the top of the door frame, the other gripping the
##    front pillar (front man) or the edge of the open sliding door (rear man);
##  • face turned to the road ahead.
## Two men max: the first takes the front half of the opening, a second one
## squeezes in beside him on the rear half.
const STEP_Y := 0.40          # top of the door step (body space)
const STEP_X := -0.92         # where the feet stand on the step
const FRAME_TOP := 1.84       # top edge of the door opening
const FRAME_X := -0.90        # inner lip of the frame
const OPEN_FRONT := 0.69      # front edge (B-pillar) of the opening
const HIP_X := -1.24          # hips outside the van side (skin ~ -0.95)
const HEADER_X := -0.805       # v55: under the door header (outer face -0.84, inner lip -0.79)
const HANG_Z := [0.42, -0.12]

static func _twist(sk: Skeleton3D, b: int, axis_world: Vector3, ang: float) -> void:
	if b < 0:
		return
	var S := sk.global_transform.basis.orthonormalized()
	var ax := (S.inverse() * axis_world).normalized()
	var gp := sk.get_bone_global_pose(b)
	var ng := Basis(ax, ang) * gp.basis
	var par := sk.get_bone_parent(b)
	var pb := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
	sk.set_bone_pose_rotation(b, (pb.orthonormalized().inverse() * ng.orthonormalized()).get_rotation_quaternion())
	sk.force_update_all_bone_transforms()

func _hand_on(sk: Skeleton3D, side: String, palm: Vector3, fdir: Vector3, palm_to: Vector3, elbow: Vector3) -> void:
	var f := fdir.normalized()
	People.reach(sk, side, palm - f * 0.075, elbow)
	People.orient_hand(sk, side, f, palm_to)
	if OS.get_cmdline_user_args().has("--dbg") or OS.has_environment("PM_DBG"):
		var w := People.bone_world(sk, sk.find_bone(side + "Hand"))
		var m := People.bone_world(sk, sk.find_bone(side + "HandMiddle1"))
		print("HANDON %s miss=%.3f fdir_err=%.1f" % [side, w.distance_to(palm - f * 0.075), rad_to_deg((m - w).angle_to(f))])

func _hang_rider(k: int, id: String) -> Node3D:
	var n := People.make(id)
	car.add_child(n)
	var ap := People.anim_player(n)
	if ap:
		ap.stop()
		ap.active = false
	var z: float = HANG_Z[mini(k, HANG_Z.size() - 1)]
	# chest to the van (+X), back to the street
	n.transform = Transform3D(Basis.looking_at(Vector3(1, 0, 0), Vector3.UP, true), Vector3(HIP_X, 0.0, z))
	var sk := People.skeleton(n)
	if sk == null:
		return n
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()
	var xf := car.global_transform
	var ixf := xf.affine_inverse()
	var up := xf.basis.y.normalized()
	var inw := xf.basis.x.normalized()      # into the van
	var outw := -inw                        # out over the street
	var fwd := xf.basis.z.normalized()      # direction of travel
	var B := func(nm: String) -> int: return sk.find_bone(nm)
	# this person's leg -> hip height that puts the feet on the step
	var hip0: Vector3 = ixf * People.bone_world(sk, B.call("Hips"))
	var knee0: Vector3 = ixf * People.bone_world(sk, B.call("LeftLeg"))
	var ank0: Vector3 = ixf * People.bone_world(sk, B.call("LeftFoot"))
	var uleg0: Vector3 = ixf * People.bone_world(sk, B.call("LeftUpLeg"))
	var leg := uleg0.distance_to(knee0) + knee0.distance_to(ank0)
	var ankle_h := clampf(ank0.y - (n.position.y), 0.05, 0.14)
	var ank_y := STEP_Y + ankle_h
	# v55: hips further out and a little lower (knees soft) -- he HANGS on
	# his arms, he is not standing beside the van
	var hip_x := HIP_X - (0.04 if k == 0 else 0.01)
	var dx := absf(hip_x - STEP_X)
	var hy := ank_y + sqrt(maxf(pow(leg * 0.90, 2.0) - dx * dx, 0.25)) + (hip0.y - uleg0.y)
	n.position += Vector3(hip_x, hy, z) - hip0
	sk.force_update_all_bone_transforms()
	# back: one straight line from the step out over the street (11-14 deg),
	# the upper back curls back toward the van a little (pulling on the arms)
	var lean := deg_to_rad(14.0 if k == 0 else 11.0)
	var chain := []
	var cur: int = B.call("neck")
	while cur >= 0:
		chain.push_front(cur)
		if cur == B.call("Hips"): break
		cur = sk.get_bone_parent(cur)
	for c in range(1, chain.size() - 1):
		var t := float(c) / maxf(chain.size() - 2, 1)
		var l2 := lean * (1.15 - 0.55 * t)
		People.aim_bone(sk, chain[c], chain[c + 1], (up * cos(l2) + outw * sin(l2)).normalized())
	# chest turned a little toward the road ahead (the hand on the pillar)
	if chain.size() > 2:
		_twist(sk, chain[chain.size() - 2], up, deg_to_rad(16.0 if k == 0 else 8.0))
	People.aim_bone(sk, B.call("neck"), B.call("Head"), (up + inw * 0.10).normalized())
	People.aim_bone(sk, B.call("Head"), B.call("head_end"), (up + inw * 0.05).normalized())
	# eyes on the road ahead (front man more, the rear man looks past him)
	var look := deg_to_rad(-55.0 if k == 0 else -38.0)
	_twist(sk, B.call("neck"), up, look * 0.45)
	_twist(sk, B.call("Head"), up, look * 0.55)
	# legs
	if k == 0:
		# both feet on the step: inner foot square, the front foot on the
		# step's front corner turned out a little; knees soft toward the van
		People.reach_leg(sk, "Left", xf * Vector3(STEP_X + 0.02, ank_y, z - 0.10), (inw + up * 0.30 - fwd * 0.10).normalized(), (inw - up * 0.10 - fwd * 0.05).normalized())
		People.reach_leg(sk, "Right", xf * Vector3(STEP_X - 0.02, ank_y, z + 0.15), (inw + up * 0.30 + fwd * 0.25).normalized(), (inw * 0.8 + fwd * 0.45 - up * 0.10).normalized())
	else:
		# inner foot on the step; the outer leg hangs free over the street,
		# knee bent, foot back and down (nothing under it)
		People.reach_leg(sk, "Right", xf * Vector3(STEP_X, ank_y, z + 0.09), (inw + up * 0.35).normalized(), (inw - up * 0.12 + fwd * 0.1).normalized())
		People.reach_leg(sk, "Left", xf * Vector3(hip_x - 0.02, ank_y + 0.06, z - 0.30), (inw * 0.85 + up * 0.35 - fwd * 0.15).normalized(), (inw * 0.15 - up * 0.9 - fwd * 0.2).normalized())
	# hands
	if k == 0:
		# right: wrapped round the B-pillar edge of the opening (fingers
		# behind the pillar trim)   •   left: under the door-frame header,
		# palm up, fingers hooked round its inner lip
		_hand_on(sk, "Right", xf * Vector3(FRAME_X - 0.005, 1.36, OPEN_FRONT - 0.035), inw + up * 0.05, fwd, outw * 0.55 - up * 0.65 + fwd * 0.4)
		_hand_on(sk, "Left", xf * Vector3(HEADER_X, FRAME_TOP - 0.045, z - 0.10), inw + up * 0.15, up, outw * 0.6 - up * 0.6 - fwd * 0.3)
	else:
		# right: frame top beside the first man   •   left: wrapped round the
		# leading edge of the open sliding door
		var door_edge: float = 0.707 - Car.DOOR_TRAVEL + 0.02
		_hand_on(sk, "Right", xf * Vector3(HEADER_X, FRAME_TOP - 0.045, z + 0.14), inw + up * 0.15, up, outw * 0.6 - up * 0.6 + fwd * 0.3)
		_hand_on(sk, "Left", xf * Vector3(-0.975, 1.30, door_edge), inw + fwd * 0.15, -fwd, outw * 0.55 - up * 0.65 - fwd * 0.4)
	People.set_grip(n, 1.0, 1.0, 1.0)
	# v55: bake the closed fists straight into the (still) pose
	var hpm = n.get_meta("hands", null)
	if hpm:
		hpm.active = false
		HandPose.apply(sk, HandPose.hands_of(sk), 1.0, 1.0, 1.0)
		sk.force_update_all_bone_transforms()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	n.set_meta("hang_k", k)
	return n

## The door stays open while anybody hangs on it.
func _lock() -> void:
	if car and is_instance_valid(car) and "door_lock" in car:
		car.door_lock = hang.size()
		if not hang.is_empty() and car.door_open < 0.99:
			car.set_door(true)

func _rehang() -> void:
	for k in hang.size():
		var h: Dictionary = hang[k]
		if is_instance_valid(h.node): (h.node as Node).queue_free()
		h.node = _hang_rider(k, String(h.id))
	_lock()

## Full kerb stop on the line: the door opens (if it is not already open
## for the hangers), riders whose stop it is get off, then the people of
## `group` walk over -- they sit down, or (men only, van full) hang on the
## door, max 2. Calls `pay` per new rider. Returns [boarded, left_behind_nodes].
func run_line_stop(off_list: Array, people: Array, s_now: float, L: float, pay: Callable) -> Array:
	busy = true
	var boarded := 0
	var left: Array = []
	if car.door_open < 0.99:
		if _door_sfx:
			_door_sfx.stream = _stream("sfx_door_open.ogg")
			if _door_sfx.stream: _door_sfx.play()
		await _wait(car.set_door(true))
	var hang_off := []
	var seat_off := []
	for o in off_list:
		if o is String: hang_off.append(int(String(o).substr(1)))
		else: seat_off.append(int(o))
	var any_off := not seat_off.is_empty() or not hang_off.is_empty()
	# 1) men hanging on the door whose own stop it is jump down first
	hang_off.sort()
	hang_off.reverse()
	for k in hang_off:
		if k < hang.size():
			var h: Dictionary = hang[k]
			if is_instance_valid(h.node): (h.node as Node).queue_free()
			hang.remove_at(k)
			_walk_off_id(String(h.id))
			await _wait(0.5)
	if not hang_off.is_empty():
		_rehang()
	# 2) v54: the others step DOWN onto the street beside the door so the
	#    seated riders can get out (exactly what happens in Cairo)
	var stepped := []
	if not seat_off.is_empty() and not hang.is_empty():
		for k in hang.size():
			var h: Dictionary = hang[k]
			if is_instance_valid(h.node): (h.node as Node).queue_free()
			h.node = null
			var w := People.make(String(h.id))
			main.add_child(w)
			_walkers.append(w)
			w.global_position = _ground(car.global_transform * Vector3(-1.8, 0.0, 1.15 if k == 0 else -1.05))
			w.look_at(w.global_position + (door_world() - w.global_position) * Vector3(1, 0, 1), Vector3.UP, true)
			People.play_idle(w)
			stepped.append([w, h])
		hang.clear()
		car.door_lock = 0
		await _wait(0.6)
	_dbg("stop: stepped=%d seat_off=%s" % [stepped.size(), str(seat_off)])
	# 3) seated riders whose stop it is get off
	var first := true
	for i in seat_off:
		if not _still():
			break
		var d := _unseat(i)
		if first and _rng.randf() < 0.6:
			say(_pick("thanks", String(d.get("voice", "m1"))), car)
		first = false
		_walk_off(String(d.get("voice", "m1")).begins_with("f"))
		await _wait(0.8)
	# 4) the men who stepped down get back on first (they already paid):
	#    a free seat now, otherwise back on the step
	for e in stepped:
		var w2: Node3D = e[0]
		var h4: Dictionary = e[1]
		_dbg("stop: back on still=%s valid=%s free=%d" % [_still(), is_instance_valid(w2), _free_seat()])
		if is_instance_valid(w2) and _still():
			await _walk(w2, door_world(0.35), 1.5)
		if is_instance_valid(w2):
			_walkers.erase(w2)
			w2.queue_free()
		var si4 := _free_seat()
		if si4 >= 0:
			_seat_rider(si4, String(h4.id), String(h4.voice))
			for kk in ["bs", "ride", "asked"]:
				seats[si4][kk] = h4[kk]
		else:
			hang.append(h4)
			h4.node = _hang_rider(hang.size() - 1, String(h4.id))
			_lock()
	# 5) anybody still hanging takes a seat that came free
	while not hang.is_empty() and _free_seat() >= 0:
		var h2: Dictionary = hang.pop_back()
		if is_instance_valid(h2.node): (h2.node as Node).queue_free()
		var si := _free_seat()
		_seat_rider(si, String(h2.id), String(h2.voice))
		for kk in ["bs", "ride", "asked"]:
			seats[si][kk] = h2[kk]
		await _wait(0.4)
	_rehang()
	var asked := false
	for w in people:
		if not is_instance_valid(w):
			continue
		if not _still():
			left.append(w)
			continue
		var id: String = String(w.get_meta("ped_id", "m01"))
		var female := id.begins_with("f")
		var seat := _free_seat()
		if seat < 0 and (female or hang.size() >= MAX_HANG):
			left.append(w)
			continue
		await _walk(w, door_world(0.35), 1.45)
		if not is_instance_valid(w):
			continue
		if not _still():
			left.append(w)
			continue
		seat = _free_seat()
		var voice := _voice_for(id)
		if seat >= 0:
			w.queue_free()
			_seat_rider(seat, id, voice)
			_give_ride(seats[seat], s_now, L)
			boarded += 1
			pay.call()
			if not asked and _rng.randf() < 0.7:
				asked = true
				var t := say(_pick("fare_q", voice), seats[seat].node)
				await _wait(t + 0.2)
				_driver("fare")
		elif not female and hang.size() < MAX_HANG:
			w.queue_free()
			var h3 := {"id": id, "voice": voice, "node": null}
			_give_ride(h3, s_now, L)
			hang.append(h3)
			h3.node = _hang_rider(hang.size() - 1, id)
			_lock()
			boarded += 1
			pay.call()
			if not asked:
				asked = true
				say(_pick("board", voice), h3.node)
		else:
			left.append(w)
	if boarded > 0 and not asked:
		_driver("fare")
	elif boarded == 0 and not any_off and _rng.randf() < 0.4:
		_driver("misc")
	await _wait(0.5)
	if hang.is_empty():
		if _door_sfx:
			_door_sfx.stream = _stream("sfx_door_close.ogg")
			if _door_sfx.stream: _door_sfx.play()
		await _wait(car.set_door(false))
	busy = false
	_chat_t = _rng.randf_range(8.0, 16.0)
	return [boarded, left]

func _walk_off_id(id: String) -> void:
	var w := People.make(id)
	main.add_child(w)
	_walkers.append(w)
	w.global_position = door_world(0.3)
	_wander(w)

## Test helper: n men already hanging on the door.
func hang_now(n: int, s_now: float, L: float) -> void:
	var men: Array = People.ped_ids().filter(func(x): return not String(x).begins_with("f"))
	for k in n:
		if hang.size() >= MAX_HANG: return
		var id: String = men[_rng.randi() % men.size()]
		var h := {"id": id, "voice": _voice_for(id), "node": null}
		_give_ride(h, s_now, L)
		hang.append(h)
		h.node = _hang_rider(hang.size() - 1, id)
	_lock()

## Riders already on board without a stop of their own get one.
func give_rides(s_now: float, L: float) -> void:
	for d in seats:
		if not (d as Dictionary).is_empty() and not (d as Dictionary).has("ride"):
			_give_ride(d, s_now, L)
