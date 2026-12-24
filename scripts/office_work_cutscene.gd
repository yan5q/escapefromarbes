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
	var silver := _make_mat(TEX_SILVER, Color(0.72, 0.74, 0.76))
	var screen := _make_mat(TEX_SCREEN, Color(0.05, 0.06, 0.08), true)
	var node := Node3D.new()
	node.name = "MacBookOpen"
	parent.add_child(node)
	var base_w := 0.28
	var base_d := 0.19
	var base_t := 0.01
	var lid_t := 0.008
	_add_box(node, Vector3(0.0, base_t * 0.5, 0.0), Vector3(base_w, base_t, base_d), silver)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0.0, base_t, -base_d * 0.5)
	node.add_child(lid)
	_add_box(lid, Vector3(0.0, lid_t * 0.5, base_d * 0.5), Vector3(base_w, lid_t, base_d), silver)
	_add_box(lid, Vector3(0.0, -0.001, base_d * 0.5), Vector3(base_w * 0.9, 0.002, base_d * 0.86), screen)
	return node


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
