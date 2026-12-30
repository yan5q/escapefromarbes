extends CanvasLayer

## Loading screen (autoload "Loading"): the walk from the tram.
## You get off at the Arbesovo náměstí stop on Štefánikova and walk round the
## corner along the row on the south side of the square to the house's door.
## The level is loaded and built first; the walk is filmed in that real level
## (house, neighbours, parked cars, all of it) by a second small viewport blown
## up with nearest filtering. Only the tram, its stop, a few lamps, snow and the
## Christmas lights are added for the film. Any key skips to the door.
##
## A new story opens with the cinematic version instead (GTA IV's opening, much
## lighter): a letterboxed shot of your bus leaving
## Smíchovské nádraží, then first person along the square to the row. No text. Near the
## house the head lifts to the facade, Christmas lights blink on in your
## third-floor window. Then you cross the
## street slowly, eyes on that flickering window, and a car that never
## saw you misses by a step. At the door you
## press E (or click) yourself; after a few seconds you go in anyway. The menu theme plays throughout. The mouse looks around.

const VIEW := Vector2i(640, 360)       # render resolution (x2 = 1280x720)
const WALK_TIME := 10.0                 # seconds from the tram to the door
const EYE := 1.66
const TIPS := [
	"T SWITCHES THE FLASHLIGHT. THE BATTERY IS OLD.",
	"P OPENS YOUR PHONE. SOMEONE MIGHT WRITE.",
	"1-4 OR THE MOUSE WHEEL PICK AN ITEM.",
	"PETR IS ON THE 2ND FLOOR. ASK HIM ABOUT THE NIGHT.",
	"CROUCH WITH CTRL. DESKS ARE GOOD COVER.",
	"THE COURTYARD LOOKS ONTO SSPŠ. NOBODY'S THERE AT NIGHT.",
]

var _root: Control
var _view: TextureRect
var _bg: ColorRect
var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _curve: Curve3D
var _tram: Node3D
var _tram_dir := Vector3.ZERO
var _place: Label
var _sub: Label
var _tip: Label
var _status: Label
var _black: ColorRect
var _skip: Label
var _card: Label
var _busy := false
var _target := ""
var _t := 0.0
var _arrived := false
var _leaving := false
var _step_acc := 0.0
var _rng := RandomNumberGenerator.new()

# --- Cinematic (new story) ---
const SHOT_BUS := 9.0
const BUS_LEAVES := 2.6
const STATION := Vector3(0.0, 0.0, 3000.0)      # built well away from the city
const SHOT_WALK := 14.0
## First-person route: along the footway on the square's edge to the kerb.
const FP_ROUTE := [Vector3(46.0, 0.0, 63.9), Vector3(17.5, 0.0, 63.9), Vector3(16.0, 0.0, 61.4)]
## The crossing, in seconds: step out, the car, jump back, breathe, go on.
const SHOT_CROSS := 16.5
const CROSS_STEP := Vector3(15.8, 0.0, 56.2)     # already in its lane
const CROSS_BACK := Vector3(15.9, 0.0, 57.9)
const CAR_AT := 6.6                               # when it is level with you
const CAR_SPEED := 15.0
const CAR_Z := 55.5
const DOOR_STAND := Vector3(13.6, 0.0, 51.2)
const DOOR_WAIT := 4.5
const LOOK_UP := Vector3(20.5, 13.0, 47.0)      # your window high in the frame, the door below
const LOOK_DOOR := Vector3(13.6, 2.9, 47.3)
const XMAS := Vector3(23.27, 19.2, 47.0)    # 3rd floor window on the square
const BAR_H := 88.0
var _cine := false
var _phase := ""            # bus, walk, cross, door
var _pt := 0.0              # seconds into the phase
var _look := Vector2.ZERO   # mouse head-look (yaw, pitch), springs back
var _bars: Array[ColorRect] = []
var _cap_small: Label
var _cap_big: Label
var _xmas: Node3D
var _station: Node3D
var _bus: Node3D
var _bus_hum: AudioStreamPlayer
var _car: Node3D
var _car_hum: AudioStreamPlayer
var _car_horn: AudioStreamPlayer
var _prompt: HBoxContainer
var _cap_tw: Tween
var _route: Curve3D


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_build_ui()
	_root.visible = false
	set_process(false)


func is_busy() -> bool:
	return _busy


signal revealed

var _scene: Node = null      # the next scene, built and warmed up before the walk
var _prebuilt := false


## Loads, builds and warms up `path` first (behind black), then plays the walk
## while the finished game waits paused; at the door it's just a swap, no hitch.
func go(path: String, cinematic: bool = false) -> void:
	if _busy:
		return
	_busy = true
	_cine = cinematic
	_phase = ""
	_look = Vector2.ZERO
	_prompt.visible = false
	_set_caption("", "")
	for b in _bars:
		b.visible = cinematic
		b.size.y = BAR_H
	_skip.visible = not cinematic   # the cinematic shows no text
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.set("music_hold", true)
		ga.call("music_start", 3.0)
	_target = path
	_view.material = get_node("/root/GraphicsSettings").call("tape_material")
	_view.visible = true
	_bg.visible = true
	_t = 0.0
	_arrived = true          # no skipping / walking until the walk starts
	_leaving = true
	_scene = null
	_prebuilt = false
	_root.visible = true
	_black.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.35)
	await tw.finished
	ResourceLoader.load_threaded_request(path, "PackedScene", true)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	if packed:
		# Build the level now (its _ready) with game logic paused, and let it
		# render a few frames behind the black so shaders/pipelines compile.
		_scene = packed.instantiate()
		_scene.process_mode = Node.PROCESS_MODE_DISABLED
		get_tree().change_scene_to_node(_scene)
		for i in 14:
			await get_tree().process_frame
		_set_game_rendering(false)
		_prebuilt = true
	else:
		_leaving = false
		_enter()
		return
	_build_world()
	# First frames of the walk world compile its shaders: keep those black too.
	for i in 4:
		await get_tree().process_frame
	_arrived = false
	_leaving = false
	_t = 0.0
	if _cine:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_start_phase("bus")
	set_process(true)
	var tw2 := create_tween()
	tw2.tween_property(_black, "color:a", 0.0, 0.8)


## A hard cut, no walk: fade to black, show the card lines one by one while
## `path` is rebuilt behind it, then reveal. Used when the night loops.
func cut(path: String, cards: PackedStringArray, fade_in: float = 1.4) -> void:
	if _busy:
		return
	_busy = true
	_target = path
	_view.visible = false
	_skip.visible = false
	_bg.visible = false
	_root.visible = true
	_black.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, fade_in)
	await tw.finished
	_bg.visible = true
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	for line in cards:
		_card.text = line
		if line == "":
			await get_tree().create_timer(0.6).timeout
			continue
		var a := create_tween()
		a.tween_property(_card, "modulate:a", 1.0, 0.5)
		a.tween_interval(1.6)
		a.tween_property(_card, "modulate:a", 0.0, 0.5)
		await a.finished
	_card.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	revealed.emit()
	_bg.visible = false
	var out := create_tween()
	out.tween_property(_black, "color:a", 0.0, 1.2)
	await out.finished
	_root.visible = false
	_skip.visible = true
	_busy = false


func _set_game_rendering(on: bool) -> void:
	## The prebuilt game sits behind the walk; don't spend GPU on it meanwhile.
	if _scene == null or not is_instance_valid(_scene):
		return
	var vp := _scene.get_node_or_null("SubViewportContainer/GameViewport") as SubViewport
	if vp:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func _input(event: InputEvent) -> void:
	if not _busy or _arrived:
		return
	if _cine and not _leaving:
		_cine_input(event)
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
			and event.is_pressed():
		_t = maxf(_t, WALK_TIME - 0.6)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _leaving:
		return
	if _cine:
		_cine_process(delta)
		return
	_t += delta
	var k := clampf(_t / WALK_TIME, 0.0, 1.0)
	# Ease in from standing at the stop, ease out at the door.
	var s := k * k * (3.0 - 2.0 * k) * 0.5 + k * 0.5
	var L := _curve.get_baked_length()
	var pos := _curve.sample_baked(s * L)
	var ahead := _curve.sample_baked(minf(s * L + 10.0, L))
	var door := Vector3(13.6, 2.6, 46.8)
	var look := ahead + Vector3(0, EYE - 0.15, 0)
	if L - s * L < 9.0:
		look = look.lerp(door, clampf(1.0 - (L - s * L) / 9.0, 0.0, 1.0))
	var walking := k < 0.995
	var bob := sin(_t * 10.5) * 0.045 if walking else 0.0
	var sway := sin(_t * 5.25) * 0.03 if walking else 0.0
	_cam.position = pos + Vector3(0, EYE + bob, 0)
	if _cam.position.distance_to(look) > 0.1:
		_cam.look_at(_world.to_global(look), Vector3.UP)
	_cam.rotate_object_local(Vector3(0, 0, 1), sway * 0.3)
	# Footsteps on the snowy pavement.
	if walking:
		_step_acc += delta
		if _step_acc > 0.52:
			_step_acc = 0.0
			var ga := get_node_or_null("/root/GameAudio")
			if ga:
				ga.call("play", "step", null, -16.0, 0.78)
	# The tram you came on pulls away.
	if _tram:
		_tram.position += _tram_dir * delta * clampf(_t * 2.2, 0.0, 9.0)
	# Arrival: the game is already built; go in.
	if k >= 1.0 and not _arrived:
		_arrived = true
		_enter()


func _enter() -> void:
	_leaving = true
	set_process(false)
	_prompt.visible = false
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "door_open", null, -8.0, 0.9)
		ga.set("music_hold", false)
		ga.call("music_stop", 4.0)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.6)
	await tw.finished
	# Drop the walk view before freeing its viewport: a TextureRect pointing at
	# a freed ViewportTexture draws white, which flashed during the fade-out.
	# The opaque backdrop goes too, so the fade reveals the game itself.
	_view.texture = null
	_view.visible = false
	_bg.visible = false
	_free_world()
	if _prebuilt and is_instance_valid(_scene):
		get_tree().call_group("house_back_rooms", "show")
		_set_game_rendering(true)
		_scene.process_mode = Node.PROCESS_MODE_INHERIT
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		for i in 3:
			await get_tree().process_frame
	else:
		# Fallback: plain scene change (builds now, behind the black).
		get_tree().change_scene_to_file(_target)
		for i in 8:
			await get_tree().process_frame
	revealed.emit()
	var out := create_tween()
	out.tween_property(_black, "color:a", 0.0, 0.6)
	await out.finished
	_root.visible = false
	_scene = null
	_cine = false
	_busy = false


# --- Cinematic ---------------------------------------------------------------------

func _start_phase(p: String) -> void:
	_phase = p
	_pt = 0.0
	match p:
		"bus":
			_bus_hum.play()
		"walk":
			_cut()
			_bus_hum.stop()
			_station.queue_free()
			_set_caption("", "")
			_letterbox(false)
		"door":
			_skip.visible = false
			_bus_hum.stop()
			_car.visible = false      # skipped in the middle of the crossing
			_car_hum.stop()
			_car_horn.stop()
			_letterbox(false)



func _cine_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var r := (event as InputEventMouseMotion).relative
		_look += Vector2(r.x, r.y) * 0.0022
		_look.x = clampf(_look.x, -0.75, 0.75)
		_look.y = clampf(_look.y, -0.45, 0.45)
		return
	if not event.is_pressed() or event.is_echo():
		return
	if _phase == "door":
		if event.is_action_pressed("interact") or event is InputEventMouseButton:
			var ga := get_node_or_null("/root/GameAudio")
			if ga:
				ga.call("play", "metal", null, -12.0, 1.6)   # the key in the lock
			_arrived = true
			_enter()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		# Skip straight to the door.
		_xmas_on()
		_cut()
		_start_phase("door")
		get_viewport().set_input_as_handled()


func _cine_process(delta: float) -> void:
	_t += delta
	_pt += delta
	if _tram:
		_tram.position += _tram_dir * delta * clampf(_t * 1.6, 0.0, 8.0)
	# Head-look springs back when the mouse rests.
	_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-delta * 1.4))
	var look_at_p := Vector3.ZERO
	match _phase:
		"bus":
			# From across the tracks at Smíchovské nádraží: your bus to the square leaves.
			var go_t := maxf(_pt - BUS_LEAVES, 0.0)
			var x := go_t * go_t * 0.75
			_bus.position.x = 13.0 - x      # off to the left, along the front of the station
			_bus_hum.pitch_scale = 0.5 + minf(go_t * 0.09, 0.35)
			_bus_hum.volume_db = -27.0 + minf(go_t, 3.0) - maxf(x - 9.0, 0.0) * 0.5
			_cam.position = STATION + Vector3(7.0 - _pt * 0.12, 1.75, 23.6)
			look_at_p = STATION + Vector3(9.5 - minf(x, 18.0) * 0.5, 3.6, 8.0)
			if _pt >= SHOT_BUS:
				_start_phase("walk")
		"walk":
			var k := clampf(_pt / SHOT_WALK, 0.0, 1.0)
			var s := _smooth(k) * 0.4 + k * 0.6
			var RL := _route.get_baked_length()
			var pos := _route.sample_baked(s * RL)
			var ahead := _route.sample_baked(minf(s * RL + 6.0, RL))
			var bob := sin(_t * 9.0) * 0.04
			_cam.position = pos + Vector3(0, EYE + bob, 0)
			var fwd := ahead - pos
			if fwd.length() < 0.5:
				fwd = Vector3(0, 0, -1)
			look_at_p = pos + fwd.normalized() * 10.0 + Vector3(0, EYE - 0.1, 0)
			look_at_p = look_at_p.lerp(LOOK_UP, _smooth((k - 0.86) / 0.14))
			# The head lifts to the house and its turret, and the lights come on.
			var up := clampf((_pt - 1.2) / 2.0, 0.0, 1.0) * (1.0 - clampf((_pt - 8.8) / 2.6, 0.0, 1.0))
			look_at_p = look_at_p.lerp(Vector3(13.6, 27.5, 46.0), _smooth(up))
			_cam.fov = lerpf(68.0, 36.0, _smooth(up))   # the eye settles on the turret
			if _pt > 3.0 and _xmas and not _xmas.visible:
				_xmas_on(true)
			_footsteps(delta, 0.56)
			if k >= 1.0:
				_start_phase("cross")
		"cross":
			look_at_p = _cross(delta)
			if _pt >= SHOT_CROSS:
				_start_phase("door")
		"door":
			_cam.position = DOOR_STAND + Vector3(0, EYE, 0)
			_cam.fov = 68.0
			look_at_p = LOOK_DOOR
			if _pt >= DOOR_WAIT and not _arrived:
				_arrived = true   # nobody pressed E: go in anyway
				_enter()
	if _xmas.visible:
		_flicker()
	if _cam.position.distance_to(look_at_p) > 0.1:
		_cam.look_at(_world.to_global(look_at_p), Vector3.UP)
	_cam.rotate(Vector3.UP, -_look.x)
	_cam.rotate_object_local(Vector3.RIGHT, -_look.y)


func _footsteps(delta: float, every: float) -> void:
	_step_acc += delta
	if _step_acc > every:
		_step_acc = 0.0
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "step", null, -16.0, 0.78)


## Across the street, looking up at the window. Returns where to look.
func _cross(delta: float) -> Vector3:
	var from: Vector3 = FP_ROUTE[-1]
	var jump := CAR_AT - 0.75
	var pos: Vector3
	var walking := true
	if _pt < jump:
		pos = from.lerp(CROSS_STEP, _pt / jump)
	elif _pt < CAR_AT + 2.2:
		pos = CROSS_STEP.lerp(CROSS_BACK, _smooth((_pt - jump) / 0.4))
		walking = false
	else:
		pos = CROSS_BACK.lerp(DOOR_STAND, _smooth((_pt - CAR_AT - 2.2) / (SHOT_CROSS - CAR_AT - 2.2)))
	if walking:
		_footsteps(delta, 0.8)
	# The car: from Štefánikova on the right, gone towards Preslova on the left.
	var x := pos.x + (CAR_AT - _pt) * CAR_SPEED
	var gap := absf(x - pos.x)
	if _pt > CAR_AT - 4.6 and x > -35.0:
		if not _car.visible:
			_car.visible = true
			_car_hum.play()
		_car.position = Vector3(x, 0.0, CAR_Z)
		_car_hum.volume_db = clampf(-14.0 - gap * 0.55, -50.0, -14.0)
		_car_hum.pitch_scale = 1.5 if x > pos.x else 1.15
		if _pt > CAR_AT - 1.25 and not _car.has_meta("honked"):
			_car.set_meta("honked", true)
			_car_horn.play()
	else:
		_car.visible = false
		_car_hum.stop()
	# Eyes on the window, whipped to the headlights, after the car, back, then the door.
	var look := LOOK_UP.lerp(LOOK_DOOR, _smooth((_pt - SHOT_CROSS + 4.0) / 3.5))
	var car_at := Vector3(maxf(x, -18.0), 0.9, CAR_Z)
	var turn := _smooth((_pt - (CAR_AT - 1.2)) / 0.45) * (1.0 - _smooth((_pt - CAR_AT - 1.1) / 1.3))
	var eye := pos + Vector3(0, EYE + (sin(_t * 6.5) * 0.035 if walking else 0.0), 0)
	var a := (look - eye).normalized()
	var b := (car_at - eye).normalized()
	var dir := a.slerp(b, turn)
	# The slipstream shakes you as it goes by.
	var shake := exp(-absf(_pt - CAR_AT) * 3.0) * 0.09
	eye += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * shake
	_cam.position = eye
	_cam.fov = 68.0 + 10.0 * turn
	return eye + dir * 10.0


## The lights in your window: they stutter, and now and then go out for a moment.
func _flicker() -> void:
	var n := sin(_t * 23.0) + sin(_t * 41.3) * 0.7 + sin(_t * 3.1) * 1.2
	var on := n > -0.9 and fmod(_t, 5.3) > 0.45
	for l: Node3D in _xmas.get_children():
		l.visible = on


func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _cut() -> void:
	## A hard cut through a blink of black.
	_black.color.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.08)
	tw.tween_property(_black, "color:a", 0.0, 0.3)


func _letterbox(on: bool) -> void:
	for b in _bars:
		var tw := create_tween()
		tw.tween_property(b, "size:y", BAR_H if on else 0.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		if b.position.y > 0.0 or b.get_meta("bottom", false):
			tw.parallel().tween_property(b, "position:y", 720.0 - (BAR_H if on else 0.0), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _set_caption(small: String, big: String) -> void:
	if _cap_tw:
		_cap_tw.kill()
	_cap_small.text = small
	_cap_big.text = big
	_cap_small.modulate.a = 0.0
	_cap_big.modulate.a = 0.0
	if small == "" and big == "":
		return
	_cap_tw = create_tween()
	_cap_tw.tween_interval(0.9)
	_cap_tw.tween_property(_cap_small, "modulate:a", 1.0, 0.6)
	_cap_tw.parallel().tween_property(_cap_big, "modulate:a", 1.0, 0.9).set_delay(0.25)
	_cap_tw.tween_interval(2.6)
	_cap_tw.tween_property(_cap_small, "modulate:a", 0.0, 0.6)
	_cap_tw.parallel().tween_property(_cap_big, "modulate:a", 0.0, 0.6)


func _xmas_on(blink: bool = false) -> void:
	if _xmas == null or _xmas.visible:
		return
	_xmas.visible = true
	if not blink:
		return
	var tw := create_tween()
	for i in 3:
		tw.tween_callback(func (): _xmas.visible = false).set_delay(0.09)
		tw.tween_callback(func (): _xmas.visible = true).set_delay(0.07)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "switch", null, -20.0, 0.9)


## Christmas lights in your office window, off until the head lifts to them.
func _build_xmas() -> void:
	_xmas = Node3D.new()
	_xmas.visible = false
	_world.add_child(_xmas)
	var cols := [Color(2.2, 0.4, 0.3), Color(0.5, 1.8, 0.6), Color(2.0, 1.5, 0.4), Color(0.5, 0.8, 2.2)]
	for i in 11:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = cols[i % cols.size()]
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.1, 0.05)
		b.mesh = bm
		b.material_override = m
		var x := -0.65 + 1.3 * float(i) / 10.0
		b.position = XMAS + Vector3(x, 0.85 - 0.18 * sin(PI * float(i) / 10.0), 0.12)
		_xmas.add_child(b)
	var l := OmniLight3D.new()
	l.position = XMAS + Vector3(0, 0.3, 1.0)
	l.light_color = Color(1.0, 0.7, 0.55)
	l.light_energy = 1.6
	l.omni_range = 5.0
	_xmas.add_child(l)
	var room := OmniLight3D.new()       # the room behind the glass
	room.position = XMAS + Vector3(0, 0.2, -2.2)
	room.light_color = Color(1.0, 0.72, 0.42)
	room.light_energy = 6.0
	room.omni_range = 6.0
	_xmas.add_child(room)


# --- World -------------------------------------------------------------------------

func _build_world() -> void:
	_free_world()
	_vp = SubViewport.new()
	_vp.size = VIEW
	var game_vp := _scene.get_node("SubViewportContainer/GameViewport") as SubViewport
	_vp.world_3d = game_vp.find_world_3d()
	_vp.use_occlusion_culling = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_view.texture = _vp.get_texture()
	# Film coordinates have the pavement at y = 0.
	_world = Node3D.new()
	_vp.add_child(_world)
	var streets := _scene.find_child("ArbesStreets", true, false)
	_world.position.y = float(streets.get_meta("foot_y"))
	get_tree().call_group("house_back_rooms", "hide")   # not in shot

	# Walk path from the generated data.
	var d := OsmCity.data()
	_curve = Curve3D.new()
	_curve.bake_interval = 0.25
	var walk: Array = d.get("walk", [[60, 50], [13.6, 48.4]])
	for p in walk.slice(0, -1):
		_curve.add_point(Vector3(float(p[0]), 0.0, float(p[1])))
	_curve.add_point(DOOR_STAND)   # at the foot of the steps
	# Round the corners a little.
	for i in range(1, _curve.point_count - 1):
		var a := _curve.get_point_position(i - 1)
		var b := _curve.get_point_position(i)
		var c := _curve.get_point_position(i + 1)
		var tdir := (c - a).normalized() * minf(4.0, minf(a.distance_to(b), b.distance_to(c)) * 0.4)
		_curve.set_point_in(i, -tdir)
		_curve.set_point_out(i, tdir)

	# Sodium streetlamps along the walk: on the kerb of the Štefánikova
	# sidewalk, then the row's lamps from the level.
	var s0 := _curve.get_point_position(0)
	var turn := _curve.get_point_position(2)
	var lamp_pos: Array[Vector3] = []
	var z := s0.z + 2.0
	while z < turn.z - 2.0:
		lamp_pos.append(Vector3(turn.x + 2.4, 0, z))
		z += 15.0
	lamp_pos.append(Vector3(72.0, 0, 51.5))   # the row's own lamps start at x = 58
	for lp in lamp_pos:
		_lamp(lp, Vector3(-1, 0, 0) if lp.z < turn.z - 1.0 else Vector3(0, 0, -1))

	if _cine:
		var foot_y := float(streets.get_meta("foot_y"))
		_near_miss_car(foot_y)
		_station = Node3D.new()
		_station.position = STATION
		_world.add_child(_station)
		SmichovStation.build(_station, foot_y)
		_bus = SmichovStation.bus(_station, foot_y)
		_bus.position.z = SmichovStation.BUS_Z
		_bus.rotation.y = PI
		_bus_hum = AudioStreamPlayer.new()
		_bus_hum.stream = Traffic._engine_sound()
		_bus_hum.volume_db = -27.0
		_world.add_child(_bus_hum)
	else:
		_tram_stop(s0)
	_snow()
	_build_xmas()
	_route = Curve3D.new()
	_route.bake_interval = 0.2
	for i in FP_ROUTE.size():
		_route.add_point(FP_ROUTE[i])
	for i in range(1, FP_ROUTE.size() - 1):
		var a: Vector3 = FP_ROUTE[i - 1]
		var b: Vector3 = FP_ROUTE[i]
		var c: Vector3 = FP_ROUTE[i + 1]
		var td := (c - a).normalized() * minf(2.5, minf(a.distance_to(b), b.distance_to(c)) * 0.4)
		_route.set_point_in(i, -td)
		_route.set_point_out(i, td)
	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.far = 500.0
	_world.add_child(_cam)
	_cam.current = true


func _free_world() -> void:
	if _vp:
		_vp.queue_free()
	_vp = null
	_world = null
	_tram = null


func _box(c: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = m
	mi.position = c
	_world.add_child(mi)
	return mi


func _lamp(at: Vector3, arm: Vector3 = Vector3(0, 0, -1)) -> void:
	## Pole on the kerb with an arm reaching over the sidewalk (toward `arm`).
	var pole := StandardMaterial3D.new()
	pole.albedo_color = Color(0.1, 0.11, 0.1)
	_box(at + Vector3(0, 2.9, 0), Vector3(0.12, 5.8, 0.12), pole)
	var along_x := absf(arm.x) > absf(arm.z)
	_box(at + Vector3(0, 5.75, 0) + arm * 0.5, Vector3(1.0, 0.08, 0.1) if along_x else Vector3(0.1, 0.08, 1.0), pole)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.6, 1.05, 0.55)
	_box(at + Vector3(0, 5.66, 0) + arm * 0.95, Vector3(0.45, 0.1, 0.35) if along_x else Vector3(0.35, 0.1, 0.45), glow)
	var l := OmniLight3D.new()
	l.position = at + Vector3(0, 5.4, 0) + arm * 1.0
	l.light_color = Color(1.0, 0.66, 0.34)
	l.light_energy = 3.4
	l.omni_range = 14.0
	l.omni_attenuation = 1.8
	_world.add_child(l)


func _tram_stop(at: Vector3) -> void:
	## Shelter on the platform and a T3-style tram (red / cream) pulling away
	## along the nearest tram line.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.6, 0.7, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.12, 0.13, 0.14)
	_box(at + Vector3(1.2, 1.2, 0), Vector3(0.06, 2.4, 4.0), glass)
	_box(at + Vector3(1.2, 2.45, 0), Vector3(1.6, 0.1, 4.2), frame)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sign_mat.albedo_color = Color(0.95, 0.95, 0.9)
	_box(at + Vector3(0.6, 2.9, 2.3), Vector3(0.05, 0.5, 0.7), sign_mat)

	var d := OsmCity.data()
	var best := []
	var best_d := 1e9
	for line in d.get("tram", []):
		for i in (line as Array).size() - 1:
			var a := Vector3(line[i][0], 0, line[i][1])
			var b := Vector3(line[i + 1][0], 0, line[i + 1][1])
			var dd := Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at)
			if dd < best_d:
				best_d = dd
				best = [a, b]
	if best.is_empty():
		return
	var a: Vector3 = best[0]
	var b: Vector3 = best[1]
	var p := Geometry3D.get_closest_point_to_segment(at, a, b)
	_tram_dir = (b - a).normalized()
	# Head away from the square (toward smaller z along the line).
	if _tram_dir.z > 0.0:
		_tram_dir = -_tram_dir
	_tram = Node3D.new()
	_tram.position = p + _tram_dir * 6.0
	_tram.rotation.y = atan2(_tram_dir.x, _tram_dir.z)
	_world.add_child(_tram)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.08, 0.06)
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.86, 0.82, 0.68)
	var win := StandardMaterial3D.new()
	win.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win.albedo_color = Color(1.0, 0.92, 0.7)
	for part in [[Vector3(0, 0.9, 0), Vector3(2.5, 1.2, 14.0), red],
			[Vector3(0, 2.1, 0), Vector3(2.5, 1.2, 14.0), cream],
			[Vector3(0, 2.0, 0), Vector3(2.56, 0.7, 12.0), win],
			[Vector3(0, 2.85, 0), Vector3(2.2, 0.3, 13.0), cream]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[1]
		mi.mesh = bm
		mi.material_override = part[2]
		mi.position = part[0]
		_tram.add_child(mi)


func _near_miss_car(foot_y: float) -> void:
	# One of the level's own traffic cars, driven by _cross instead of by Traffic.
	var garage := Traffic.new()
	garage.set_physics_process(false)
	_world.add_child(garage)
	_car = garage._make_car(0, foot_y, 1)["node"]
	_car.rotation.y = PI
	_car_hum = AudioStreamPlayer.new()
	_car_hum.stream = Traffic._engine_sound()
	_world.add_child(_car_hum)
	_car_horn = AudioStreamPlayer.new()
	_car_horn.stream = Traffic._horn_sound()
	_car_horn.volume_db = -12.0
	_world.add_child(_car_horn)


func _snow() -> void:
	var p := GPUParticles3D.new()
	p.amount = 1400
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.visibility_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(60, 1, 40)
	pm.gravity = Vector3(0.3, -1.3, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.3
	pm.direction = Vector3(0, -1, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.9, 0.92, 1.0)
	q.material = m
	p.draw_pass_1 = q
	p.position = Vector3(45, 8, 45)
	_world.add_child(p)


# --- UI ------------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)
	_view = TextureRect.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_view)

	_place = PixelUI.label("ARBESOVO NÁMĚSTÍ", 4, PixelUI.C_TEXT)
	_place.position = Vector2(48, 44)
	_place.visible = false   # loading shows no text but the skip hint
	_root.add_child(_place)
	_sub = PixelUI.label("SMÍCHOV · 24. 12. · 04:41", 2, PixelUI.C_DIM)
	_sub.position = Vector2(50, 100)
	_sub.visible = false   # loading shows no text but the skip hint
	_root.add_child(_sub)
	_tip = PixelUI.label("", 2, Color(0.62, 0.6, 0.55))
	_tip.position = Vector2(48, 720 - 46)
	_tip.visible = false   # loading shows no text but the skip hint
	_root.add_child(_tip)
	# The only text on the loading screen.
	var skip := PixelUI.label("PRESS ANY KEY TO SKIP", 2, Color(0.5, 0.48, 0.44))
	_skip = skip
	skip.position = Vector2(1280 - 48 - PixelUI.font().get_string_size("PRESS ANY KEY TO SKIP",
		HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(2)).x, 720 - 46)
	_root.add_child(skip)
	_status = PixelUI.label("", 3, PixelUI.C_TEXT)
	_status.position = Vector2(1280 - 80, 40)
	_status.visible = false   # loading shows no text but the skip hint
	_root.add_child(_status)
	# Cinematic: letterbox bars, credit captions, the door prompt.
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 1)
		bar.position = Vector2(0, 0 if top else 720 - BAR_H)
		bar.size = Vector2(1280, BAR_H)
		bar.set_meta("bottom", not top)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.visible = false
		_root.add_child(bar)
		_bars.append(bar)
	_cap_small = PixelUI.label("", 2, PixelUI.C_ACCENT)
	_cap_small.position = Vector2(64, 720 - BAR_H - 92)
	_root.add_child(_cap_small)
	_cap_big = PixelUI.label("", 5, PixelUI.C_TEXT)
	_cap_big.position = Vector2(60, 720 - BAR_H - 66)
	_root.add_child(_cap_big)
	_prompt = HBoxContainer.new()
	_prompt.add_theme_constant_override("separation", 12)
	_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt.position = Vector2(0, 720 - 120)
	_prompt.size = Vector2(1280, 30)
	_prompt.add_child(PixelUI.label("E", 3, PixelUI.C_ACCENT))
	_prompt.add_child(PixelUI.label("go in", 3, PixelUI.C_TEXT))
	_prompt.visible = false
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_prompt)

	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black)
	# Title card for chapter cuts (on top of the black).
	_card = PixelUI.label("", 5, PixelUI.C_TEXT)
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.modulate.a = 0.0
	_root.add_child(_card)
