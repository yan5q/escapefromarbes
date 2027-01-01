extends Node3D
class_name Door

## Double door: both leaves swing on interact (E). Locked doors show a toast.
## Story hooks: story_id, item requirements, forced close, screwdriver lodge+kick.

signal opened
signal closed
signal locked_interacted
signal item_used_on_door(item_id: String)

@export var anim_duration: float = 0.55
@export var locked: bool = false
@export var locked_message: String = "It's locked."
@export var story_id: String = ""

var _left_hinge: Node3D
var _right_hinge: Node3D
var _open: bool = false
var _tween: Tween
var _left_open_yaw: float = 0.0
var _right_open_yaw: float = 0.0
var _screwdriver_lodged: bool = false
var _force_close_next: bool = false


func setup(left_hinge: Node3D, right_hinge: Node3D, left_open_yaw: float, right_open_yaw: float,
		is_locked: bool = false, message: String = "It's locked.") -> void:
	_left_hinge = left_hinge
	_right_hinge = right_hinge
	_left_open_yaw = left_open_yaw
	_right_open_yaw = right_open_yaw
	locked = is_locked
	locked_message = message
	add_to_group("level_doors")


func is_open() -> bool:
	return _open


func is_screwdriver_lodged() -> bool:
	return _screwdriver_lodged


func get_anchor_position() -> Vector3:
	## Door root is often at (0,0,0) on the room — use hinge/leaf world pos.
	var left := get_node_or_null("LeftHinge") as Node3D
	var right := get_node_or_null("RightHinge") as Node3D
	if left != null and right != null:
		return (left.global_position + right.global_position) * 0.5
	if left != null:
		return left.global_position
	if right != null:
		return right.global_position
	var hinge := get_node_or_null("Hinge") as Node3D
	if hinge != null:
		return hinge.global_position
	for c in get_children():
		if c is Node3D and str(c.name).to_lower().contains("hinge"):
			return (c as Node3D).global_position
	return global_position


func set_story_id(id: String) -> void:
	story_id = id
	if story_id == "main_entrance":
		anim_duration = 0.9


func set_locked_state(is_locked: bool, message: String = "") -> void:
	locked = is_locked
	if message != "":
		locked_message = message


func pulse_objective() -> void:
	if _left_hinge == null and _right_hinge == null:
		return
	var y0 := _left_hinge.rotation.y if _left_hinge else 0.0
	var y1 := _right_hinge.rotation.y if _right_hinge else 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	if _left_hinge:
		tw.tween_property(_left_hinge, "rotation:y", y0 + 0.05, 0.1)
	if _right_hinge:
		tw.tween_property(_right_hinge, "rotation:y", y1 - 0.05, 0.1)
	tw.chain().set_parallel(true)
	if _left_hinge:
		tw.tween_property(_left_hinge, "rotation:y", y0, 0.22)
	if _right_hinge:
		tw.tween_property(_right_hinge, "rotation:y", y1, 0.22)


func force_close(lock_after: bool = false, message: String = "") -> void:
	# Always apply lock first so interact can't reopen mid-tween.
	if lock_after:
		locked = true
		if message != "":
			locked_message = message
	# Always drive leaves shut — don't trust _open if it drifted.
	_open = true  # so _animate_to(false) actually runs the close tween
	_animate_to(false)


func force_open() -> void:
	locked = false
	if not _open:
		_animate_to(true)


func lodge_screwdriver() -> void:
	_screwdriver_lodged = true
	locked_message = "screwdriver is in. kick it."


## What E does here right now. A story step can set `hint` ("try a code");
## otherwise the story decides how long doors explain themselves ("open").
var hint := ""

func interact_hint() -> String:
	if _screwdriver_lodged:
		return "kick it"
	if hint != "":
		return hint
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("door_hint"):
		return str(story.call("door_hint", self))
	return "close" if _open else "open"


func interact(player: Node = null) -> void:
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("on_door_interact"):
		if story.on_door_interact(self, player):
			return

	# Belt-and-suspenders: sealed office never toggles open.
	if story_id == "player_office" or is_in_group("office_door"):
		if story != null and story.has_method("is_office_sealed") and bool(story.call("is_office_sealed")):
			if _screwdriver_lodged:
				_screwdriver_lodged = false
				hint = ""
				locked = false
				_animate_to(true)
				_kick_juice(player)
				if story.has_method("on_door_kicked"):
					story.on_door_kicked(self)
				return
			# Allow lodging via selected item before giving up.
			var inv2 := get_tree().get_first_node_in_group("inventory")
			if inv2 != null and inv2.has_method("get_selected_id") and story.has_method("try_use_item_on_door"):
				var item_id2: String = str(inv2.call("get_selected_id"))
				if item_id2 != "" and story.try_use_item_on_door(self, item_id2, player):
					item_used_on_door.emit(item_id2)
					return
			locked = true
			_show_locked_message()
			return

	# Screwdriver-lodged office door: interact = kick open.
	if _screwdriver_lodged and locked:
		_screwdriver_lodged = false
		hint = ""
		locked = false
		_animate_to(true)
		_kick_juice(player)
		if story != null and story.has_method("on_door_kicked"):
			story.on_door_kicked(self)
		return

	# Try using selected inventory item on locked doors.
	if locked:
		var inv := get_tree().get_first_node_in_group("inventory")
		if inv != null and inv.has_method("get_selected_id"):
			var item_id: String = str(inv.call("get_selected_id"))
			if item_id != "" and story != null and story.has_method("try_use_item_on_door"):
				if story.try_use_item_on_door(self, item_id, player):
					item_used_on_door.emit(item_id)
					return
		_show_locked_message()
		locked_interacted.emit()
		return

	toggle()


func toggle() -> void:
	if locked:
		_show_locked_message()
		return
	if _left_hinge == null and _right_hinge == null:
		return
	var will_open := not _open
	_animate_to(will_open)


func _animate_to(will_open: bool) -> void:
	if will_open != _open:
		var ga := get_node_or_null("/root/GameAudio")
		if ga and is_inside_tree():
			ga.call("play", "door_open" if will_open else "door_close", get_anchor_position(), -4.0)
	if will_open and not _open:
		for h in [_left_hinge, _right_hinge]:
			if h != null:
				_clear_swing(h, _left_open_yaw if h == _left_hinge else _right_open_yaw)
	_open = will_open
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT if _open else Tween.EASE_IN)
	var left_target: float = _left_open_yaw if _open else 0.0
	var right_target: float = _right_open_yaw if _open else 0.0
	if _left_hinge != null:
		_tween.tween_property(_left_hinge, "rotation:y", left_target, anim_duration)
	if _right_hinge != null:
		_tween.tween_property(_right_hinge, "rotation:y", right_target, anim_duration)
	_tween.chain().tween_callback(func ():
		if _open:
			opened.emit()
		else:
			closed.emit()
	)


## A leaf opening into you pushes you straight back out of its arc, so you can walk
## on through, instead of the physics squeezing you off to one side.
func _clear_swing(hinge: Node3D, open_yaw: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p == null or not hinge.is_inside_tree():
		return
	# How far the leaf reaches from its hinge, and along which local axis.
	var to_hinge := hinge.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for c in hinge.get_children():
		if c is MeshInstance3D:
			var b: AABB = to_hinge * (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	if first:
		return
	var ex := maxf(absf(box.position.x), absf(box.end.x))
	var ez := maxf(absf(box.position.z), absf(box.end.z))
	var along := Vector3(signf(box.get_center().x), 0, 0) if ex >= ez else Vector3(0, 0, signf(box.get_center().z))
	var reach := maxf(ex, ez)
	var up := hinge.get_parent() as Node3D
	var frame := up.global_basis.orthonormalized() if up != null else Basis.IDENTITY
	var u0 := frame * (Basis(Vector3.UP, 0.0) * along)
	var u1 := frame * (Basis(Vector3.UP, open_yaw) * along)
	u0.y = 0.0
	u1.y = 0.0
	u0 = u0.normalized()
	var n := (u1 - u0 * u0.dot(u1)).normalized()
	var rel := p.global_position - hinge.global_position
	if absf(rel.y) > 2.2 or n == Vector3.ZERO:
		return
	rel.y = 0.0
	const BODY := 0.4
	var t := rel.dot(u0)
	var d := rel.dot(n)
	if d < -0.1 or t < -BODY or rel.length() > reach + BODY:
		return
	var clear := reach + BODY + 0.05
	var t2 := clampf(t, 0.45, clear)
	var d2 := maxf(d, sqrt(maxf(clear * clear - t2 * t2, 0.0)))
	p.shove(u0 * (t2 - t) + n * (d2 - d), 0.28)
	# The leaf passes through you while you are on your way out.
	var bodies: Array[PhysicsBody3D] = []
	for c in hinge.get_children():
		if c is PhysicsBody3D:
			bodies.append(c)
			p.add_collision_exception_with(c)
	get_tree().create_timer(anim_duration + 0.1).timeout.connect(func ():
		if is_instance_valid(p):
			for b in bodies:
				if is_instance_valid(b):
					p.remove_collision_exception_with(b)
	)


func _kick_juice(player: Node = null) -> void:
	var p := player as PlayerController
	if p == null:
		p = get_tree().get_first_node_in_group("player") as PlayerController
	if p == null:
		return
	if p.has_method("kick"):
		p.kick()
	if p.has_method("add_trauma"):
		p.add_trauma(0.4)
	if p.has_method("punch_fov"):
		p.punch_fov(9.0, 0.28)
	if p.has_method("hitch_flashlight"):
		p.hitch_flashlight(0.2)


func _show_locked_message() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and is_inside_tree():
		ga.call("play", "latch", get_anchor_position(), -6.0)
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast != null and toast.has_method("show_message"):
		toast.show_message(locked_message)
