extends Node3D

## The půda ladder and the roof hatch it leads to. Mode "up": the long wooden
## ladder standing on the půda floor; E climbs it, out through the hatch onto
## the deck on top of the pavilion roof. Mode "down": the hatch lid on the deck;
## E climbs back down. Mode "slope": an iron-runged ladder down the pavilion's
## steep face from a deck gate to the roof walkways, with an E spot at each
## end. The climb is a short scripted move (no ladder physics).

## Emitted once the player is off the ladder ("up": on the deck, "down": in the půda).
signal climbed(mode: String)

var mode := "up"
var _top := Vector3.ZERO      # hatch, on the deck
var _bottom := Vector3.ZERO   # ladder foot, on the půda floor
var _busy := false
var _inward := Vector3.ZERO   # slope: from the gate towards the deck centre


func setup(p_mode: String, top: Vector3, bottom: Vector3, wood: Material,
		inward: Vector3 = Vector3.ZERO) -> void:
	mode = p_mode
	_top = top
	_bottom = bottom
	_inward = inward
	if mode == "up":
		_build_ladder(wood)
	elif mode == "slope":
		_build_ladder(wood, false)
		_add_body(_top + _inward * 0.3 + Vector3(0, 0.6, 0), Vector3(0.45, 1.2, 0.9))
		_add_body(_bottom + Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 0.7))
	else:
		_build_hatch(wood)


## Shown next to the crosshair when you look at it.
func interact_hint() -> String:
	match mode:
		"up":
			return "climb up"
		"down":
			return "climb down"
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and p.global_position.distance_to(_top) < p.global_position.distance_to(_bottom):
		return "climb down"
	return "climb up"


func _add_body(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.global_position = at


func _build_ladder(wood: Material, with_body: bool = true) -> void:
	# Two rails from the floor up to just under the hatch, rungs every 30 cm.
	var foot := _bottom
	var head := Vector3(_top.x, _top.y - 0.15, _top.z)
	var axis := head - foot
	var length := axis.length()
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = (foot + head) * 0.5
	holder.look_at(head, Vector3(1, 0, 0) if absf(axis.normalized().y) > 0.99 else Vector3.UP)
	for side in [-0.24, 0.24]:
		holder.add_child(_bar(Vector3(side, 0, 0), Vector3(0.06, 0.08, length), wood))
	var n := int(length / 0.3)
	for i in n:
		var t := -length * 0.5 + 0.15 + float(i) * 0.3
		holder.add_child(_bar(Vector3(0, 0, t), Vector3(0.48, 0.04, 0.04), wood))
	if not with_body:
		return
	# What the interaction ray hits: a slim body along the lower part of the ladder.
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.6, 2.6, 0.2)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.global_position = foot + Vector3(0, 1.3, 0) + axis.normalized() * 0.0
	body.set_meta("material_id", "wood")


func _build_hatch(wood: Material) -> void:
	var lid := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.08, 0.8)
	lid.mesh = bm
	lid.material_override = wood
	add_child(lid)
	lid.global_position = _top + Vector3(0, 0.04, 0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.8, 0.3, 0.8)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.global_position = _top + Vector3(0, 0.15, 0)


func _bar(at: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = at
	return mi


func interact(player: Node = null) -> void:
	if _busy or player == null or not (player is Node3D):
		return
	# The story can hold the player here (someone hanging off the railing...).
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("roof_ladder_blocked"):
		var why := str(story.call("roof_ladder_blocked", mode))
		if why != "":
			var toast := get_tree().get_first_node_in_group("message_toast")
			if toast != null and toast.has_method("show_message"):
				toast.call("show_message", why)
			return
	_busy = true
	var p := player as Node3D
	if p.has_method("set_story_locked"):
		p.call("set_story_locked", true)
	var ga := get_node_or_null("/root/GameAudio")
	var steps := 7
	var tw := create_tween()
	if mode == "slope":
		# Whichever end you're at: down the copper to the walkway, or back up.
		var going_down := p.global_position.distance_to(_top) < p.global_position.distance_to(_bottom)
		var a := _top + Vector3(0, 0.05, 0) if going_down else _bottom + Vector3(0, 0.05, 0)
		var b := _bottom + Vector3(0, 0.05, 0) if going_down else _top + Vector3(0, 0.05, 0)
		var out := _bottom - _inward * 0.55 + Vector3(0, 0.05, 0) if going_down else _top + _inward * 0.6 + Vector3(0, 0.05, 0)
		tw.tween_property(p, "global_position", a, 0.3)
		for i in steps:
			var k := float(i + 1) / float(steps)
			var at := a.lerp(b, k)
			tw.tween_property(p, "global_position", at, 0.34).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(_creak.bind(ga, at))
		tw.tween_property(p, "global_position", out, 0.3)
	elif mode == "up":
		# Step to the ladder, climb rung by rung, out of the hatch beside it.
		tw.tween_property(p, "global_position", _bottom + Vector3(0, 0, 0.45), 0.35)
		for i in steps:
			var k := float(i + 1) / float(steps)
			var at := (_bottom + Vector3(0, 0, 0.45)).lerp(_top + Vector3(0, -1.6, 0.3), k)
			tw.tween_property(p, "global_position", at, 0.42).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(_creak.bind(ga, at))
		tw.tween_property(p, "global_position", _top + Vector3(0.7, 0.05, 0.0), 0.5)
	else:
		tw.tween_property(p, "global_position", _top + Vector3(0, 0.05, 0.3), 0.3)
		for i in steps:
			var k := float(i + 1) / float(steps)
			var at := (_top + Vector3(0, -1.6, 0.3)).lerp(_bottom + Vector3(0, 0, 0.45), k)
			tw.tween_property(p, "global_position", at, 0.38).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(_creak.bind(ga, at))
		tw.tween_property(p, "global_position", _bottom + Vector3(0, 0.02, 1.0), 0.35)
	tw.tween_callback(func ():
		if p is CharacterBody3D:
			(p as CharacterBody3D).velocity = Vector3.ZERO
		if p.has_method("set_story_locked"):
			p.call("set_story_locked", false)
		_busy = false
		climbed.emit(mode)
		if story != null and story.has_method("on_roof_climb"):
			story.call("on_roof_climb", mode))


## Where the deck is (hatch mode): the hatch sits 1.05 m west of its centre.
func deck_center() -> Vector3:
	return _top + Vector3(1.05, 0.0, 0.0)


func _creak(ga: Node, at: Vector3) -> void:
	if ga:
		ga.call("play", "creak", at, -14.0, randf_range(0.85, 1.1))
