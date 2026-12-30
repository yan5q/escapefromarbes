extends Node
class_name Unease

## Small wrong things, rarely, never explained: steps behind you that stop a
## moment after yours, knocking inside a wall, lamps dying for a breath,
## someone peeking round a corner who is never there when you get to it, and
## (once you've met it) the creature at the far end of a hall until you look.

const FIRST := 80.0
const GAP := Vector2(75.0, 160.0)       # long quiet stretches: that is the point
const PEEK_GAP := Vector2(300.0, 540.0) # rarest of all, or it stops being scary
const PEEK_FROM := 10.0                 # metres: far enough to doubt it
const PEEK_TO := 16.0                   # beyond this the grain swallows it
const PEEKER_PARKED := Vector3(18.0, -60.0, 20.0)

var story: Node
var _wait := FIRST
var _peek_wait := 200.0
var _last := ""
var _busy := false
var _peeker: Node3D


func _ready() -> void:
	_peeker = _build_peeker()
	_peeker.position = PEEKER_PARKED      # visible far below, so nothing compiles later
	story._level.add_child(_peeker)


func _process(delta: float) -> void:
	if _busy or not _calm():
		return
	_wait -= delta
	_peek_wait -= delta
	if _wait > 0.0:
		return
	_wait = randf_range(GAP.x, GAP.y)
	var picks := ["steps", "knock", "lamps", "glimpse"].filter(func(k): return k != _last)
	picks.shuffle()
	if _peek_wait <= 0.0:
		picks.push_front("peek")
	for k: String in picks:
		if await run(k):
			_last = k
			if k == "peek":
				_peek_wait = randf_range(PEEK_GAP.x, PEEK_GAP.y)
			return


## Never over a scene, a conversation or the finale.
func _calm() -> bool:
	var ph: int = story.phase
	return story._player != null and not story._player_locked and not story._scene_lock and not story._smoking \
		and not ph in [story.Phase.INTRO, story.Phase.IN_OFFICE_WORK, story.Phase.SMOKING, story.Phase.MR_T_PRESSURE,
			story.Phase.CONFRONTATION, story.Phase.BOSS, story.Phase.ENDING, story.Phase.LOOP_RESET] \
		and story._cellar_ghost == null and story._player_floor() != -1      # down there: CellarDread


## Returns false when the moment isn't right for it.
func run(kind: String) -> bool:
	if _busy:
		return false
	_busy = true
	var did: bool = await call("_" + kind)
	_busy = false
	return did


func _behind(dist: float) -> Vector3:
	var p: Node3D = story._player
	return p.global_position + p.global_transform.basis.z * dist


func _sound(set_name: String, at: Vector3, db: float, pitch: float) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", set_name, at, db, pitch)


## Someone walks behind you, half a beat late, two steps longer than you do.
func _steps() -> bool:
	if story._player.horizontal_speed() < 1.0:
		return false
	var extra := 2
	for i in 12:
		await get_tree().create_timer(0.52).timeout
		if story._player.horizontal_speed() < 0.5:
			extra -= 1
		_sound("step", _behind(2.6 if extra == 2 else 1.7), 0.0, 0.78)
		if extra <= 0:
			break
	return true


func _knock() -> bool:
	var at := _behind(3.5) + Vector3(randf_range(-2.0, 2.0), 1.2, 0)
	for i in 3:
		_sound("thud", at, 2.0, 0.55)
		await get_tree().create_timer(0.42 if i < 1 else 0.9).timeout
	return true


func _lamps() -> bool:
	var lamps := _lamps_near(story._player.global_position, 11.0)
	if lamps.is_empty():
		return false
	# From the far end towards you, one by one; then all back at once.
	lamps.reverse()
	for l in lamps:
		_sound("switch", l.global_position, -6.0, 0.6)
		l.light_energy = 0.0
		await get_tree().create_timer(0.35).timeout
	await get_tree().create_timer(1.3).timeout
	_relight(lamps)
	return true


## Half a head and four fingers round a corner. Look at it, or come near, and it
## slips back; there is nobody behind the corner.
func _peek() -> bool:
	var spot := _corner()
	if spot.is_empty():
		return false
	var p: Node3D = story._player
	var open: Vector3 = spot["open"]
	var out: Vector3 = spot["at"]
	var hidden := out - open * 0.85
	_peeker.global_transform = Transform3D(Basis(open, Vector3.UP, open.cross(Vector3.UP)), hidden)
	var hand: Node3D = _peeker.get_node("Hand")
	hand.position.z = 0.3 * signf(_peeker.global_transform.basis.z.dot(p.global_position - out))
	await create_tween().tween_property(_peeker, "global_position", out, 0.7).set_trans(Tween.TRANS_SINE).finished
	var seen := 0.0
	var t := 0.0
	while t < 12.0 and seen < 0.9 and out.distance_to(p.global_position) > PEEK_FROM - 2.5 and _calm():
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		var cam: Camera3D = p.camera
		if (-cam.global_transform.basis.z).dot((out + Vector3.UP * 1.6 - cam.global_position).normalized()) > 0.98:
			seen += d
	await create_tween().tween_property(_peeker, "global_position", hidden, 0.13).finished
	_peeker.position = PEEKER_PARKED
	_sound("step", hidden, -4.0, 0.8)
	return true


## A corner someone could stand behind: where the view jumps from a near wall to
## something far. In front of you if there is one, otherwise behind your back.
func _corner() -> Dictionary:
	var p: Node3D = story._player
	var eye: Vector3 = p.camera.global_position
	var fwd := -p.global_transform.basis.z
	var found: Array[Dictionary] = []
	var last := _reach(eye, fwd.rotated(Vector3.UP, -PI))
	for i in range(-359, 361):
		var a := deg_to_rad(i * 0.5)
		var now := _reach(eye, fwd.rotated(Vector3.UP, a))
		var near := minf(last, now)
		if near > PEEK_FROM and near < PEEK_TO and absf(now - last) > 1.2:
			# Narrow the half degree down to the edge itself.
			var wall := a if now < last else a - deg_to_rad(0.5)
			var gap := a if now >= last else a - deg_to_rad(0.5)
			for k in 7:
				var mid := (wall + gap) * 0.5
				if _reach(eye, fwd.rotated(Vector3.UP, mid)) < near + 0.6:
					wall = mid
				else:
					gap = mid
			var dir := fwd.rotated(Vector3.UP, gap)
			var open := dir.rotated(Vector3.UP, signf(gap - wall) * PI * 0.5)
			var at := eye + dir * (near + 0.35) + open * 0.06
			at.y = p.global_position.y
			if _hides(eye, at, open):
				found.append({"at": at, "open": open, "ahead": absf(a) < deg_to_rad(50.0)})
		last = now
	found.append_array(_doorways(eye, fwd))
	if found.is_empty():
		return {}
	var ahead := found.filter(func(f): return f["ahead"])
	return (ahead if not ahead.is_empty() else found).pick_random()


## Closed doors down the hall: at a flat angle the frame hides the door itself, so
## someone leaning past it seems to stand in the doorway.
func _doorways(eye: Vector3, fwd: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Door in get_tree().get_nodes_in_group("level_doors"):
		var l := d.get_node_or_null("LeftHinge") as Node3D
		var r := d.get_node_or_null("RightHinge") as Node3D
		if l == null or r == null or d.is_open() or absf(l.global_position.y - story._player.global_position.y) > 0.6:
			continue
		var near := l.global_position
		var far := r.global_position
		if near.distance_squared_to(eye) > far.distance_squared_to(eye):
			near = r.global_position
			far = l.global_position
		var along := (far - near) * Vector3(1, 0, 1)
		along = along.normalized()
		var to_eye := (eye - near) * Vector3(1, 0, 1)
		var open := (to_eye - along * to_eye.dot(along)).normalized()
		var ahead := -to_eye.dot(along)      # how far down the hall
		if ahead < PEEK_FROM or ahead > PEEK_TO or to_eye.dot(open) > ahead * 0.3:
			continue
		var at := near + along * 0.28 + open * 0.5
		at.y = story._player.global_position.y
		if _ray(eye, at + Vector3.UP * 1.62).is_empty():
			out.append({"at": at, "open": open, "ahead": fwd.dot(-to_eye.normalized()) > 0.64})
	return out


func _reach(from: Vector3, dir: Vector3) -> float:
	var hit := _ray(from, from + dir * 45.0)
	return 45.0 if hit.is_empty() else from.distance_to(hit["position"])


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [story._player.get_rid()]
	return story._player.get_world_3d().direct_space_state.intersect_ray(q)


## Seen when it leans out, covered when it doesn't, feet on a floor.
func _hides(eye: Vector3, at: Vector3, open: Vector3) -> bool:
	var head := at + Vector3.UP * 1.62
	if not _ray(eye, head).is_empty() or _ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.4).is_empty():
		return false
	# Room to stand back there: not the inside of a straight wall.
	for y in [0.5, 1.2, 1.6]:
		if not _ray(at + Vector3.UP * y, at + open * -0.95 + Vector3.UP * y).is_empty():
			return false
	for x in [-0.85, -0.6, -0.46]:
		for y in [0.4, 1.0, 1.7]:
			if _ray(eye, at + open * x + Vector3.UP * y).is_empty():
				return false
	return true


## Just somebody: too dark to tell who. +X is the side it leans out to.
static func _build_peeker() -> Node3D:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.03, 0.03)
	dark.roughness = 1.0
	var skin := dark.duplicate() as StandardMaterial3D
	skin.albedo_color = Color(0.24, 0.19, 0.16)
	var root := Node3D.new()
	root.name = "Peeker"
	var head := SphereMesh.new()
	head.radius = 0.115
	head.height = 0.29
	head.radial_segments = 8
	head.rings = 5
	var body := CapsuleMesh.new()
	body.radius = 0.19
	body.height = 1.45
	body.radial_segments = 8
	body.rings = 2
	var neck := CylinderMesh.new()
	neck.top_radius = 0.06
	neck.bottom_radius = 0.1
	neck.height = 0.24
	neck.radial_segments = 6
	var shoulders := SphereMesh.new()
	shoulders.radius = 0.24
	shoulders.height = 0.34
	shoulders.radial_segments = 8
	shoulders.rings = 4
	var hand := Node3D.new()
	hand.name = "Hand"
	root.add_child(hand)
	var finger := BoxMesh.new()
	finger.size = Vector3(0.09, 0.016, 0.02)
	var parts := [[root, head, Vector3(0, 1.62, 0), dark, -0.22], [root, body, Vector3(-0.2, 0.74, 0), dark, -0.06],
		[root, neck, Vector3(-0.05, 1.45, 0), dark, -0.35], [root, shoulders, Vector3(-0.15, 1.3, 0), dark, -0.25]]
	for i in 4:
		parts.append([hand, finger, Vector3(-0.075 - 0.008 * absf(i - 1.0), 1.33 - i * 0.027, 0), skin, 0.0])
	for q in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = q[1]
		mi.position = q[2]
		mi.material_override = q[3]
		mi.rotation.z = q[4]
		mi.layers = 1 | 2 | 4 | 8 | 16
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q[0].add_child(mi)
	return root


func _glimpse() -> bool:
	var fl: int = story._player_floor()
	var met: bool = story.chapter >= 2 or story.phase >= story.Phase.LOCKED_OUT
	if story._scared.has("glimpse") or not met or fl < 1 or not story._player_in_room(fl, "main_corridor"):
		return false
	var p: Node3D = story._player
	var hall: Dictionary = story._room_bounds(fl, "main_corridor")
	var right := p.global_transform.basis.z.x < 0.0      # which way you face
	var at := Vector3(hall["max_x"] - 1.2 if right else hall["min_x"] + 1.2, fl * story.FLOOR_H, (hall["min_z"] + hall["max_z"]) * 0.5)
	if at.distance_to(p.global_position) < 9.0:
		return false
	story._scare_done("glimpse")      # once a night
	var lamps := _lamps_near(at, 5.0)
	for l in lamps:
		l.light_energy *= 0.12
	var it: Node3D = story._creature
	it.global_position = at
	it.rotation = Vector3(0, atan2(p.global_position.x - at.x, p.global_position.z - at.z), 0)
	var seen := 0.0
	var t := 0.0
	while t < 6.0 and seen < 0.55 and at.distance_to(p.global_position) > 7.0:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		var cam: Camera3D = p.camera
		if (-cam.global_transform.basis.z).dot((at + Vector3.UP * 1.6 - cam.global_position).normalized()) > 0.94:
			seen += d
	for l in lamps:
		l.light_energy = 0.0
	_sound("creak", at, 4.0, 0.5)
	await get_tree().create_timer(0.18).timeout
	it.position = story.CREATURE_PARKED
	it.rotation = Vector3.ZERO
	await get_tree().create_timer(0.5).timeout
	_relight(lamps)
	return true


## Lit lamps around a point on its floor, nearest first; remembers their energy.
func _lamps_near(at: Vector3, radius: float) -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for l: OmniLight3D in story._level.find_children("*", "OmniLight3D", true, false):
		var d := l.global_position - at
		if l.get_script() == null and not l.get_parent() is QuestHighlight and l.is_visible_in_tree() and l.light_energy > 0.02 and d.y > 0.0 and d.y < 4.7 and Vector2(d.x, d.z).length() < radius:
			l.set_meta("lit", l.light_energy)
			out.append(l)
	out.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return out.slice(0, 6)


func _relight(lamps: Array[OmniLight3D]) -> void:
	for l in lamps:
		l.light_energy = l.get_meta("lit")
