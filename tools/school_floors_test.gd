extends "res://tools/school_test.gd"

## All four floors of the school on foot: up the staircase, down both corridors
## on each floor, and back to the hall.
##   Godot --headless --path . --script tools/school_floors_test.gd


func _run() -> void:
	for i in 3:
		await process_frame
	await _boot({
		"chapter": 2, "phase": 16, "label": "x", "seed": 4242, "brief": "", "inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [-48.0, -2.7, 34.0], "yaw": 0.0}, "flags": {}, "quests": {"quests": {}, "marks": [], "order": 1},
	})
	for t in get_nodes_in_group("traffic") + current_scene.find_children("*", "Traffic", true, false):
		t.process_mode = Node.PROCESS_MODE_DISABLED      # cars have their own test
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 64
	var frame: Transform3D = (_story._school_doors["next_zone"].get_parent() as Node3D).global_transform
	_player.global_position = frame * Vector3(11.4, SchoolHall.BASE + 0.05, -6.6)
	var end := SchoolHall._bend() * Vector3(1.45, 0, 1.5 - SchoolHall.FAR)
	var far := _s(end.x, end.z)
	var start := SchoolHall._bend() * Vector3(1.45, 0, -2.0)
	var near := _s(start.x, start.z)
	# No hole in any wall: from everywhere he walks, every way you look there is school.
	var inside := current_scene.find_child("SchoolInside", true, false)
	var space := _player.get_world_3d().direct_space_state
	var holes := {}
	for id in _story._sablik._ways.get_point_ids():
		var at: Vector3 = _story._sablik._ways.get_point_position(id)
		for y in [0.3, 1.5, 2.6]:
			for i in 32:
				var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 32.0)
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * y, at + Vector3.UP * y + dir * 70.0)
				ray.exclude = [_player.get_rid()]
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or not inside.is_ancestor_of(hit["collider"]):
					holes[(frame.affine_inverse() * at).snappedf(1.0)] = "%s %s" % [(frame.basis.inverse() * dir).snappedf(0.1), hit.get("collider")]
	for q in holes:
		print("hole seen from ", q, " towards ", holes[q])
	_check(holes.is_empty(), "no holes in the walls (%d)" % holes.size())
	for k in SchoolHall.FLOORS:
		var want := (frame * Vector3(0, SchoolHall.BASE + SchoolHall.STOREY * k, 0)).y
		_check(await _follow([_s(10.9, -6.6), _s(12.8, -7.6), _s(15.6, -7.6), _s(17.6, -6.6), _s(SchoolHall._ahead(k).end.x - 1.5, -6.6)]), "floor %d: the corridor ahead" % k)
		_check(await _follow([_s(17.6, -6.6), _s(15.6, -7.6), _s(14.65, -9.0), _s(14.65, -13.4), near, far]), "floor %d: the one to the left" % k)
		_check(absf(_player.global_position.y - want) < 0.15 and MapZones.outside(_player), "floor %d is level (%.2f)" % [k, _player.global_position.y - want])
		_check(SchoolInside.contains(_player.global_position), "floor %d: the far end counts as inside" % k)
		_check(await _follow([near, _s(14.65, -13.4), _s(14.65, -9.0), _s(12.5, -11.3), _s(10.4, -11.7)]), "floor %d: back to the stairs" % k)
		if k < SchoolHall.FLOORS - 1:
			_check(await _follow([_s(5.1, -11.7), _s(5.1, -6.25), _s(10.6, -6.25)]), "up to floor %d" % (k + 1))
	# The stairs from the third floor's hall to the fourth, and its one corridor.
	_check(await _follow([_s(14.5, -9.6), _s(22.2, -9.6), _s(22.2, -11.5), _s(15.4, -11.5), _s(14.65, -13.4), near, far]), "up to the fourth floor and down its corridor")
	var fourth := (frame * Vector3(0, SchoolHall.BASE + SchoolHall.STOREY * SchoolHall.FLOORS, 0)).y
	_check(absf(_player.global_position.y - fourth) < 0.15 and MapZones.outside(_player), "the fourth floor is level (%.2f)" % (_player.global_position.y - fourth))
	_check(await _follow([near, _s(14.65, -13.4), _s(15.4, -11.5), _s(22.2, -11.5), _s(22.2, -9.6), _s(14.5, -9.6), _s(12.5, -11.3), _s(10.4, -11.7)]), "and back down to the third")
	_check(not await _follow([_s(7.0, -11.7)], 5.0), "no way further up, or off the edge")
	for k in SchoolHall.FLOORS - 1:
		_check(await _follow([_s(10.7, -9.0), _s(10.6, -6.25), _s(5.1, -6.25), _s(5.1, -11.7), _s(10.6, -11.7)]), "down a floor")
	_check(absf(_player.global_position.y - (frame * Vector3(0, SchoolHall.BASE, 0)).y) < 0.15, "in the hall again")
	print("DONE fails=%d" % _fails)
	quit()
