extends SceneTree

## Dev test: the chapter 1 screwdriver quest from "talked to Petr" to the keys,
## aiming the real interact ray and pressing the real E.
##   godot --headless --path . --script tools/screwdriver_test.gd

const HANDS := preload("res://tools/hand_solver.gd")

var _fails := 0
var st: Node
var p: CharacterBody3D


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _press_e() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)


func _aim(at: Vector3) -> void:
	var to: Vector3 = at - p.camera.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(3)


func _run() -> void:
	await _frames(3)
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	for via_thinkhome in [false, true]:
		sg.pending = {
			"chapter": 1, "phase": 5, "label": "Sablík do senátu", "seed": 77,
			"brief": "thinkhome — look for a screwdriver",
			"inventory": ["", "", "", ""], "selected": 0,
			"player": {"pos": [17.1, 0.1, 12.77], "yaw": 0.0}, "flags": {}, "quests": {},
		}
		change_scene_to_file("res://scenes/Main.tscn")
		await _frames(120)
		st = get_nodes_in_group("story_director").filter(func(n): return n.is_inside_tree())[0]
		p = st._player
		if via_thinkhome:
			await _aim(Vector3(15.99, 1.4, 12.2))
			await _press_e()
			await _frames(70)
			p.rotation.y = PI / 2.0
			Input.action_press("move_forward")
			await _frames(70)
			Input.action_release("move_forward")
			_check(int(st.phase) == st.Phase.THINKHOME_DONE, "walking into ThinkHome moves the quest on")

		# Every part of him answers, from the feet to the head.
		var pat = st._patrik
		var room: Vector3 = st._room_center(2, "room_5")
		var side: Vector3 = pat.global_transform.basis.x.normalized()
		if (room - pat.global_position).dot(side) < 0.0:
			side = -side
		for part in [0.2, 0.8, 1.35]:
			var spot: Vector3 = pat.global_position - pat.global_transform.basis.z.normalized() * part
			p.global_position = spot + side * 1.2 + Vector3(0, 0.1, 0)
			await _frames(20)
			await _aim(spot + Vector3(0, 0.25, 0))
			p.interact_ray.force_raycast_update()
			var hit = p.interact_ray.get_collider()
			_check(hit != null and pat.is_ancestor_of(hit), "E reaches Patrik %.1f m up his body" % part)
		await _press_e()
		await _frames(10)
		_check(st._dialogue.is_open(), "Patrik talks")
		for i in 80:
			if st._dialogue_queue.is_empty() and not st._dialogue.is_open():
				break
			await _press_e()
			await _frames(10)
		_check(st._patrik_told and not st._inv.has_item("screwdriver"), "Patrik says which drawer")
		var dr: Node3D = st._drawer
		p.global_position = dr.global_position + dr.global_basis.z * 1.25 + Vector3(0, 0.1, 0)
		await _frames(40)
		_check(dr.get_node_or_null("QuestHighlight") != null, "the drawers are highlighted")
		await _aim(dr.global_position + Vector3(0, 0.5, 0))
		_check(p.interact_hint() == "open the top drawer", "prompt: " + p.interact_hint())
		await _press_e()
		await HANDS.solve(self)
		await _frames(40)
		_check(int(st.phase) == st.Phase.HAS_SCREWDRIVER and st._inv.has_item("screwdriver"), "dug out of the drawer")

		# The office: any slot selected, E lodges, E kicks.
		st._inv.select_slot(3)
		var a: Vector3 = st._office_door.get_anchor_position()
		p.global_position = Vector3(a.x, 14.5, a.z + 1.3)
		await _frames(20)
		await _aim(Vector3(a.x + 0.3, 15.6, a.z))
		await _press_e()
		await HANDS.solve(self)
		_check(st._office_door.is_screwdriver_lodged(), "the screwdriver is wedged in")
		await _frames(30)
		await _aim(Vector3(a.x + 0.3, 15.6, a.z))
		await _press_e()
		await _frames(90)
		_check(int(st.phase) == st.Phase.KEYS_INSIDE and st._office_door._open, "E kicks the door open")
		var k: Node3D = st._level.get_node_or_null("OfficeKeys")
		_check(k != null, "the keys are in the office")
		if k:
			p.global_position = k.global_position + Vector3(-1.2, 0.1, 0)
			p.global_position.y = 14.5
			await _frames(20)
			await _aim(k.global_position + Vector3(0, 0.03, 0))
			await _press_e()
			await _frames(20)
			_check(int(st.phase) == st.Phase.HAS_KEYS, "E picks the keys up")
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup)
	print("DONE fails=%d" % _fails)
	quit(_fails)
