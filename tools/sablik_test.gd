extends "res://tools/school_test.gd"

## Sablík: his ways are walkable, he comes in unseen and not between you and the next
## thing to do, sees and chases, is slower than a sprint, stops to light up, loses you behind a
## classroom door and goes away, and puts you out into the court when he catches you.
##   Godot --headless --path . --script tools/sablik_test.gd

var _sab: Sablik


func _state(want: int, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if _sab.state == want:
			return true
		await create_timer(1.0 / 60.0).timeout
	print("state is ", _sab.state, " after ", seconds, " s")
	return false


func _put(at: Vector3) -> void:
	_player.global_position = _sab._frame * at
	_player.velocity = Vector3.ZERO


func _run() -> void:
	for i in 3:
		await process_frame
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	await _boot({
		"chapter": 2, "phase": 16, "label": "x", "seed": 4242, "brief": "", "inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [-48.0, -2.7, 34.0], "yaw": 0.0}, "flags": {"side": {"school_open": true}},
		"quests": {"quests": {"internet": {"title": "n", "giver": "Petr", "step": "-", "state": "active", "order": 1}}, "marks": [], "order": 1},
	})
	_sab = _story._sablik
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	Engine.max_physics_steps_per_frame = 64
	var space := _player.get_world_3d().direct_space_state
	var f := SchoolHall.BASE

	# Every point he walks has a floor under it and room for him.
	var man := CapsuleShape3D.new()
	man.radius = 0.25
	man.height = 1.2
	var bad := 0
	for id in _sab._ways.get_point_ids():
		var at := _sab._ways.get_point_position(id)
		var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.4)
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = man
		room.transform.origin = at + Vector3.UP * 1.25
		var hits := space.intersect_shape(room)
		if space.intersect_ray(down).is_empty() or not hits.is_empty():
			bad += 1
			print("no way through at ", _sab._frame.affine_inverse() * at, " ", hits.map(func(h): return h["collider"]))
	_check(bad == 0, "%d points, all walkable" % _sab._ways.get_point_count())
	var top := SchoolHall._bend() * Vector3(1.45, f + SchoolHall.STOREY * SchoolHall.FLOORS, -30.0)
	_check(_sab._route(_sab._frame * Vector3(23.6, f, -11.0), _sab._frame * top).size() > 60, "from the back door to the far end of the fourth floor")

	# On foot from the back door to the fourth floor, corners cut: never through anything.
	_sab.npc.global_position = _sab._frame * Vector3(23.6, f, -11.0)
	_sab.state = Sablik.PATROL
	_sab._path = _sab._route(_sab.npc.global_position, _sab._frame * top)
	var steps := _sab._path.size()
	var went := 0.0
	var hit := 0
	for i in 6000:
		if _sab._path.is_empty():
			break
		var was := _sab.npc.global_position
		_sab._walk(0.05)
		went += was.distance_to(_sab.npc.global_position)
		var body := PhysicsShapeQueryParameters3D.new()
		body.shape = man
		body.transform.origin = _sab.npc.global_position + Vector3.UP * 1.25
		if not space.intersect_shape(body).is_empty():
			hit += 1
			if hit < 12:
				print("walks into something at ", _sab._frame.affine_inverse() * _sab.npc.global_position)
	_check(hit == 0 and _sab._path.is_empty() and went < steps * 1.0, "walks it all in %.0f m, through nothing" % went)
	_sab._away(Sablik.FIRST)

	# Not before IT has said no.
	_put(Vector3(12.8, f + 0.05, -8.6))
	_sab._break = 0.0
	await create_timer(1.5).timeout
	_check(_sab.state == Sablik.AWAY and not _sab.npc.visible, "the first way up is quiet")

	_story._side["it_asked"] = true
	_check(await _state(Sablik.PATROL, 6.0) or _sab.state != Sablik.AWAY, "then he is in")
	var ahead := _sab._route(_player.global_position, _sab._goal())
	var fair := true
	for i in 20:
		_sab._away(0.0)
		fair = _sab._enter() and fair
		fair = fair and not ahead.has(_sab.npc.global_position) and _sab._hidden(_sab.npc.global_position) and _sab.npc.global_position.distance_to(_player.global_position) > 7.0
	_check(fair, "twenty entrances, all out of sight and off your way")
	await create_timer(0.3).timeout
	_check(_sab.npc.sprite_height > 2.0 and _sab._line != "" and _sab._cig.visible, "tall, talking, smoking: " + _sab._line)

	# Down a corridor from him: seen, a breath, then the chase.
	var y := f + SchoolHall.STOREY
	_put(Vector3(32.0, y + 0.05, -6.6))
	_sab.npc.global_position = _sab._frame * Vector3(20.7, y, -6.6)
	_sab.npc.face_toward(_player.global_position)
	_sab._go(Sablik.PATROL)
	_check(await _state(Sablik.CHASE, 1.0) and _sab._met and _sab._stand > 0.5, "seen: he stands and grins first")
	await create_timer(2.8).timeout
	var gap := _sab.npc.global_position.distance_to(_player.global_position)
	await create_timer(1.0).timeout
	var pace := gap - _sab.npc.global_position.distance_to(_player.global_position)
	_check(pace > 2.4 and pace < 3.0, "%.2f m/s: over a walk, under a sprint" % pace)
	await create_timer(0.9).timeout
	_check(_sab._smoke > 0.2 and _sab._cough > 0.0 and is_equal_approx(_story._tape().get_shader_parameter("smoke"), _sab._smoke), "his smoke gets to you: %.2f, coughing" % _sab._smoke)
	_sab._smoked = Sablik.CIGARETTE
	_check(await _state(Sablik.LIGHT_UP, 1.0), "stops to light another")
	gap = _sab.npc.global_position.distance_to(_player.global_position)
	await create_timer(2.0).timeout
	_check(absf(gap - _sab.npc.global_position.distance_to(_player.global_position)) < 0.05, "and stands there for it")

	# Caught: out in the court, with everything you had.
	for i in 900:
		if _sab.state == Sablik.AWAY and not _sab._busy:
			break
		await create_timer(1.0 / 60.0).timeout
	_check(not SchoolInside.contains(_player.global_position) and _player.global_position.distance_to(_sab._frame * Sablik.OUTSIDE) < 1.5, "caught: walked out to the court")
	_check(_story._inv.has_item("keys") and not _story._player_locked and _sab._break > Sablik.BREAK.x - 1.0, "nothing lost, free to go back in")

	# A room off the corridor is safe; he looks for a while and leaves.
	var hall := SchoolHall._bend()
	_put(hall * Vector3(1.45, f + 0.05, SchoolHall.bay(1)))
	_sab._away(0.0)
	_sab.npc.global_position = _sab._frame * (hall * Vector3(1.45, f, -16.0))
	_sab.npc.face_toward(_player.global_position)
	_sab._go(Sablik.PATROL)
	_sab.npc.visible = true
	_check(await _state(Sablik.CHASE, 1.0), "he sees you at the servers' door")
	_put(SchoolInside.room_at(0) * Vector3(10.4, f + 0.05, -22.6))
	_check(await _state(Sablik.SEARCH, 8.0), "inside it he loses you")
	_check(await _state(Sablik.RETREAT, 27.0), "searches, gives up")
	_check(await _state(Sablik.AWAY, 45.0) and _sab._break >= Sablik.BREAK.x - 1.0, "and is gone for %.0f s" % _sab._break)
	_check(_sab._smoke <= 0.0, "and so is the smoke")

	# A cupboard: unseen it hides you, however long he looks; seen, he has you out of it.
	var cupboard: Node3D = null
	for c: Node3D in get_nodes_in_group("cupboards"):
		if absf((_sab._frame.affine_inverse() * c.global_position).y - y) < 0.5 and (_sab._frame.affine_inverse() * c.global_position).x > 20.0:
			cupboard = c
			break
	_player.global_position = cupboard.global_transform * Vector3(0, 0.05, 1.1)
	_sab.npc.global_position = _sab._frame * Vector3(SchoolHall.LEFT.get_center().x, y, -13.4)
	_sab.npc.visible = true
	_sab._go(Sablik.INVESTIGATE)
	_sab._know = _player.global_position
	_sab._heading = Vector3.ZERO
	await create_timer(0.1).timeout
	_check(await _use(cupboard.global_position + Vector3(0, 1.3, 0), cupboard) and _sab._cup == cupboard and _sab._slats.visible, "into the cupboard")
	var closest := 99.0
	for i in 2400:
		closest = minf(closest, _sab.npc.global_position.distance_to(_player.global_position))
		if _sab.state in [Sablik.RETREAT, Sablik.AWAY]:
			break
		await create_timer(1.0 / 60.0).timeout
	_check(_sab._cup == cupboard and closest < 2.0 and _sab.state in [Sablik.RETREAT, Sablik.AWAY], "he stops right outside (%.1f m), and leaves" % closest)
	Input.action_press("interact")
	await process_frame
	await process_frame
	Input.action_release("interact")
	await create_timer(0.5).timeout
	_check(_sab._cup == null and not _story._player_locked and not _sab._slats.visible and _player.is_physics_processing(), "E, and out again")
	_player.global_position = cupboard.global_transform * Vector3(0, 0.05, 1.1)
	_sab.npc.global_position = _player.global_position - _sab._frame.basis.x * 5.0
	_sab.npc.face_toward(_player.global_position)
	_sab._go(Sablik.CHASE)
	await create_timer(0.3).timeout
	cupboard.interact(_player)
	_check(_sab._cup_seen, "he watches you get in")
	for i in 900:
		if _sab.state == Sablik.AWAY and not _sab._busy:
			break
		await create_timer(1.0 / 60.0).timeout
	_check(_sab._cup == null and not SchoolInside.contains(_player.global_position), "and has you out of it")

	# Hearing: a sprint, not a crouch.
	_put(Vector3(12.8, f + 0.05, -8.6))
	_sab.npc.global_position = _player.global_position + Vector3(0, 0, 9.0)
	_player.velocity = Vector3(3.5, 0, 0)
	_check(_sab._hears(), "a sprint carries nine metres")
	_player.set("_is_crouching", true)
	_check(not _sab._hears(), "crouching doesn't")
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
