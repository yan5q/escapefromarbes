extends CharacterBody3D
class_name PlayerController

## First-person controller tuned for horror pacing: slow walk, heavy sprint,
## crouch, subtle camera bob, short interact ray, footstep stub.

@export var walk_speed: float = 2.4
@export var sprint_speed: float = 3.6
@export var crouch_speed: float = 0.9
@export var acceleration: float = 8.0
@export var mouse_sensitivity: float = 0.0022
@export var pitch_limit: float = 1.4
@export var standing_height: float = 1.7
@export var crouch_height: float = 1.0
@export var crouch_transition: float = 8.0
@export var bob_enabled: bool = true
@export var bob_amount: float = 0.025
@export var interact_range: float = 2.4
@export var gravity: float = 18.0
@export var max_step_height: float = 0.45
@export var step_forward: float = 0.28
@export var fall_kill_y: float = -8.0
@export var fall_air_time_kill: float = 0.7   # legacy; falls are judged by drop now
## A fall this many metres below the highest point of the air time respawns you
## (about what 0.7 s of free fall used to be). Jumps never come close.
@export var fall_kill_drop: float = 4.0
## Space: ~0.85 m hop — clears the 0.6–0.75 m junk in the basement corridors.
@export var jump_velocity: float = 5.5
@export var fall_respawn_message: String = "The fall takes you."

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight

var _pitch: float = 0.0
var _stride: float = 0.6       # steps walked; a foot lands on every whole number
var _bob_blend: float = 0.0    # 0 standing .. 1 walking, eased so the head never snaps
var _sprinting: bool = false
# The camera is drawn between physics ticks, or it judders on 120 Hz screens.
var _tick_from: Vector3 = Vector3.ZERO
var _tick_to: Vector3 = Vector3.INF
var _ledge: Vector3 = Vector3.ZERO   # what is left of a step up / down to glide over
var _focused: bool = false
var _target_height: float = standing_height
var _base_camera_y: float = 0.0
var _is_crouching: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0
var _air_time: float = 0.0
var _air_peak_y: float = 0.0
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _respawn_lock: float = 0.0
var _story_locked: bool = false

var _trauma: float = 0.0
var _base_fov: float = 75.0
var _fov_punch: float = 0.0
var _fov_tween: Tween
var _light_tween: Tween
var _face_light: OmniLight3D   # on whoever is talking, so a dark room still shows a face
var _shake_rng := RandomNumberGenerator.new()

var _look_tween: Tween
var _look_locked: bool = false
var _look_gen: int = 0
var _roll_tween: Tween
var _view_roll: float = 0.0
var _bob_mul: float = 1.0
var _hitstop_busy: bool = false
var _stair_vertigo: float = 0.0
var _in_stairwell: bool = false
var _eye_tween: Tween
var _pitch_tween: Tween
var _standing_eye_y: float = 0.0


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_target_height = standing_height
	_base_camera_y = standing_height * 0.92
	_standing_eye_y = _base_camera_y
	head.position.y = _base_camera_y
	interact_ray.target_position = Vector3(0.0, 0.0, -interact_range)
	_apply_capsule_height(standing_height)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(60.0)
	safe_margin = 0.08
	max_slides = 6
	_shake_rng.randomize()
	if camera:
		_base_fov = camera.fov
	if flashlight:
		flashlight.visible = false
	call_deferred("_cache_spawn")


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func punch_fov(delta_fov: float = 8.0, duration: float = 0.22) -> void:
	if camera == null:
		return
	if _fov_tween:
		_fov_tween.kill()
	_fov_punch = delta_fov
	camera.fov = _base_fov + delta_fov
	_fov_tween = create_tween()
	_fov_tween.tween_property(camera, "fov", _base_fov, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fov_tween.tween_callback(func (): _fov_punch = 0.0)


func set_base_fov(fov: float) -> void:
	_base_fov = fov
	if camera and absf(_fov_punch) <= 0.01:
		camera.fov = fov


func set_bob_mul(mul: float) -> void:
	_bob_mul = mul


func set_in_stairwell(active: bool) -> void:
	_in_stairwell = active


func reset_camera_fx() -> void:
	_trauma = 0.0
	_fov_punch = 0.0
	_look_locked = false
	_bob_mul = 1.0
	_stair_vertigo = 0.0
	_focused = false
	if _fov_tween:
		_fov_tween.kill()
		_fov_tween = null
	if _look_tween:
		_look_tween.kill()
		_look_tween = null
	if _roll_tween:
		_roll_tween.kill()
		_roll_tween = null
	_view_roll = 0.0
	if camera:
		camera.fov = _base_fov
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		camera.rotation.z = 0.0
	if head:
		head.rotation.z = 0.0


func look_toward(world_pos: Vector3, duration: float = 0.55, end_pitch: float = 0.0) -> void:
	var flat := world_pos - global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return
	flat = flat.normalized()
	var target_yaw := atan2(-flat.x, -flat.z)
	var eye := global_position + Vector3(0.0, _base_camera_y, 0.0)
	var to := world_pos - eye
	var horiz := Vector2(to.x, to.z).length()
	var target_pitch := end_pitch
	if horiz > 0.05 and is_zero_approx(end_pitch):
		target_pitch = clampf(atan2(to.y, horiz), -pitch_limit, pitch_limit)   # +pitch looks up
	else:
		target_pitch = clampf(end_pitch, -pitch_limit, pitch_limit)

	if _look_tween:
		_look_tween.kill()
	_look_gen += 1
	var gen := _look_gen
	_look_locked = true
	var start_yaw := rotation.y
	var start_pitch := _pitch
	var dyaw := target_yaw - start_yaw
	while dyaw > PI:
		dyaw -= TAU
	while dyaw < -PI:
		dyaw += TAU
	var apply_look := func (t: float):
		rotation.y = start_yaw + dyaw * t
		_pitch = lerpf(start_pitch, target_pitch, t)
		if head:
			head.rotation.x = _pitch
	_look_tween = create_tween()
	_look_tween.tween_method(apply_look, 0.0, 1.0, maxf(duration, 0.05)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var on_look_done := func ():
		if gen == _look_gen:
			_look_locked = false
			_look_tween = null
	_look_tween.finished.connect(on_look_done, CONNECT_ONE_SHOT)


## Dialogue: turn to a face and zoom until head and shoulders fill the frame,
## whatever the distance.
func focus_on(face: Vector3) -> void:
	look_toward(face, 0.7)
	var d := maxf((global_position + Vector3(0.0, _base_camera_y, 0.0)).distance_to(face), 0.1)
	if _face_light == null:
		_face_light = OmniLight3D.new()
		_face_light.omni_range = 1.8
		_face_light.light_energy = 0.0
		_face_light.light_color = Color(1.0, 0.92, 0.82)
		_face_light.top_level = true
		add_child(_face_light)
	_face_light.global_position = face + (camera.global_position - face).normalized() * 0.8 + Vector3.UP * 0.3
	_tween_focus(clampf(rad_to_deg(2.0 * atan(0.6 / d)), 28.0, 60.0), 0.15, 0.9)


## Zoom until `half` metres either side of the point fill the frame's height.
func zoom_to(at: Vector3, half: float, duration: float) -> void:
	_tween_focus(clampf(rad_to_deg(2.0 * atan(half / maxf(camera.global_position.distance_to(at), 0.1))), 14.0, 60.0), 0.0, duration)


func focus_release() -> void:
	_tween_focus(_base_fov, 0.0, 0.5)
	_focused = false


func _tween_focus(fov: float, light: float, duration: float) -> void:
	if _fov_tween:
		_fov_tween.kill()
	_fov_punch = 0.0
	_focused = true
	_fov_tween = create_tween()
	_fov_tween.tween_property(camera, "fov", fov, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _face_light:
		if _light_tween:
			_light_tween.kill()
		_light_tween = create_tween()
		_light_tween.tween_property(_face_light, "light_energy", light, duration)


func look_release() -> void:
	_look_gen += 1
	_look_locked = false
	if _look_tween:
		_look_tween.kill()
		_look_tween = null


func get_standing_eye_height() -> float:
	return _standing_eye_y if _standing_eye_y > 0.01 else standing_height * 0.92


func get_eye_height() -> float:
	return head.position.y if head else _base_camera_y


func tween_eye_height(target_y: float, duration: float = 0.8) -> void:
	## Story cutscenes: lower/raise the FPS eye without crouch capsule changes.
	if head == null:
		return
	if _eye_tween:
		_eye_tween.kill()
	_look_locked = true
	var start := _base_camera_y
	var apply := func (y: float):
		_base_camera_y = y
		head.position.y = y
	_eye_tween = create_tween()
	_eye_tween.tween_method(apply, start, target_y, maxf(duration, 0.05)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	# Give the mouse back when done, unless another cinematic owns the view by then.
	var gen := _look_gen
	_eye_tween.finished.connect(func ():
		if gen == _look_gen and _look_tween == null \
				and (_pitch_tween == null or not _pitch_tween.is_running()):
			_look_locked = false
	, CONNECT_ONE_SHOT)


func reset_eye_height(duration: float = 0.8) -> void:
	tween_eye_height(get_standing_eye_height(), duration)


func set_look_pitch(pitch: float, duration: float = 0.45) -> void:
	## Tween camera pitch (radians). Locks look while tweening.
	if _pitch_tween:
		_pitch_tween.kill()
	_look_locked = true
	var target := clampf(pitch, -pitch_limit, pitch_limit)
	var start := _pitch
	var apply := func (p: float):
		_pitch = p
		if head:
			head.rotation.x = p
	_pitch_tween = create_tween()
	_pitch_tween.tween_method(apply, start, target, maxf(duration, 0.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var gen := _look_gen
	_pitch_tween.finished.connect(func ():
		if gen == _look_gen and _look_tween == null \
				and (_eye_tween == null or not _eye_tween.is_running()):
			_look_locked = false
	, CONNECT_ONE_SHOT)


func hit_stop(scale: float = 0.08, real_ms: float = 45.0) -> void:
	if _hitstop_busy:
		return
	_hitstop_busy = true
	var prev := Engine.time_scale
	if prev < 0.05:
		prev = 1.0
	Engine.time_scale = clampf(scale, 0.05, 1.0)
	await get_tree().create_timer(real_ms / 1000.0, true, true).timeout
	Engine.time_scale = 1.0 if prev < 0.2 else prev
	_hitstop_busy = false


func set_view_roll(degrees: float, duration: float = 0.4) -> void:
	if _roll_tween:
		_roll_tween.kill()
	var target := deg_to_rad(degrees)
	var apply_roll := func (r: float):
		_view_roll = r
		if camera:
			camera.rotation.z = r
	_roll_tween = create_tween()
	_roll_tween.tween_method(apply_roll, _view_roll, target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func clear_view_roll(duration: float = 0.35) -> void:
	set_view_roll(0.0, duration)


func hitch_flashlight(duration: float = 0.25) -> void:
	if flashlight and flashlight.has_method("hitch"):
		flashlight.call("hitch", duration)


func set_flashlight_fear(amount: float) -> void:
	if flashlight and flashlight.has_method("set_fear"):
		flashlight.call("set_fear", amount)


func can_interact() -> bool:
	if interact_ray == null:
		return false
	interact_ray.force_raycast_update()
	if not interact_ray.is_colliding():
		return false
	var node: Node = interact_ray.get_collider()
	while node != null:
		if node.has_method("interact"):
			return true
		node = node.get_parent()
	return false


## What E would do on the thing in front of you, if it says ("climb up").
func interact_hint() -> String:
	if interact_ray == null or not interact_ray.is_colliding():
		return ""
	var node: Node = interact_ray.get_collider()
	while node != null:
		if node.has_method("interact"):
			return str(node.call("interact_hint")) if node.has_method("interact_hint") else ""
		node = node.get_parent()
	return ""


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_flashlight_on() -> bool:
	return flashlight != null and flashlight.visible


func set_story_locked(locked: bool) -> void:
	_story_locked = locked
	if locked:
		velocity = Vector3.ZERO


func is_story_locked() -> bool:
	return _story_locked


func face_toward(world_pos: Vector3) -> void:
	## Snap yaw so the camera looks at a world point (used for story confrontations).
	var dir := world_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	# Local -Z is forward for the FPS camera rig.
	rotation.y = atan2(-dir.x, -dir.z)
	_pitch = 0.0
	if head:
		head.rotation.x = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	# During a cinematic look, only block mouse look — never eat movement/interact.
	if _look_locked:
		if event is InputEventMouseMotion:
			return
		# Fall through for interact / keys so dialogue & doors still work.
	if event.is_action_pressed("toggle_flashlight") and flashlight:
		flashlight.visible = not flashlight.visible

	if _story_locked:
		# Look around, but no E: it would restart the very beat that holds you.
		if not _look_locked and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			rotate_y(-event.relative.x * mouse_sensitivity)
			_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -pitch_limit, pitch_limit)
			head.rotation.x = _pitch
		return
	if not _look_locked and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -pitch_limit, pitch_limit)
		head.rotation.x = _pitch

	if event.is_action_pressed("interact"):
		_try_interact()

func _physics_process(delta: float) -> void:
	_tick_from = global_position
	var grounded := is_on_floor()
	_sprinting = false
	_move(delta)
	var moved := global_position - _tick_from
	if grounded and absf(moved.y) > 0.07 and moved.length() < 1.0:
		_ledge -= moved
		_tick_from = global_position
	_tick_to = global_position


const KICK_LEG := preload("res://assets/ui/inventory/kick_leg.png")
var _kick_layer: CanvasLayer
var _kick_leg: TextureRect


## Your own leg flies up from the bottom of the view, stamps, and drops back.
func kick() -> void:
	if _kick_layer == null:
		_kick_layer = CanvasLayer.new()
		_kick_layer.layer = 4
		add_child(_kick_layer)
		_kick_leg = TextureRect.new()
		_kick_leg.texture = KICK_LEG
		_kick_leg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_kick_leg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_kick_leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_kick_leg.modulate = Color(0.55, 0.53, 0.52)   # lit by the torch, not the sun
		_kick_layer.add_child(_kick_leg)
	var view := get_viewport().get_visible_rect().size
	var side := view.y * 0.85
	_kick_leg.size = Vector2(side, side)
	_kick_leg.pivot_offset = Vector2(side * 0.7, side)
	var rest := Vector2(view.x * 0.5 - side * 0.42, view.y + side * 0.05)
	var hit := Vector2(view.x * 0.5 - side * 0.5, view.y - side * 0.92)
	_kick_leg.position = rest
	_kick_leg.rotation = 0.35
	_kick_leg.scale = Vector2.ONE * 0.8
	_kick_leg.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_kick_leg, "position", hit, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_kick_leg, "rotation", 0.0, 0.09)
	tw.tween_property(_kick_leg, "scale", Vector2.ONE, 0.09)
	tw.chain().tween_interval(0.12)
	tw.chain().tween_property(_kick_leg, "position", rest, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_kick_leg, "rotation", 0.3, 0.24)
	tw.chain().tween_callback(func (): _kick_leg.visible = false)


## Something (a door swinging at you) moves you `by` metres over `time` seconds.
func shove(by: Vector3, time: float = 0.3) -> void:
	_shove_v = Vector3(by.x, 0.0, by.z) / maxf(time, 0.05)
	_shove_left = time


var _shove_v := Vector3.ZERO
var _shove_left := 0.0


## move_and_slide with any shove on top; the shove never sticks to the velocity.
func _slide(delta: float) -> void:
	if _shove_left <= 0.0:
		move_and_slide()
		return
	_shove_left -= delta
	velocity += _shove_v
	move_and_slide()
	velocity.x -= _shove_v.x
	velocity.z -= _shove_v.z


func _move(delta: float) -> void:
	if _respawn_lock > 0.0:
		_respawn_lock -= delta
		velocity = Vector3.ZERO
		return

	if _story_locked:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta * 4.0)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta * 4.0)
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0
		_slide(delta)
		return

	_handle_crouch(delta)

	if not is_on_floor():
		if _air_time == 0.0:
			_air_peak_y = global_position.y
		velocity.y -= gravity * delta
		_air_time += delta
		_air_peak_y = maxf(_air_peak_y, global_position.y)
		_coyote -= delta
	else:
		if _air_time > 0.0 and _air_peak_y - global_position.y >= fall_kill_drop:
			_respawn_from_fall()
			return
		if _air_time > 0.28:
			_land(_air_time)
		velocity.y = 0.0
		_air_time = 0.0
		_coyote = 0.12

	# Jump: a short input buffer + coyote time so it never feels like it ate the key.
	_jump_buffer = 0.13 if Input.is_action_just_pressed("jump") else _jump_buffer - delta
	if _jump_buffer > 0.0 and _coyote > 0.0 and not _is_crouching:
		_jump_buffer = 0.0
		_coyote = 0.0
		velocity.y = jump_velocity
		_air_time = 0.0001
		_air_peak_y = global_position.y
		_play_footstep(_surface_underfoot())

	if global_position.y < fall_kill_y:
		_respawn_from_fall()
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := walk_speed
	if _is_crouching:
		speed = crouch_speed
	elif Input.is_action_pressed("sprint") and wish != Vector3.ZERO:
		_sprinting = true
		speed = sprint_speed

	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(wish.x, wish.z) * speed, acceleration * delta * maxf(speed, 1.0))
	velocity.x = flat.x
	velocity.z = flat.y

	if wish.length() > 0.1:
		_try_step_up(wish)

	_slide(delta)


func _process(delta: float) -> void:
	_update_head(delta)
	_update_camera_shake(delta)
	_update_stair_vertigo(delta)
	_update_flashlight_sway(delta)


func _update_stair_vertigo(delta: float) -> void:
	var want := 0.0
	if _in_stairwell and _pitch < -0.55:
		want = 1.0
	_stair_vertigo = move_toward(_stair_vertigo, want, delta * 1.8)
	if _stair_vertigo > 0.01:
		var roll := deg_to_rad(3.5) * _stair_vertigo * sin(Time.get_ticks_msec() * 0.001)
		if camera and absf(_view_roll) < 0.01:
			camera.rotation.z = roll
	elif camera and absf(_view_roll) < 0.01 and absf(_fov_punch) < 0.01:
		camera.rotation.z = move_toward(camera.rotation.z, 0.0, delta * 4.0)
	# Wider on the stairs and when running; tweens (punch, dialogue zoom) go first.
	if camera and not _focused and (_fov_tween == null or not _fov_tween.is_running()):
		camera.fov = lerpf(camera.fov, _base_fov + 6.0 * _stair_vertigo + (4.0 if _sprinting else 0.0), 1.0 - exp(-6.0 * delta))


func _update_flashlight_sway(delta: float) -> void:
	if flashlight == null or not flashlight.visible:
		return
	if flashlight.has_method("set_sway"):
		var moving := horizontal_speed() > 0.15 and not _story_locked
		flashlight.call("set_sway", moving, delta, _stride * 3.5)


func _update_camera_shake(delta: float) -> void:
	if camera == null:
		return
	if _trauma <= 0.001:
		camera.h_offset = move_toward(camera.h_offset, 0.0, delta * 4.0)
		camera.v_offset = move_toward(camera.v_offset, 0.0, delta * 4.0)
		return
	_trauma = maxf(_trauma - delta * 1.35, 0.0)
	var shake := _trauma * _trauma
	camera.h_offset = _shake_rng.randf_range(-1.0, 1.0) * shake * 0.12
	camera.v_offset = _shake_rng.randf_range(-1.0, 1.0) * shake * 0.1


func _land(air: float) -> void:
	## Thud + a small camera dip, scaled by how long you were up.
	_play_footstep(_surface_underfoot())
	add_trauma(clampf(air * 0.25, 0.05, 0.22))


func _try_step_up(dir: Vector3) -> void:
	# Helps with landing lips / residual ledges the ramp doesn't cover.
	if not is_on_floor():
		return
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	var feet := global_position + Vector3(0.0, 0.05, 0.0)
	var ahead := dir.normalized() * step_forward

	var wall_q := PhysicsRayQueryParameters3D.create(feet, feet + ahead, collision_mask, exclude)
	if space.intersect_ray(wall_q).is_empty():
		return

	var high := global_position + Vector3(0.0, max_step_height, 0.0)
	var blocked_q := PhysicsRayQueryParameters3D.create(high, high + ahead, collision_mask, exclude)
	if not space.intersect_ray(blocked_q).is_empty():
		return

	var down_from := high + ahead
	var floor_q := PhysicsRayQueryParameters3D.create(
		down_from, down_from + Vector3(0.0, -max_step_height - 0.1, 0.0), collision_mask, exclude
	)
	var floor_hit := space.intersect_ray(floor_q)
	if floor_hit.is_empty():
		return

	var step_y: float = floor_hit.position.y - global_position.y
	if step_y <= 0.02 or step_y > max_step_height:
		return

	var restore := global_transform
	global_position.y = floor_hit.position.y
	if test_move(global_transform, ahead * 0.5):
		# Still blocked ahead after raising — revert.
		global_transform = restore
		return
	global_position += ahead * 0.5
	velocity.y = 0.0

func _handle_crouch(delta: float) -> void:
	var current := _get_capsule_height()
	# Under something low you stay down until there is room to stand.
	_is_crouching = Input.is_action_pressed("crouch") or (current < standing_height - 0.01
		and test_move(global_transform, Vector3.UP * (standing_height - current)))
	_target_height = crouch_height if _is_crouching else standing_height
	var next := move_toward(current, _target_height, crouch_transition * delta)
	_apply_capsule_height(next)

## Eye height, bob and footsteps, every drawn frame.
func _update_head(delta: float) -> void:
	var speed := horizontal_speed() if not _story_locked and is_on_floor() else 0.0
	if not _story_locked and (_eye_tween == null or not _eye_tween.is_running()):
		_base_camera_y = lerpf(_base_camera_y, _target_height * 0.92, 1.0 - exp(-11.0 * delta))
	if speed > 0.3:
		var before := floorf(_stride)
		_stride += speed * delta / (0.55 if _is_crouching else (1.35 if _sprinting else 1.05))
		if floorf(_stride) > before:
			_play_footstep(_surface_underfoot())
	_bob_blend = lerpf(_bob_blend, clampf(speed / walk_speed, 0.0, 1.3), 1.0 - exp(-9.0 * delta))
	var amount := bob_amount * _bob_blend * _bob_mul if bob_enabled else 0.0
	_ledge *= exp(-13.0 * delta)
	var behind := _ledge
	if global_position == _tick_to:   # not when something else just moved the player
		behind += (_tick_from - _tick_to) * (1.0 - Engine.get_physics_interpolation_fraction())
	# Lowest when the foot lands; sways to a new side on every step.
	head.position = Vector3(sin(_stride * PI) * amount * 0.6, _base_camera_y - cos(_stride * TAU) * amount, 0.0) \
		+ global_basis.inverse() * behind


func _try_interact() -> void:
	# Prefer smoking with E when cigs are selected in the courtyard.
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("try_use_selected_item"):
		if bool(story.call("try_use_selected_item", self)):
			return
	if interact_ray == null:
		return
	interact_ray.force_raycast_update()
	if interact_ray.is_colliding():
		var node: Node = interact_ray.get_collider()
		while node != null:
			if node.has_method("interact"):
				node.interact(self)
				return
			node = node.get_parent()

func _play_footstep(surface_material_id: String) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("footstep", surface_material_id,
			_sprinting, _is_crouching)

func _surface_underfoot() -> String:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.2,
		global_position + Vector3.DOWN * 1.5
	)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return "generic_room"
	var collider: Object = hit.get("collider")
	if collider != null and collider.has_meta("material_id"):
		return str(collider.get_meta("material_id"))
	return "generic_room"

func _get_capsule_height() -> float:
	var capsule := collision_shape.shape as CapsuleShape3D
	return capsule.height if capsule else standing_height

func _apply_capsule_height(height: float) -> void:
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	capsule.height = height
	collision_shape.position.y = height * 0.5

func _cache_spawn() -> void:
	_spawn_position = global_position
	_spawn_yaw = rotation.y


func _respawn_from_fall() -> void:
	_air_time = 0.0
	_respawn_lock = 0.6
	velocity = Vector3.ZERO
	global_position = _spawn_position
	rotation.y = _spawn_yaw
	_pitch = 0.0
	head.rotation.x = 0.0
	for node in get_tree().get_nodes_in_group("message_toast"):
		if node.has_method("show_message"):
			node.show_message(fall_respawn_message)
			break
