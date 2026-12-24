extends CanvasLayer

## Loading screen (autoload "Loading"): the walk from the tram.
## You get off at the Arbesovo náměstí stop on Štefánikova and walk round the
## corner along the row on the south side of the square to the house's door —
## a low-poly night Smíchov built from OpenStreetMap (OsmCity), rendered small
## and blown up with nearest filtering. The next scene loads on a thread
## meanwhile; at the door the screen goes black and the world is built.
## Any key skips to the door.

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
var _busy := false
var _target := ""
var _t := 0.0
var _arrived := false
var _leaving := false
var _step_acc := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_build_ui()
	_root.visible = false
	set_process(false)


func is_busy() -> bool:
	return _busy


## Loads `path` behind the walk and switches to it.
func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_target = path
	_t = 0.0
	_arrived = false
	_leaving = false
	_build_world()
	_tip.text = "TIP: " + str(TIPS[_rng.randi() % TIPS.size()])
	_status.text = ""
	_root.visible = true
	_black.color.a = 1.0
	_place.modulate.a = 0.0
	_sub.modulate.a = 0.0
	ResourceLoader.load_threaded_request(path, "PackedScene", true)
	set_process(true)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 0.0, 0.8)
	tw.tween_interval(0.4)
	tw.tween_property(_place, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(_sub, "modulate:a", 1.0, 0.6).set_delay(0.3)
	tw.tween_interval(3.2)
	tw.tween_property(_place, "modulate:a", 0.0, 0.8)
	tw.parallel().tween_property(_sub, "modulate:a", 0.0, 0.8)


func _input(event: InputEvent) -> void:
	if not _busy or _arrived:
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
			and event.is_pressed():
		_t = maxf(_t, WALK_TIME - 0.6)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _leaving:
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
	# Arrival: wait for the load, then go in.
	var st := ResourceLoader.load_threaded_get_status(_target)
	if k >= 1.0 and not _arrived:
		_arrived = true
	if _arrived:
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_enter()
		elif st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_status.text = "\u2026"
		else:
			_enter()


func _enter() -> void:
	_leaving = true
	set_process(false)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "door_open", null, -8.0, 0.9)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.6)
	await tw.finished
	_status.text = ""
	var packed: PackedScene = null
	if ResourceLoader.load_threaded_get_status(_target) == ResourceLoader.THREAD_LOAD_LOADED:
		packed = ResourceLoader.load_threaded_get(_target) as PackedScene
	_free_world()
	await get_tree().process_frame
	if packed:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(_target)
	# The level builds during the new scene's first frames; stay black, then reveal.
	for i in 6:
		await get_tree().process_frame
	var out := create_tween()
	out.tween_property(_black, "color:a", 0.0, 0.7)
	await out.finished
	_root.visible = false
	_busy = false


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
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.5)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.1, 0.15)
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38, 30, 0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.35
	_world.add_child(moon)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	ground.mesh = pm
	ground.position = Vector3(13, -0.01, 22)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.46, 0.48, 0.52)   # slushy, snow-dusted pavement
	gm.roughness = 0.6
	ground.material_override = gm
	_world.add_child(ground)

	OsmCity.build(_world, 0.0, {"centre": Vector3(40, 0, 45), "lit_ratio": 0.16})
	# The house itself (massing with the same facade shader) + its door.
	var house := OsmCity.single({"p": [[0, 0], [26, 0], [26, 46.8], [0, 46.8]], "h": 20.2,
		"kind": "res", "pitched": true}, 0.0, 0.3)
	_world.add_child(house)
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.16, 0.09, 0.05)
	_box(Vector3(13.6, 1.45, 46.86), Vector3(2.6, 2.9, 0.1), door_mat)
	var fan := StandardMaterial3D.new()
	fan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fan.albedo_color = Color(1.0, 0.78, 0.45)
	_box(Vector3(13.6, 3.2, 46.86), Vector3(2.6, 0.5, 0.1), fan)
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(13.6, 3.6, 47.6)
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

	# Sodium streetlamps along the walk (outer kerb of the sidewalk).
	var lamp_pos: Array[Vector3] = []
	var x := 70.0
	while x > 0.0:
		lamp_pos.append(Vector3(x, 0, 52.6))
		x -= 19.0
	var s0 := _curve.get_point_position(0)
	lamp_pos.append(s0 + Vector3(-3.0, 0, 4.0))
	for lp in lamp_pos:
		_lamp(lp)

	_tram_stop(s0)
	_snow()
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


func _lamp(at: Vector3) -> void:
	var pole := StandardMaterial3D.new()
	pole.albedo_color = Color(0.1, 0.11, 0.1)
	_box(at + Vector3(0, 2.9, 0), Vector3(0.12, 5.8, 0.12), pole)
	_box(at + Vector3(0, 5.75, -0.5), Vector3(0.1, 0.08, 1.0), pole)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.72, 0.4)
	_box(at + Vector3(0, 5.66, -0.95), Vector3(0.35, 0.1, 0.45), glow)
	var l := OmniLight3D.new()
	l.position = at + Vector3(0, 5.4, -1.0)
	l.light_color = Color(1.0, 0.66, 0.34)
	l.light_energy = 3.2
	l.omni_range = 18.0
	l.omni_attenuation = 1.4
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
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_view = TextureRect.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_view)

	_place = PixelUI.label("ARBESOVO NÁMĚSTÍ", 4, PixelUI.C_TEXT)
	_place.position = Vector2(48, 44)
	_root.add_child(_place)
	_sub = PixelUI.label("SMÍCHOV · 24. 12. · 04:41", 2, PixelUI.C_DIM)
	_sub.position = Vector2(50, 100)
	_root.add_child(_sub)
	_tip = PixelUI.label("", 2, Color(0.62, 0.6, 0.55))
	_tip.position = Vector2(48, 720 - 46)
	_root.add_child(_tip)
	var skip := PixelUI.label("ANY KEY: SKIP", 2, Color(0.42, 0.4, 0.37))
	skip.position = Vector2(1280 - 210, 720 - 46)
	_root.add_child(skip)
	_status = PixelUI.label("", 3, PixelUI.C_TEXT)
	_status.position = Vector2(1280 - 80, 40)
	_root.add_child(_status)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black)
