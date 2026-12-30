extends CanvasLayer

## Loading screen (autoload "Loading"): the walk from the tram.
## You get off at the Arbesovo náměstí stop on Štefánikova and walk round the
## corner along the row on the south side of the square to the house's door —
## a low-poly night Smíchov built from OpenStreetMap (OsmCity), rendered small
## and blown up with nearest filtering. The next scene loads on a thread
## meanwhile; at the door the screen goes black and the world is built.
## Any key skips to the door.
##
## A new story opens with the cinematic version instead (GTA IV's opening, much
## lighter): letterboxed establishing shots — the tram pulling away, the
## square — then first person across to the row. No text but the logo. Near the
## house the head lifts to the facade, Christmas lights blink on in your
## third-floor window and the logo lands over the roof. At the door you
## press E (or click) yourself; after a few seconds you go in anyway. The menu theme plays throughout. The mouse looks around.

const VIEW := Vector2i(426, 240)       # render resolution (x3 = 1278x720)
const WALK_TIME := 10.0                 # seconds from the tram to the door
const EYE := 1.66
const TIPS := [
	"T SWITCHES THE FLASHLIGHT. THE BATTERY IS OLD.",
	"HOLD SHIFT TO RUN. HE CAN HEAR YOU RUN.",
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
const SHOT_TRAM := 6.0
const SHOT_SQUARE := 6.5
const SHOT_WALK := 20.0
## First-person route: along the footway on the square's edge, straight across
## the street between two lamps, up to the door.
const FP_ROUTE := [Vector3(46.0, 0.0, 63.9), Vector3(16.5, 0.0, 63.9),
		Vector3(16.5, 0.0, 52.4), Vector3(13.6, 0.0, 51.2)]
const FP_FROM := Vector3(46.0, 0.0, 63.9)
const DOOR_STAND := Vector3(13.6, 0.0, 51.2)
const DOOR_WAIT := 4.5
const XMAS := Vector3(19.4, 16.2, 46.8)     # your office window, 3rd floor
const BAR_H := 88.0
var _cine := false
var _phase := ""            # tram, square, walk, door
var _pt := 0.0              # seconds into the phase
var _look := Vector2.ZERO   # mouse head-look (yaw, pitch), springs back
var _bars: Array[ColorRect] = []
var _cap_small: Label
var _cap_big: Label
var _logo: TextureRect
var _logo_done := false
var _xmas: Node3D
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
	_logo_done = false
	_prompt.visible = false
	_logo.modulate.a = 0.0
	_set_caption("", "")
	for b in _bars:
		b.visible = cinematic
		b.size.y = BAR_H
	_skip.visible = not cinematic   # the cinematic shows no text but the logo
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.set("music_hold", true)
		ga.call("music_start", 3.0)
	_target = path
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
	_build_world()
	# First frames of the walk world compile its shaders: keep those black too.
	for i in 4:
		await get_tree().process_frame
	_arrived = false
	_leaving = false
	_t = 0.0
	if _cine:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_start_phase("tram")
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
	var door := Vector3(13.6, EYE + 0.2, 46.8)
	var look := ahead + Vector3(0, EYE - 0.15, 0)
	if L - s * L < 9.0:
		look = look.lerp(door, clampf(1.0 - (L - s * L) / 9.0, 0.0, 1.0))
	var walking := k < 0.995
	var bob := sin(_t * 10.5) * 0.045 if walking else 0.0
	var sway := sin(_t * 5.25) * 0.03 if walking else 0.0
	_cam.position = pos + Vector3(0, EYE + bob, 0)
	if _cam.position.distance_to(look) > 0.1:
		_cam.look_at(look, Vector3.UP)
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
		"square":
			_cut()
		"walk":
			_cut()
			_set_caption("", "")
			_letterbox(false)
		"door":
			_skip.visible = false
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
		# Skip straight to the door; the logo's moment is skipped with it.
		_logo_done = true
		_logo.modulate.a = 0.0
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
		"tram":
			# Low on the far kerb of Štefánikova; the tram you came on leaves.
			_cam.position = Vector3(83.6, 1.35, 46.0) + Vector3(0.0, 0.0, -0.3) * _pt
			look_at_p = Vector3(86.0, 2.2, 22.0)
			if _pt >= SHOT_TRAM:
				_start_phase("square")
		"square":
			# Crane up over the square toward the row on its south side.
			var k := _smooth(_pt / SHOT_SQUARE)
			_cam.position = Vector3(44.0, 2.2, 80.0).lerp(Vector3(36.0, 9.0, 76.0), k)
			look_at_p = Vector3(24.0, 9.0, 46.0).lerp(Vector3(18.0, 11.0, 46.0), k)
			if _pt >= SHOT_SQUARE:
				_start_phase("walk")
		"walk", "door":
			var k := 1.0 if _phase == "door" else clampf(_pt / SHOT_WALK, 0.0, 1.0)
			var s := _smooth(k) * 0.4 + k * 0.6
			var RL := _route.get_baked_length()
			var pos := _route.sample_baked(s * RL)
			var ahead := _route.sample_baked(minf(s * RL + 6.0, RL))
			var walking := _phase == "walk"
			var bob := sin(_t * 9.0) * 0.04 if walking else 0.0
			_cam.position = pos + Vector3(0, EYE + bob, 0)
			var door := Vector3(13.6, EYE + 0.1, 47.3)
			var fwd := ahead - pos
			if fwd.length() < 0.5:
				fwd = Vector3(0, 0, -1)
			look_at_p = pos + fwd.normalized() * 10.0 + Vector3(0, EYE - 0.1, 0)
			look_at_p = look_at_p.lerp(door, clampf((k - 0.82) / 0.18, 0.0, 1.0))
			# The head lifts to the house and its turret: lights on, then the logo.
			var up := clampf((k - 0.06) / 0.1, 0.0, 1.0) * (1.0 - clampf((k - 0.44) / 0.14, 0.0, 1.0))
			look_at_p = look_at_p.lerp(Vector3(13.6, 24.0, 44.6), _smooth(up))
			_cam.fov = lerpf(68.0, 36.0, _smooth(up))   # the eye settles on the turret
			if walking and k > 0.15 and _xmas and not _xmas.visible:
				_xmas_on(true)
			if walking and k > 0.2 and not _logo_done:
				_logo_done = true
				_logo_land()
			if walking:
				_step_acc += delta
				if _step_acc > 0.56:
					_step_acc = 0.0
					var ga := get_node_or_null("/root/GameAudio")
					if ga:
						ga.call("play", "step", null, -16.0, 0.78)
				if k >= 1.0:
					_start_phase("door")
			elif _pt >= DOOR_WAIT and not _arrived:
				_arrived = true   # nobody pressed E: go in anyway
				_enter()
	if _cam.position.distance_to(look_at_p) > 0.1:
		_cam.look_at(look_at_p, Vector3.UP)
	_cam.rotate(Vector3.UP, -_look.x)
	_cam.rotate_object_local(Vector3.RIGHT, -_look.y)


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


func _logo_land() -> void:
	var boom := AudioStreamPlayer.new()
	boom.stream = _hit()
	boom.volume_db = -4.0
	add_child(boom)
	boom.play()
	boom.finished.connect(boom.queue_free)
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2(1.18, 1.18)
	_logo.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_logo, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_property(_logo, "modulate:a", 0.0, 1.2)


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


## The house as it stands on the square: cream neo-renaissance walls, a green
## copper mansard with dormers, and over the door a risalit with a gable, two
## oculi and a steep pavilion roof carrying a little lantern turret with an
## onion cap and a spike.
const EAVES := 17.0


func _build_house() -> void:
	var walls := OsmCity.single({"p": [[0, 0], [26, 0], [26, 46.8], [0, 46.8]], "h": EAVES,
		"kind": "res"}, 0.0, 0.3, 0.45)
	_world.add_child(walls)
	var ris := OsmCity.single({"p": [[9.1, 46.8], [18.1, 46.8], [18.1, 47.25], [9.1, 47.25]],
		"h": EAVES + 0.4, "kind": "res"}, 0.0, 0.3, 0.45)
	_world.add_child(ris)
	var copper := StandardMaterial3D.new()
	copper.albedo_color = Color(0.3, 0.46, 0.41)
	copper.roughness = 0.55
	copper.metallic = 0.3
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.82, 0.8, 0.74)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.06, 0.07)
	var warm := StandardMaterial3D.new()
	warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm.albedo_color = Color(1.0, 0.8, 0.5)

	# Mansard: steep copper slopes up from the cornice, flat deck on top.
	_box(Vector3(13.0, EAVES + 0.15, 23.4), Vector3(26.6, 0.3, 47.4), cream)   # cornice
	_world.add_child(_frustum(Rect2(0, 0, 26, 46.8), 1.8, EAVES + 0.3, 3.6, copper))
	# Dormers along the square side, skipping the risalit.
	for x in [2.6, 6.2, 20.8, 24.0]:
		_box(Vector3(x, EAVES + 1.6, 46.1), Vector3(1.3, 1.7, 1.2), cream)
		_box(Vector3(x, EAVES + 2.55, 46.1), Vector3(1.5, 0.25, 1.4), copper)
		_box(Vector3(x, EAVES + 1.5, 46.72), Vector3(0.7, 1.0, 0.05), warm if x > 20.0 else dark)
	# Railing along the roof deck.
	_box(Vector3(13.0, EAVES + 4.2, 44.9), Vector3(22.4, 0.5, 0.06), dark)

	# Risalit gable: attic wall, a segmental pediment, two round windows.
	_box(Vector3(13.6, EAVES + 1.6, 47.0), Vector3(8.4, 2.8, 0.5), cream)
	var ped := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 1.6
	pc.bottom_radius = 1.6
	pc.height = 0.5
	pc.radial_segments = 20
	ped.mesh = pc
	ped.material_override = cream
	ped.rotation.x = PI * 0.5
	ped.position = Vector3(13.6, EAVES + 2.6, 47.0)
	_world.add_child(ped)
	for ox in [-2.6, 2.6]:
		var oc := MeshInstance3D.new()
		var om := CylinderMesh.new()
		om.top_radius = 0.42
		om.bottom_radius = 0.42
		om.height = 0.1
		oc.mesh = om
		oc.material_override = dark
		oc.rotation.x = PI * 0.5
		oc.position = Vector3(13.6 + ox, EAVES + 1.5, 47.27)
		_world.add_child(oc)
	_box(Vector3(13.6, EAVES + 1.55, 47.27), Vector3(1.4, 0.9, 0.08), dark)   # middle window

	# Pavilion roof over the risalit, steeper and higher than the mansard.
	var pav := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.16
	pm.bottom_radius = 1.0
	pm.height = 1.0
	pm.radial_segments = 4
	pm.rings = 1
	pav.mesh = pm
	pav.material_override = copper
	pav.rotation.y = PI * 0.25
	var pav_root := Node3D.new()
	pav_root.position = Vector3(13.6, EAVES + 2.0 + 3.4, 44.6)
	pav_root.add_child(pav)
	pav_root.scale = Vector3(7.6 / 1.414, 6.8, 6.0 / 1.414)
	_world.add_child(pav_root)
	var top_y := EAVES + 2.0 + 6.8
	# Lantern turret: railing deck, open octagonal drum, onion cap, spike, ball.
	_cyl(Vector3(13.6, top_y + 0.1, 44.6), 1.05, 1.05, 0.2, 8, dark)
	_cyl(Vector3(13.6, top_y + 0.5, 44.6), 1.0, 1.0, 0.6, 8, dark)       # railing
	_cyl(Vector3(13.6, top_y + 1.5, 44.6), 0.62, 0.62, 2.0, 8, copper)   # drum
	_cyl(Vector3(13.6, top_y + 1.5, 44.6), 0.5, 0.5, 1.3, 8, warm)       # its openings, lit
	var onion := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.75
	sm.height = 1.3
	sm.radial_segments = 12
	sm.rings = 6
	onion.mesh = sm
	onion.material_override = copper
	onion.position = Vector3(13.6, top_y + 2.95, 44.6)
	_world.add_child(onion)
	_cyl(Vector3(13.6, top_y + 4.3, 44.6), 0.03, 0.28, 1.8, 8, copper)  # spike
	var ball := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.12
	bs.height = 0.24
	ball.mesh = bs
	ball.material_override = copper
	ball.position = Vector3(13.6, top_y + 4.9, 44.6)
	_world.add_child(ball)
	# Soft floodlight from the square so the copper and the turret read at night.
	var flood := SpotLight3D.new()
	flood.position = Vector3(13.6, 6.0, 64.0)
	flood.light_color = Color(0.85, 0.9, 1.0)
	flood.light_energy = 4.0
	flood.spot_range = 50.0
	flood.spot_angle = 16.0
	flood.spot_attenuation = 0.6
	_world.add_child(flood)
	flood.look_at(Vector3(13.6, EAVES + 4.0, 45.0), Vector3.UP)
	# Chimneys on the far slopes.
	for c in [Vector3(4.0, EAVES + 4.4, 30.0), Vector3(22.0, EAVES + 4.4, 12.0), Vector3(5.0, EAVES + 4.4, 8.0)]:
		_box(c, Vector3(0.8, 2.0, 1.0), cream)


func _cyl(at: Vector3, top: float, bottom: float, h: float, seg: int, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = m
	mi.position = at
	_world.add_child(mi)


## A hipped mansard body: slopes from `r` at y up to `r` inset by `inset`.
func _frustum(r: Rect2, inset: float, y: float, rise: float, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
	var hi := [Vector3(r.position.x + inset, y + rise, r.position.y + inset),
		Vector3(r.end.x - inset, y + rise, r.position.y + inset),
		Vector3(r.end.x - inset, y + rise, r.end.y - inset),
		Vector3(r.position.x + inset, y + rise, r.end.y - inset)]
	for i in 4:
		var j := (i + 1) % 4
		for v in [lo[i], hi[j], lo[j], lo[i], hi[i], hi[j]]:
			st.add_vertex(v)
	for v in [hi[0], hi[2], hi[1], hi[0], hi[3], hi[2]]:
		st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mi


## Christmas lights in your office window, off until the head lifts to them.
func _build_xmas() -> void:
	_xmas = Node3D.new()
	_xmas.visible = false
	_world.add_child(_xmas)
	var frame := StandardMaterial3D.new()
	frame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frame.albedo_color = Color(0.35, 0.22, 0.12)
	var pane := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(1.5, 2.0, 0.05)
	pane.mesh = pb
	pane.material_override = frame
	pane.position = XMAS + Vector3(0, 0, 0.06)
	_xmas.add_child(pane)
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


func _hit() -> AudioStreamWAV:
	## The logo's low boom (same voice as the studio ident's).
	var rate := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := int(rate * 2.4)
	var data := PackedByteArray()
	data.resize(n * 2)
	var st := 0.0
	for i in n:
		var t := float(i) / rate
		st += (rng.randf_range(-1.0, 1.0) - st) * 0.08
		var boom := sin(TAU * (48.0 - 14.0 * t) * t) * exp(-t * 2.4)
		var v := tanh((boom + st * 2.2 * exp(-t * 3.5)) * 1.4) * minf(t / 0.004, 1.0) * 0.8
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s


# --- World -------------------------------------------------------------------------

func _build_world() -> void:
	_free_world()
	_vp = SubViewport.new()
	_vp.size = VIEW
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_view.texture = _vp.get_texture()
	_world = Node3D.new()
	_vp.add_child(_world)

	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/night_sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.25, 0.38)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.035, 0.06)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38, 30, 0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.08
	_world.add_child(moon)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	ground.mesh = pm
	ground.position = Vector3(13, -0.01, 22)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.4, 0.41, 0.45)   # slushy pavement: dark except under the lamps
	gm.roughness = 0.6
	ground.material_override = gm
	_world.add_child(ground)

	OsmCity.build(_world, 0.0, {"centre": Vector3(40, 0, 45), "lit_ratio": 0.12, "light": 0.45})
	# The house itself (massing with the same facade shader) + its door.
	_build_house()
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.16, 0.09, 0.05)
	_box(Vector3(13.6, 1.45, 47.3), Vector3(2.6, 2.9, 0.1), door_mat)
	var fan := StandardMaterial3D.new()
	fan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fan.albedo_color = Color(1.0, 0.78, 0.45)
	_box(Vector3(13.6, 3.2, 47.3), Vector3(2.6, 0.5, 0.1), fan)
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(13.6, 3.6, 48.0)
	lantern.light_color = Color(1.0, 0.75, 0.45)
	lantern.light_energy = 2.0
	lantern.omni_range = 7.0
	_world.add_child(lantern)

	# Walk path from the generated data.
	var d := OsmCity.data()
	_curve = Curve3D.new()
	_curve.bake_interval = 0.25
	var walk: Array = d.get("walk", [[60, 50], [13.6, 48.4]])
	for p in walk:
		_curve.add_point(Vector3(float(p[0]), 0.0, float(p[1])))
	# Round the corners a little.
	for i in range(1, _curve.point_count - 1):
		var a := _curve.get_point_position(i - 1)
		var b := _curve.get_point_position(i)
		var c := _curve.get_point_position(i + 1)
		var tdir := (c - a).normalized() * minf(4.0, minf(a.distance_to(b), b.distance_to(c)) * 0.4)
		_curve.set_point_in(i, -tdir)
		_curve.set_point_out(i, tdir)

	# Sodium streetlamps along the walk: on the kerb of the Štefánikova
	# sidewalk, then along the row's sidewalk. They're the only real light.
	var s0 := _curve.get_point_position(0)
	var turn := _curve.get_point_position(2)
	var lamp_pos: Array[Vector3] = []
	var z := s0.z + 2.0
	while z < turn.z - 2.0:
		lamp_pos.append(Vector3(turn.x + 2.4, 0, z))
		z += 15.0
	var x := turn.x - 6.0
	while x > 4.0:
		lamp_pos.append(Vector3(x, 0, 52.6))
		x -= 16.0
	for lp in lamp_pos:
		_lamp(lp, Vector3(-1, 0, 0) if lp.z < turn.z - 1.0 else Vector3(0, 0, -1))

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
	# Cinematic: letterbox bars, credit captions, the logo, the door prompt.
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
	_logo = TextureRect.new()
	_logo.texture = PixelUI.tex("logo_pixel.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo.size = _logo.texture.get_size() * 4.0
	_logo.position = Vector2((1280 - _logo.size.x) * 0.5, 720 - 96 - _logo.size.y).round()
	_logo.modulate.a = 0.0
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_logo)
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
