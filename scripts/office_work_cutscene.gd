extends Node
class_name OfficeWorkCutscene

## First-person office couch beat: sit → laptop out → code → pack → stand.

signal finished
signal coding_requested

const SIT_EYE_Y := 1.05
const SIT_PITCH := -0.42
const CODE_PITCH := -0.55
const LAPTOP_OPEN_DEG := 110.0
const TEX_SILVER := "res://assets/textures/furniture/macbook_silver.png"
const TEX_SCREEN := "res://assets/textures/furniture/macbook_screen.png"

var _playing: bool = false
var _player: PlayerController
var _spot: Node3D
var _props: Node3D
var _laptop: Node3D
var _lid: Node3D
var _coding_done: bool = false


func is_playing() -> bool:
	return _playing


func notify_coding_done() -> void:
	_coding_done = true


func play(spot: Node3D, player: PlayerController) -> void:
	if _playing or player == null:
		return
	_playing = true
	_coding_done = false
	_spot = spot
	_player = player
	_run()


func abort_and_cleanup() -> void:
	_cleanup_props()
	if _player:
		if _player.has_method("reset_eye_height"):
			_player.reset_eye_height(0.2)
		if _player.has_method("clear_view_roll"):
			_player.clear_view_roll(0.2)
		if _player.has_method("look_release"):
			_player.look_release()
	_playing = false


func _run() -> void:
	await _beat_sit()
	await _beat_laptop_out()
	coding_requested.emit()
	await _beat_coding()
	await _beat_pack_up()
	await _beat_stand()
	_cleanup_props()
	_playing = false
	finished.emit()


func _beat_sit() -> void:
	if _player == null:
		return
	_player.set_story_locked(true)
	_seat_player_at_couch()
	if _player.has_method("punch_fov"):
		_player.punch_fov(-10.0, 0.35)
	if _player.has_method("set_view_roll"):
		_player.set_view_roll(5.0, 0.7)
	if _player.has_method("tween_eye_height"):
		_player.tween_eye_height(SIT_EYE_Y, 1.15)
	if _player.has_method("set_look_pitch"):
		_player.set_look_pitch(SIT_PITCH, 1.0)
	if _player.has_method("set_bob_mul"):
		_player.set_bob_mul(0.35)
	await get_tree().create_timer(1.2).timeout


func _beat_laptop_out() -> void:
	if _player == null or _player.camera == null:
		return
	_props = Node3D.new()
	_props.name = "OfficeViewProps"
	_player.camera.add_child(_props)

	_laptop = _build_open_macbook(_props)
	_laptop.position = Vector3(0.08, -0.55, -0.35)
	_laptop.rotation_degrees = Vector3(-8.0, -12.0, 6.0)
	_lid = _laptop.get_node_or_null("Lid") as Node3D
	if _lid:
		_lid.rotation.x = 0.0  # start closed

	_build_mug(_props)
	_build_phone(_props)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_laptop, "position", Vector3(0.06, -0.28, -0.42), 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_laptop, "rotation_degrees", Vector3(-18.0, -8.0, 4.0), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _lid:
		tw.tween_property(_lid, "rotation:x", deg_to_rad(-LAPTOP_OPEN_DEG), 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.25)
	if _player.has_method("set_look_pitch"):
		_player.set_look_pitch(CODE_PITCH, 0.7)
	await tw.finished
	await get_tree().create_timer(0.25).timeout


func _beat_coding() -> void:
	## Story owns dialogue + trauma; we wait until coding timer completes.
	var guard := 30.0
	while not _coding_done and guard > 0.0:
		await get_tree().create_timer(0.2).timeout
		guard -= 0.2
		# Subtle “typing” pitch wobble.
		if _player and _player.has_method("set_look_pitch") and randf() < 0.35:
			_player.set_look_pitch(CODE_PITCH + randf_range(-0.04, 0.03), 0.25)


func _beat_pack_up() -> void:
	if _laptop == null:
		return
	var tw := create_tween()
	tw.set_parallel(true)
	if _lid:
		tw.tween_property(_lid, "rotation:x", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_laptop, "position", Vector3(0.1, -0.62, -0.3), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(0.2)
	if _player and _player.has_method("set_look_pitch"):
		_player.set_look_pitch(SIT_PITCH * 0.6, 0.5)
	await tw.finished
	_cleanup_props()


func _beat_stand() -> void:
	if _player == null:
		return
	if _player.has_method("clear_view_roll"):
		_player.clear_view_roll(0.55)
	if _player.has_method("punch_fov"):
		_player.punch_fov(8.0, 0.3)
	if _player.has_method("reset_eye_height"):
		_player.reset_eye_height(1.1)
	if _player.has_method("set_look_pitch"):
		_player.set_look_pitch(0.0, 0.9)
	if _player.has_method("set_bob_mul"):
		_player.set_bob_mul(1.0)
	await get_tree().create_timer(1.15).timeout
	if _player.has_method("look_release"):
		_player.look_release()


func _seat_player_at_couch() -> void:
	if _player == null or _spot == null:
		return
	# Office couches face into the room along +basis.z (same as Petr seating).
	var forward := _spot.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0, 0, 1)
	else:
		forward = forward.normalized()
	var seat := _spot.global_position + forward * 0.4
	seat.y = _player.global_position.y
	_player.global_position = seat
	if _player.has_method("face_toward"):
		_player.face_toward(seat + forward)


func _cleanup_props() -> void:
	if _props != null and is_instance_valid(_props):
		_props.queue_free()
	_props = null
	_laptop = null
	_lid = null


# --- View-model props (camera-local) ----------------------------------------

func _build_open_macbook(parent: Node3D) -> Node3D:
	## Silver 14" MacBook Pro: thin unibody deck with a chamfered underside,
	## black keyboard well flanked by speaker grilles, big trackpad, finger
	## notch, black-bezel display with a notch. Lid is child "Lid", hinged at
	## the back edge, closed at rotation.x = 0, opens to negative angles.
	var silver := _metal_mat(Color(0.8, 0.81, 0.83), 0.32)
	var silver_dark := _metal_mat(Color(0.62, 0.63, 0.66), 0.4)
	var black := _metal_mat(Color(0.03, 0.03, 0.035), 0.55, 0.0)
	var key_mat := _metal_mat(Color(0.07, 0.07, 0.08), 0.7, 0.0)
	var pad_mat := _metal_mat(Color(0.74, 0.75, 0.78), 0.18)
	var node := Node3D.new()
	node.name = "MacBookOpen"
	parent.add_child(node)
	var w := 0.31          # width
	var d := 0.22          # depth
	var t := 0.0155        # deck thickness
	var lid_t := 0.0065

	# Deck: top slab + narrower lower slab = the chamfered unibody edge.
	_add_box(node, Vector3(0.0, t * 0.68, 0.0), Vector3(w, t * 0.64, d), silver)
	_add_box(node, Vector3(0.0, t * 0.18, 0.0), Vector3(w - 0.008, t * 0.36, d - 0.008), silver_dark)
	var top := t + 0.0004
	# Keyboard well (back half) with a 6 x 14 key grid.
	var kb_w := 0.25
	var kb_d := 0.1
	var kb_z := -d * 0.5 + 0.018 + kb_d * 0.5
	_add_box(node, Vector3(0.0, top - 0.0003, kb_z), Vector3(kb_w, 0.0008, kb_d), black)
	var cols := 14
	var rows := 6
	var kw := kb_w / cols
	var kd := kb_d / rows
	for r in rows:
		for c in cols:
			var kx := -kb_w * 0.5 + kw * (c + 0.5)
			var kz := kb_z - kb_d * 0.5 + kd * (r + 0.5)
			var sz := Vector3(kw * 0.82, 0.0012, kd * (0.5 if r == 0 else 0.8))
			if r == rows - 1 and c >= 4 and c <= 9:
				if c != 4:
					continue   # one long space bar
				sz.x = kw * 6.0 - kw * 0.18
				kx = -kb_w * 0.5 + kw * 7.0
			_add_box(node, Vector3(kx, top + 0.0002, kz), sz, key_mat)
	# Speaker grilles either side of the keyboard.
	for sx in [-1.0, 1.0]:
		_add_box(node, Vector3(sx * (kb_w * 0.5 + 0.012), top - 0.0002, kb_z), Vector3(0.012, 0.0006, kb_d), black)
	# Trackpad and the finger notch in the front edge.
	_add_box(node, Vector3(0.0, top - 0.0002, d * 0.5 - 0.012 - 0.04), Vector3(0.13, 0.0006, 0.08), pad_mat)
	_add_box(node, Vector3(0.0, t * 0.82, d * 0.5 - 0.0025), Vector3(0.05, t * 0.3, 0.006), silver_dark)
	# Hinge barrel.
	var hinge := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0045
	cyl.bottom_radius = 0.0045
	cyl.height = w * 0.78
	cyl.radial_segments = 10
	hinge.mesh = cyl
	hinge.material_override = black
	hinge.rotation.z = PI * 0.5
	hinge.position = Vector3(0.0, t + 0.001, -d * 0.5 + 0.002)
	hinge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(hinge)

	# Lid: silver back, black glass front with the display and the notch.
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0.0, t, -d * 0.5)
	node.add_child(lid)
	_add_box(lid, Vector3(0.0, lid_t * 0.5, d * 0.5), Vector3(w, lid_t, d), silver)
	_add_box(lid, Vector3(0.0, -0.0006, d * 0.5), Vector3(w - 0.002, 0.0012, d - 0.002), black)
	# Display: a quad facing the keyboard (-Y), its top towards the lid's far edge.
	var disp := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(w - 0.014, d - 0.018)
	disp.mesh = quad
	disp.material_override = _screen_mat()
	disp.rotation.x = PI * 0.5
	disp.position = Vector3(0.0, -0.0016, d * 0.5 - 0.002)
	disp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lid.add_child(disp)
	_add_box(lid, Vector3(0.0, -0.0034, d - 0.009), Vector3(0.03, 0.001, 0.0075), black)   # notch
	# The display throws a little cold light on the keys.
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.7, 0.82, 1.0)
	glow.light_energy = 0.35
	glow.omni_range = 0.45
	glow.shadow_enabled = false
	glow.position = Vector3(0.0, -0.06, d * 0.5)
	lid.add_child(glow)
	return node


static var _screen_tex: ImageTexture


## A dark-theme code editor: menu bar, file sidebar, tabs, syntax-coloured lines.
func _screen_mat() -> StandardMaterial3D:
	if _screen_tex == null:
		var W := 640
		var H := 400
		var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.105, 0.11, 0.14))
		img.fill_rect(Rect2i(0, 0, W, 14), Color(0.17, 0.17, 0.2))          # menu bar
		img.fill_rect(Rect2i(W / 2 - 40, 0, 80, 14), Color(0, 0, 0))        # notch area
		img.fill_rect(Rect2i(0, 14, 120, H - 14), Color(0.085, 0.09, 0.115)) # sidebar
		img.fill_rect(Rect2i(120, 14, W - 120, 20), Color(0.075, 0.08, 0.1)) # tab strip
		img.fill_rect(Rect2i(124, 16, 90, 18), Color(0.105, 0.11, 0.14))     # active tab
		img.fill_rect(Rect2i(0, H - 12, W, 12), Color(0.2, 0.35, 0.75))      # status bar
		var rng := RandomNumberGenerator.new()
		rng.seed = 4747
		# Sidebar file list.
		for i in 18:
			var y := 24 + i * 14
			img.fill_rect(Rect2i(10 + (8 if i % 4 else 0), y, rng.randi_range(40, 90), 5), Color(0.5, 0.52, 0.58))
		# Code.
		var pal := [Color(0.78, 0.47, 0.87), Color(0.38, 0.69, 0.94), Color(0.6, 0.8, 0.45),
			Color(0.9, 0.75, 0.45), Color(0.8, 0.82, 0.86), Color(0.45, 0.5, 0.56)]
		var indent := 0
		for i in 24:
			var y := 44 + i * 14
			img.fill_rect(Rect2i(128, y, 14, 5), Color(0.32, 0.34, 0.4))     # line number
			if rng.randf() < 0.12:
				continue
			indent = clampi(indent + rng.randi_range(-1, 1), 0, 4)
			var x := 156 + indent * 18
			for t in rng.randi_range(1, 5):
				var tw := rng.randi_range(14, 70)
				if x + tw > W - 20:
					break
				img.fill_rect(Rect2i(x, y, tw, 6), pal[rng.randi() % pal.size()])
				x += tw + 7
		img.fill_rect(Rect2i(300, 44 + 13 * 14 - 1, 2, 9), Color(0.95, 0.95, 0.95)) # caret
		_screen_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _screen_tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _metal_mat(col: Color, rough: float, metal := 0.65) -> StandardMaterial3D:
	## Lit aluminium, with a faint self-light so it never drops to black in a
	## dark office.
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = 0.7
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.06
	return m


func _build_mug(parent: Node3D) -> void:
	var mat := _make_mat("", Color(0.82, 0.78, 0.72))
	var mug := Node3D.new()
	mug.name = "Mug"
	mug.position = Vector3(-0.16, -0.32, -0.38)
	parent.add_child(mug)
	_add_box(mug, Vector3(0.0, 0.04, 0.0), Vector3(0.045, 0.08, 0.045), mat)
	_add_box(mug, Vector3(0.03, 0.04, 0.0), Vector3(0.012, 0.035, 0.018), mat)


func _build_phone(parent: Node3D) -> void:
	var body := _make_mat("", Color(0.12, 0.12, 0.14))
	var glass := _make_mat("", Color(0.15, 0.35, 0.55), true)
	var phone := Node3D.new()
	phone.name = "Phone"
	phone.position = Vector3(0.2, -0.3, -0.36)
	phone.rotation_degrees = Vector3(70.0, 15.0, 8.0)
	parent.add_child(phone)
	_add_box(phone, Vector3.ZERO, Vector3(0.035, 0.008, 0.07), body)
	_add_box(phone, Vector3(0.0, 0.005, 0.0), Vector3(0.03, 0.002, 0.06), glass)


func _make_mat(tex_path: String, fallback: Color, emissive: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = fallback
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if tex_path != "" and ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path) as Texture2D
		mat.albedo_color = Color.WHITE
	if emissive:
		mat.emission_enabled = true
		mat.emission = Color(0.35, 0.55, 0.7) if tex_path.find("screen") >= 0 else fallback
		mat.emission_energy_multiplier = 0.85
	return mat


func _add_box(parent: Node3D, center: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = center
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
