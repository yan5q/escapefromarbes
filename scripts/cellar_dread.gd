extends Node
class_name CellarDread

## The cellar never leaves you alone: steps coming up behind you, whispers with
## no words in them, a spider, and the creature standing at the far end of the
## beam, much more often than anywhere upstairs. Runs whenever you are down there.

const GAP := Vector2(6.0, 13.0)
const FIGURE_FROM := 6.5
const FIGURE_TO := 13.0
const PARKED := Vector3(20.0, -60.0, 20.0)

# The chase: from the clock up to your office.
const CHASE_START := Vector3(17.2, 0.0, 1.4)       # the dark corner of the clock room
const CHASE_FROM := Vector3(21.05, 0.08, 2.05)     # you, at the clock
const OFFICE := "room_1"
const CRUMB := 0.4
const CATCH := 1.15
const SCREAMS: Array[AudioStream] = [preload("res://assets/audio/horror/scream1.ogg"), preload("res://assets/audio/horror/scream2.ogg"), preload("res://assets/audio/horror/scream3.ogg")]
const DRUMS := preload("res://assets/audio/horror/chase.ogg")
const STRIDE := 1.35       # metres a step
const HEAD_START := 1.2      # seconds it only stands there

static var _whispers: Array[AudioStreamWAV] = []

var story: Node
var _wait := 4.0
var chasing := false
var _trail: Array[Vector3] = []
var _pos := Vector3.ZERO
var _step_t := 0.0
var _growl_t := 0.0
var _stand := 0.0
var _open := 0.0        # its jaw
var _drums: AudioStreamPlayer
var _heart_t := 0.0
var _sign_t := 0.0
var _beast: Node3D
var _mouth: AudioStreamPlayer3D
var _in_your_head: AudioStreamPlayer      # the same scream with no distance to it
var _blood: CPUParticles3D
var _stains: Array[MeshInstance3D] = []
var _stain_i := 0
var _lights: Array[OmniLight3D] = []
var _red: TextureRect
var _run_sign: Control
var _busy := false
var _bag: Array[String] = []
var _spider: Node3D
var _legs: Array[Node3D] = []
var _voice: AudioStreamPlayer3D


func _ready() -> void:
	if _whispers.is_empty():
		for i in 3:
			_whispers.append(_make_whisper(31 + i))
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = "SFX"
	_voice.unit_size = 2.0
	_voice.max_distance = 20.0
	add_child(_voice)
	_spider = _build_spider()
	_spider.position = PARKED      # visible far below, so nothing compiles later
	story._level.add_child(_spider)
	_build_beast()
	_build_overlay()


func _process(delta: float) -> void:
	if chasing:
		_chase_tick(delta)
		return
	if _busy or not _here():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = randf_range(GAP.x, GAP.y)
	if _bag.is_empty():       # the figure twice in every round
		_bag = ["figure", "steps", "voices", "figure", "spider", "voices"]
		_bag.shuffle()
	run(_bag.pop_back())


func _here() -> bool:
	return not chasing and story._player != null and story._player_floor() == -1 and not story._player_locked \
		and not story._scene_lock and story._cellar_ghost == null


func run(kind: String) -> bool:
	if _busy:
		return false
	_busy = true
	var did: bool = await call("_spider_scene" if kind == "spider" else "_" + kind)
	_busy = false
	return did


func whisper(at: Vector3, db: float) -> void:
	_voice.stream = _whispers.pick_random()
	_voice.global_position = at
	_voice.volume_db = db
	_voice.pitch_scale = randf_range(0.82, 1.0)
	_voice.play()


func _sound(set_name: String, at: Vector3, db: float, pitch: float) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", set_name, at, db, pitch)


## Free way from the eye, up to `far` metres.
func _reach(dir: Vector3, far: float) -> float:
	var eye: Vector3 = story._player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * far)
	q.exclude = [story._player.get_rid()]
	var hit: Dictionary = story._player.get_world_3d().direct_space_state.intersect_ray(q)
	return far if hit.is_empty() else eye.distance_to(hit["position"])


## Heavy steps from behind, closer each time. They stop right at your back.
func _steps() -> bool:
	var p: Node3D = story._player
	var back := p.global_transform.basis.z
	var from := minf(_reach(back, 9.0), 9.0)
	for i in 7:
		if not _here():
			break
		back = p.global_transform.basis.z
		_sound("step", p.global_position + back * maxf(lerpf(from, 0.8, i / 6.0), 0.8), 2.0 + i, 0.62)
		await get_tree().create_timer(0.5 - i * 0.035).timeout
	return true


## Somebody whispering, circling round from one side to the other.
func _voices() -> bool:
	var p: Node3D = story._player
	var side := 1.0 if randf() < 0.5 else -1.0
	var near := randf_range(0.7, 2.6)
	whisper(p.global_position + Vector3.UP * 1.6, 3.0)
	while _voice.playing and _here():
		var t := _voice.get_playback_position() / _voice.stream.get_length()
		var b: Basis = p.global_transform.basis
		_voice.global_position = p.global_position + Vector3.UP * 1.6 + (b.x * side * lerpf(1.0, -1.0, t) + b.z * 0.7) * near
		await get_tree().process_frame
	return true


## It stands at the end of the beam. Look straight at it and the torch chokes: it is
## gone, or it is coming.
func _figure() -> bool:
	var p: Node3D = story._player
	var fwd := -p.global_transform.basis.z
	var spots: Array[Vector3] = []
	for deg in [0, 8, -8, 16, -16, 28, -28, 40, -40, 180, 165, -165]:
		var dir: Vector3 = fwd.rotated(Vector3.UP, deg_to_rad(deg))
		var d := minf(_reach(dir, FIGURE_TO + 1.0) - 1.0, FIGURE_TO)
		if d >= FIGURE_FROM:
			spots.append(p.global_position + dir * d)
	if spots.is_empty():
		return false
	var it: Node3D = story._creature
	var at := spots[0]
	at.y = story._floor_y_at(-1)
	story._cellar_ghost = it
	it.global_position = at
	it.rotation = Vector3(0, atan2(p.global_position.x - at.x, p.global_position.z - at.z), 0)
	_sound("creak", at, 4.0, 0.55)
	var seen := 0.0
	var t := 0.0
	while t < 9.0 and seen < 0.5 and at.distance_to(p.global_position) > 4.5 \
			and story._player_floor() == -1 and not story._player_locked:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		var cam: Camera3D = p.camera
		if (-cam.global_transform.basis.z).dot((at + Vector3.UP * 1.6 - cam.global_position).normalized()) > 0.95:
			seen += d
	if seen >= 0.5 and randf() < 0.35 and not story._player_locked:
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("scare", -5.0)
		p.add_trauma(0.6)
		var to := p.global_position + (at - p.global_position).normalized() * 1.7
		to.y = at.y
		await create_tween().tween_property(it, "global_position", to, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	p.hitch_flashlight(0.45)
	await get_tree().create_timer(0.08).timeout
	it.position = story.CREATURE_PARKED
	it.rotation = Vector3.ZERO
	story._cellar_ghost = null
	return true


## Either across the floor in front of your feet, or down on a thread into your face.
func _spider_drop(ahead: Vector3) -> void:
	var p: Node3D = story._player
	var eye: Vector3 = p.camera.global_position
	var at := eye + ahead * 0.85
	var top: float = story._floor_y_at(-1) + 2.5
	_spider.rotation = Vector3(PI * 0.5, atan2(-ahead.x, -ahead.z), 0)      # belly towards you
	_spider.global_position = Vector3(at.x, top, at.z)
	(_spider.get_node("Thread") as Node3D).visible = true
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("scare", -12.0)
	p.add_trauma(0.35)
	var tw := create_tween()
	tw.tween_property(_spider, "global_position:y", eye.y - 0.02, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75)
	tw.tween_property(_spider, "global_position:y", top + 0.3, 0.5)
	await _wriggle(tw)


func _spider_run(ahead: Vector3) -> void:
	var p: Node3D = story._player
	var side := ahead.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var mid := p.global_position + ahead * minf(_reach(ahead, 4.0) - 0.4, 2.4)
	mid.y = story._floor_y_at(-1) + 0.02
	(_spider.get_node("Thread") as Node3D).visible = false
	_spider.global_position = mid - side * 1.3
	_spider.rotation = Vector3(0, atan2(side.x, side.z), 0)
	var tw := create_tween()
	tw.tween_property(_spider, "global_position", mid + side * 1.3, 0.9)
	await _wriggle(tw)


func _wriggle(tw: Tween) -> void:
	var t := 0.0
	var tick := 0.0
	while tw.is_running():
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		tick -= d
		if tick <= 0.0:
			tick = 0.07
			_sound("switch", _spider.global_position, -14.0, 2.6)
		for i in _legs.size():
			_legs[i].rotation.y = float(_legs[i].get_meta("yaw")) + sin(t * 38.0 + i * 1.9) * 0.28


func _spider_scene() -> bool:
	var ahead: Vector3 = -story._player.global_transform.basis.z
	var free := _reach(ahead, 4.0)
	if free < 1.4:
		return false
	if randf() < 0.5 or free < 2.0:
		await _spider_drop(ahead)
	else:
		await _spider_run(ahead)
	_spider.position = PARKED
	return true


# --- The chase ---------------------------------------------------------------------

## The clock is on 4:48 and something down here minds. It runs the way you ran,
## through every door you left behind you, and stops at your own office door.
func start_chase() -> void:
	var p: Node3D = story._player
	if chasing or story.phase != story.Phase.MR_T_PRESSURE or story._player_floor() != -1 or bool(story._side.get("chased", false)):
		return
	chasing = true
	story._cellar_ghost = story._creature
	_pos = Vector3(CHASE_START.x, story._floor_y_at(-1), CHASE_START.z)
	_trail.assign([p.global_position])
	_way_lights(true)
	_step_t = 0.0
	_growl_t = 0.0
	_stand = HEAD_START
	var it := _beast
	it.global_position = _pos
	_face(it, p.global_position - _pos, 1.0)
	_intro(p)


## It shows itself, it screams, and the screen says the only thing that matters.
func _intro(p: Node3D) -> void:
	story._set_player_locked(true)
	p.hitch_flashlight(0.2)
	_sound("flesh", _pos, 12.0, 0.45)
	_sound("creak", _pos, 10.0, 0.45)
	var eyes := _pos + Vector3.UP * 2.05
	p.look_toward(eyes, 0.25, 0.1)
	p.zoom_to(eyes, 0.85, 0.3)
	await get_tree().create_timer(0.45).timeout
	scream(9.0, 0)
	story._tape_glitch(1.0)
	_blood.emitting = true
	_drums.play()
	var t := 0.0
	var next := 0.0
	while t < 1.3 and chasing:      # arms thrown out, jaw off its hinge, then it drops into a run
		var wide := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(1.05, 1.3, t))
		Creature.pose(_beast, 0.0, 0.35 * smoothstep(1.0, 1.3, t), wide, wide)
		if t >= next:
			next += 0.17
			p.add_trauma(0.35)
			_sound("flesh", _pos, 6.0, randf_range(0.4, 0.7))
		await get_tree().process_frame
		t += get_process_delta_time()
	p.focus_release()
	if not chasing:
		return
	story._set_player_locked(false)
	story._refresh_side_brief()
	_run_sign.visible = true
	_sign_t = 0.0


func _chase_tick(delta: float) -> void:
	var p: Node3D = story._player
	if story.phase != story.Phase.MR_T_PRESSURE:
		_end_chase()
		return
	if story._player_locked or story._scene_lock:
		return
	_sign_t += delta
	_run_sign.visible = _sign_t < 5.0
	_run_sign.position = Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
	_run_sign.modulate.a = 0.75 + 0.25 * sin(_sign_t * 16.0)
	var pp := p.global_position
	var safe: Dictionary = story._room_bounds(3, OFFICE)
	if story._player_in_room(3, OFFICE) and pp.z < float(safe["max_z"]) - 1.1:
		_reach_office()
		return
	if pp.distance_to(_trail[_trail.size() - 1]) > CRUMB:
		_trail.append(pp)
	_stand -= delta
	if _stand > 0.0:
		return
	var gap := _pos.distance_to(pp)
	# It gains on you until you can hear it breathe, and stays there while you run.
	var speed := 3.05 if gap < 3.5 else (3.9 if gap < 8.0 else (5.2 if gap < 15.0 else 7.0))
	var left := speed * delta
	var before := _pos
	while left > 0.0 and not _trail.is_empty():
		var to := _trail[0] - _pos
		if to.length() <= left:
			left -= to.length()
			_pos = _trail.pop_front()
		else:
			_pos += to.normalized() * left
			left = 0.0
	if _trail.is_empty():
		_trail.append(pp)
	var it := _beast
	_step_t += delta * speed / STRIDE
	_open = move_toward(_open, 0.25, delta * 0.6)
	var ground := Creature.pose(it, _step_t, 1.0, _open)
	it.global_position = _pos + Vector3.UP * (ground + 0.09 * absf(sin(_step_t * PI)))      # both feet off the floor between steps
	_face(it, _pos - before, 1.0 - exp(-9.0 * delta))
	if int(_step_t) != int(_step_t - delta * speed / STRIDE):
		_sound("step", _pos, 9.0, 0.55)
		_sound("flesh", _pos, 1.0, randf_range(0.35, 0.6))
		_open_way(_pos)
		_drip(_pos)
		_kill_lights()
		if gap < 9.0:
			p.add_trauma(0.2 * (1.0 - gap / 9.0) + 0.05)
	_growl_t -= delta
	if _growl_t <= 0.0:
		_growl_t = randf_range(2.8, 4.6)
		scream(6.0)
		if gap < 9.0:
			p.hitch_flashlight(0.15)
			p.add_trauma(0.3)
			story._tape_glitch(0.35)
	# Your own heart, and red closing in from the edges.
	var fear := clampf(1.0 - (gap - 2.0) / 11.0, 0.15, 1.0)
	_heart_t -= delta
	if _heart_t <= 0.0:
		_heart_t = lerpf(0.8, 0.3, fear)
		_red.modulate.a = 0.25 + 0.75 * fear
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "thud", null, -4.0 + 8.0 * fear, 0.42)
	_red.modulate.a = move_toward(_red.modulate.a, 0.15, delta * 1.3)
	_red.visible = true
	_drums.volume_db = lerpf(_drums.volume_db, lerpf(-15.0, -5.0, fear), 1.0 - exp(-2.0 * delta))
	for l in _lights:      # the lamps panic too
		l.set("amplitude", 0.15 + 0.7 * fear)
		l.set("speed", 2.0 + 14.0 * fear)
	if gap < CATCH:
		_caught()


## Every lamp it runs past bursts: behind it there is only dark.
func _kill_lights() -> void:
	for l in _lights.duplicate():
		if Vector2(l.global_position.x - _pos.x, l.global_position.z - _pos.z).length() < 1.6 and absf(l.global_position.y - _pos.y - 2.2) < 1.6:
			_sound("latch", l.global_position, 10.0, 1.7)
			_sound("creak", l.global_position, 4.0, 1.9)
			_lights.erase(l)
			l.queue_free()


func _face(it: Node3D, dir: Vector3, k: float) -> void:
	if Vector2(dir.x, dir.z).length_squared() > 0.000001:
		it.rotation.y = lerp_angle(it.rotation.y, atan2(dir.x, dir.z), k)


## A door you shut on it holds for exactly one step.
func _open_way(at: Vector3) -> void:
	if _trail.is_empty():
		return
	var to: Vector3 = _trail[mini(2, _trail.size() - 1)]
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP, to + Vector3.UP)
	q.exclude = [story._player.get_rid()]
	var n: Node = story._player.get_world_3d().direct_space_state.intersect_ray(q).get("collider")
	while n and not n is Door:
		n = n.get_parent()
	if n and not (n as Door).is_open():
		(n as Door).force_open()
		_sound("door_close", at, 14.0, 0.55)


## It has you. Then you are at the clock again, and it is still 4:48.
func _caught() -> void:
	chasing = false
	var p: Node3D = story._player
	scream(10.0, 1)
	_quiet()
	Creature.pose(_beast, 0.0, 0.0, 1.0)
	await story._cellar_face(_pos.y, _beast)
	_beast.position = PARKED
	story._set_player_locked(true)
	story._flash_hit_dim(Color(0.16, 0.0, 0.0, 1.0), 1.6)
	p.global_position = Vector3(CHASE_FROM.x, story._floor_y_at(-1) + CHASE_FROM.y, CHASE_FROM.z)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	story._toast("—the clock. i'm at the clock again.")
	await get_tree().create_timer(1.6).timeout
	story._set_player_locked(false)
	await get_tree().create_timer(1.2).timeout
	start_chase()


func _end_chase() -> void:
	chasing = false
	_beast.position = PARKED
	_quiet()
	_way_lights(false)
	story._cellar_ghost = null


func scream(db: float, which := -1) -> void:
	_open = 1.0
	_mouth.stream = SCREAMS[which] if which >= 0 else SCREAMS.pick_random()
	_mouth.global_position = _pos + Vector3.UP * 2.0
	_mouth.volume_db = db
	_mouth.pitch_scale = randf_range(0.92, 1.06)
	_mouth.play()
	_in_your_head.stream = _mouth.stream
	_in_your_head.pitch_scale = _mouth.pitch_scale
	_in_your_head.volume_db = db - 6.0
	_in_your_head.play()
	_drums.volume_db = -24.0      # make room for it


func _quiet() -> void:
	_blood.emitting = false
	_drums.stop()
	_run_sign.visible = false
	_red.visible = false


## Red light, all the way from the clock room to your door: follow it.
func _way_lights(on: bool) -> void:
	for l in _lights:
		l.queue_free()
	_lights.clear()
	if not on:
		return
	var spots := [Vector3(22.3, -1.4, 9.5), Vector3(22.2, -1.4, 17.0), Vector3(22.2, -1.4, 26.0), Vector3(22.2, -1.4, 34.4), Vector3(13.4, -1.4, 34.6)]
	for f in 4:
		spots.append(Vector3(13.6, f * 4.8 + 1.9, 24.8 if f == 0 else 31.6))
		if f < 3:
			spots.append(Vector3(13.6, f * 4.8 + 4.3, 24.7))
	spots.append(Vector3(18.46, 3 * 4.8 + 2.3, 33.6))
	for at: Vector3 in spots:
		var l := OmniLight3D.new()
		l.set_script(load("res://scripts/flicker_light.gd"))
		l.light_color = Color(1.0, 0.06, 0.03)
		l.set("base_energy", 1.5)
		l.omni_range = 6.0
		story._level.add_child(l)
		l.global_position = at
		_lights.append(l)


## What it leaves behind on the floor.
func _drip(at: Vector3) -> void:
	var s := _stains[_stain_i % _stains.size()]
	_stain_i += 1
	s.global_position = Vector3(at.x + randf_range(-0.2, 0.2), ceilf((at.y - 0.09) / 0.2) * 0.2 + 0.03, at.z + randf_range(-0.2, 0.2))
	s.rotation.y = randf() * TAU
	s.scale = Vector3.ONE * randf_range(0.6, 1.4)


func _build_beast() -> void:
	_beast = Creature.build(false, true)
	_beast.name = "Beast"
	_beast.position = PARKED      # built and drawn at load, like the spider
	story._level.add_child(_beast)
	_mouth = AudioStreamPlayer3D.new()
	_mouth.bus = "SFX"
	_mouth.unit_size = 14.0
	_mouth.max_distance = 70.0
	_mouth.max_db = 6.0      # the default stops every scream at 3
	_in_your_head = AudioStreamPlayer.new()
	_in_your_head.bus = "SFX"
	add_child(_in_your_head)
	add_child(_mouth)
	_drums = AudioStreamPlayer.new()
	_drums.stream = DRUMS
	(_drums.stream as AudioStreamOggVorbis).loop = true
	_drums.bus = "SFX"
	add_child(_drums)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.3, 0.012, 0.01)
	red.roughness = 0.25
	_blood = CPUParticles3D.new()
	var drop := BoxMesh.new()
	drop.size = Vector3(0.022, 0.05, 0.022)
	var dull := red.duplicate() as StandardMaterial3D      # or the torch turns every drop white
	dull.roughness = 1.0
	dull.metallic_specular = 0.0
	drop.material = dull
	_blood.mesh = drop
	_blood.amount = 40
	_blood.lifetime = 0.75
	_blood.local_coords = false
	_blood.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_blood.emission_box_extents = Vector3(0.25, 0.3, 0.1)
	_blood.direction = Vector3(0, 0.2, 1)
	_blood.spread = 50.0
	_blood.initial_velocity_min = 0.3
	_blood.initial_velocity_max = 1.6
	_blood.position = Vector3(0, 1.4, 0.12)
	_blood.emitting = false
	_beast.add_child(_blood)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.14
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if d + noise.get_noise_2d(x, y) * 0.9 < 0.62 else 0.0))
	var wet := red.duplicate() as StandardMaterial3D
	wet.albedo_texture = ImageTexture.create_from_image(img)
	wet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var flat := PlaneMesh.new()
	flat.size = Vector2(0.6, 0.6)
	for i in 40:
		var s := _part(story._level, flat, PARKED, Vector3.ONE, wet)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stains.append(s)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	var g := Gradient.new()
	g.set_color(0, Color(0.4, 0.0, 0.0, 0.0))
	g.set_offset(0, 0.45)
	g.set_color(1, Color(0.4, 0.0, 0.0, 0.85))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 0.95)
	_red = TextureRect.new()
	_red.texture = tex
	_red.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red.visible = false
	layer.add_child(_red)
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(holder)
	_run_sign = Control.new()
	_run_sign.size = Vector2.ZERO
	_run_sign.visible = false
	holder.add_child(_run_sign)
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_run_sign.add_child(rows)
	for line in [["RUN", 12, Color(0.85, 0.04, 0.03)], ["to your office. 3rd floor. follow the red light.", 3, PixelUI.C_TEXT], ["[Shift] sprint", 2, PixelUI.C_TEXT]]:
		var l := PixelUI.label(line[0], line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(l)
	var centre := func() -> void:
		rows.size = rows.get_combined_minimum_size()
		rows.position = Vector2((holder.size.x - rows.size.x) * 0.5, holder.size.y * 0.16)
	holder.resized.connect(centre)
	centre.call_deferred()



## In. The door slams, it hits the other side four times, and then nothing at all.
func _reach_office() -> void:
	_end_chase()
	story._side["chased"] = true
	var door: Door = story._office_door
	var at: Vector3 = story._door_world_pos(door) + Vector3.UP * 1.2
	door.force_close(true, "no. NO. i'm not opening that.")
	_sound("door_close", at, 14.0, 0.7)
	story._player.add_trauma(0.5)
	story._refresh_side_brief()
	await get_tree().create_timer(0.9).timeout
	for i in 4:
		_sound("thud", at, 14.0, 0.5)
		_sound("door_close", at, 10.0, 0.45)
		story._player.add_trauma(0.55)
		story._player.hitch_flashlight(0.2)
		await get_tree().create_timer([0.7, 0.45, 0.3, 0.9][i]).timeout
	whisper(at, 4.0)
	await get_tree().create_timer(4.0).timeout
	door.set_locked_state(false)
	story._toast("...it's gone. okay. main door. now.")
	story._checkpoint()


## A hand-sized house spider, legs and all. Facing +Z, feet at the origin.
func _build_spider() -> Node3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.075, 0.05, 0.035)
	mat.roughness = 0.6
	var root := Node3D.new()
	root.name = "Spider"
	for b in [[Vector3(0, 0.075, -0.085), Vector3(0.12, 0.1, 0.16)], [Vector3(0, 0.065, 0.035), Vector3(0.085, 0.06, 0.1)]]:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 7
		ball.rings = 4
		_part(root, ball, b[0], b[1], mat)
	for i in 8:
		var s := 1.0 if i < 4 else -1.0
		var leg := Node3D.new()
		var yaw := deg_to_rad([-50.0, -18.0, 16.0, 46.0][i % 4]) * s + (0.0 if s > 0.0 else PI)
		leg.position = Vector3(0.03 * s, 0.065, 0.03)
		leg.rotation.y = yaw
		leg.set_meta("yaw", yaw)
		root.add_child(leg)
		_legs.append(leg)
		var box := BoxMesh.new()
		box.size = Vector3(1, 0.012, 0.012)
		_part(leg, box, Vector3(0.065, 0.045, 0), Vector3(0.16, 1, 1), mat).rotation.z = 0.62
		_part(leg, box, Vector3(0.185, 0.015, 0), Vector3(0.2, 0.8, 0.8), mat).rotation.z = -0.85
	var line := BoxMesh.new()
	line.size = Vector3(0.003, 0.003, 2.0)
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color(0.5, 0.5, 0.48)
	_part(root, line, Vector3(0, 0.07, -1.15), Vector3.ONE, pale).name = "Thread"
	return root


func _part(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.scale = size
	mi.material_override = mat
	mi.layers = 1 | 2 | 4 | 8 | 16
	parent.add_child(mi)
	return mi


## Breath pushed through two moving formants, syllable by syllable: it sounds like
## talking and never says anything.
static func _make_whisper(sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var rate := 11025
	var n := int(rate * 2.3)
	var wave := PackedFloat32Array()
	wave.resize(n)
	var vowels := [[730.0, 1090.0], [530.0, 1840.0], [390.0, 1990.0], [570.0, 840.0], [440.0, 1020.0]]
	var from := 0
	var a1 := 0.0
	var a2 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var peak := 0.001
	while from < n:
		var length := int(rate * rng.randf_range(0.11, 0.24))
		var v: Array = vowels[rng.randi() % vowels.size()]
		var c1 := 2.0 * 0.97 * cos(TAU * v[0] / rate)
		var c2 := 2.0 * 0.965 * cos(TAU * v[1] / rate)
		var loud := 0.0 if rng.randf() < 0.16 else rng.randf_range(0.5, 1.0)      # a gap between words
		for i in mini(length, n - from):
			var x := rng.randf_range(-1.0, 1.0) * loud * sin(PI * i / length)
			var a := x + c1 * a1 - 0.9409 * a2
			var b := x + c2 * b1 - 0.9312 * b2
			a2 = a1
			a1 = a
			b2 = b1
			b1 = b
			var s := a * 0.55 + b + x * 1.5
			wave[from + i] = s
			peak = maxf(peak, absf(s))
		from += length
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var edge := minf(minf(i / 800.0, (n - i) / 2500.0), 1.0)
		data.encode_s16(i * 2, int(wave[i] / peak * edge * 0.85 * 32767.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = rate
	out.data = data
	return out
