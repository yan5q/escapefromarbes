extends SceneTree

## Dev test: Petr's internet from his list to the hand-in, on foot (real physics
## + input): the house door, SSPŠ's bolted front, NEXT ZONE, Martin, the bins, the
## back door, IT on the third floor, the servers, IT again, out by the front door,
## the box in the basement. Save round trip in the middle of the fire too.
##   godot --headless --path . --script tools/school_test.gd

const HANDS := preload("res://tools/hand_solver.gd")

var _fails := 0
var _player: CharacterBody3D
var _story: Node


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _boot(data: Dictionary) -> void:
	root.get_node("SaveGame").pending = data
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 60:
		await process_frame
	await create_timer(1.5).timeout
	for n in get_nodes_in_group("story_director"):
		if is_instance_valid(n) and n.is_inside_tree():
			_story = n
	_player = _story._player


func _follow(points: Array, seconds := 60.0) -> bool:
	Input.action_press("move_forward")
	for q: Vector2 in points:
		var ticks := 0
		while Vector2(_player.global_position.x, _player.global_position.z).distance_to(q) > 0.5:
			var d := q - Vector2(_player.global_position.x, _player.global_position.z)
			_player.rotation.y = atan2(-d.x, -d.y)
			await physics_frame
			ticks += 1
			if ticks > seconds * Engine.physics_ticks_per_second or paused:
				print("stuck at ", _player.global_position, " on the way to ", q, " paused=", paused)
				Input.action_release("move_forward")
				return false
	Input.action_release("move_forward")
	return true


## A point in the school's frame.
func _s(x: float, z: float) -> Vector2:
	var w := ArbesStreets._school_frame(0.0) * Vector3(x, 0, z)
	return Vector2(w.x, w.z)


## Looks at a point and presses E on whatever the crosshair has.
func _use(at: Vector3, want: Node) -> bool:
	var to: Vector3 = at - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	for i in 6:
		await physics_frame
	var eye: Vector3 = _player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye + to.normalized() * 2.6)
	q.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(q)
	var ok: bool = not hit.is_empty() and (want == hit["collider"] or want.is_ancestor_of(hit["collider"]))
	if not ok:
		print("crosshair is on ", hit)
	want.call("interact", _player)
	return ok


## Clicks through whatever is being said.
func _talk_until(done: Callable) -> void:
	for i in 1500:
		if done.call():
			return
		if i % 6 == 0:
			_story._dialogue.emit_signal("line_finished")
		await process_frame


func _middle(d: Door) -> Vector3:
	return d.get_anchor_position() + Vector3(0, 1.2, 0)


func _run() -> void:
	for i in 3:
		await process_frame
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	var qs := {"internet": {"title": "Petr's internet", "giver": "Petr", "step": "-", "state": "active", "order": 1}}
	await _boot({
		"chapter": 2, "phase": 16, "label": "x", "seed": 4242, "brief": "", "inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [13.585, -1.6, 44.0], "yaw": 0.0}, "flags": {}, "quests": {"quests": qs, "marks": [], "order": 1},
	})
	for t in get_nodes_in_group("traffic") + current_scene.find_children("*", "Traffic", true, false):
		t.process_mode = Node.PROCESS_MODE_DISABLED      # cars have their own test
	_story._sablik.process_mode = Node.PROCESS_MODE_DISABLED      # and so has he
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 64
	var front: Door = _story._school_doors["school_front"]
	var back: Door = _story._school_doors["school_back"]
	var zone: Door = _story._school_doors["next_zone"]
	_check(str(_story._brief_text).contains("sspš"), "brief: " + _story._brief_text)

	var up := [_s(28.6, -14.2), _s(SchoolCourt.DOOR_X, -14.2)]
	_story._main_door.interact(_player)
	_check(_story._main_door.is_open(), "the house lets you out for this")
	await create_timer(1.5).timeout
	_check(await _follow([Vector2(13.585, 49.8), Vector2(-34.0, 49.0), Vector2(-41.6, 45.6), Vector2(-48.0, 31.5), _s(11.4, 1.6)]), "to the school's front door")
	_check(await _use(_middle(front), front) and not front.is_open() and bool(_story._side.get("school_bolted")), "bolted: " + _story._brief_text)
	_check(await _follow([_s(57.1, 1.8)]) and not await _follow([_s(57.1, -3.0)], 4.0), "the NEXT ZONE door is shut")
	await _follow([_s(57.1, 1.8)])
	_check(await _use(_middle(zone), zone) and zone.is_open(), "it opens")
	await create_timer(1.0).timeout
	_check(await _follow(SchoolCourt.WAY_IN.map(SchoolCourt._world) + [_s(49.4, -14.6)]), "through the passage to martin")
	_check(await _use(_story._martin.global_position + Vector3(0, 1.3, 0), _story._martin), "martin is within reach")
	await _talk_until(func() -> bool: return bool(_story._side.get("martin_met", false)))
	_check(bool(_story._side.get("martin_met", false)), "he needs people")
	_check(await _follow(up), "through the court, up the steps")
	_check(_player.global_position.y > -2.2, "six steps up (%.2f)" % _player.global_position.y)
	_check(await _use(_middle(back), back) and not back.is_open() and bool(_story._side.get("school_tried")), "locked: " + _story._brief_text)

	_check(await _follow([_s(28.6, -14.2), _s(55.4, -15.4)]), "back to the bins")
	await create_timer(1.5).timeout
	var bins := get_nodes_in_group("school_bins")
	_check(bins.size() == 6 and bins[0].has_node("QuestHighlight"), "six bins, lit up")
	var dug := 0
	for b: Node3D in bins:
		await _follow([_s(55.1, SchoolCourt.BINS[dug].y)])
		_check(await _use(b.global_position + Vector3(0, 0.9, 0), b), "bin %d under the crosshair" % dug)
		dug += 1
		await process_frame
		if HandGame.running(_story):
			await HANDS.solve(self)
			break
	_check(_story._inv.has_item("clip") and dug > 1, "a clip in bin %d: %s" % [dug, _story._brief_text])
	_check(await _follow([_s(55.4, -15.4)] + up), "back up the steps")
	_check(await _use(_middle(back), back), "at the lock")
	_check(await HANDS.leave(self) and back.locked, "Q walks away from the lock")
	back.interact(_player)
	await HANDS.solve(self)
	_check(not back.locked and back.is_open() and not _story._inv.has_item("clip"), "picked: " + _story._brief_text)

	await create_timer(1.0).timeout
	var climb := [_s(12.8, -7.6), _s(12.5, -11.5), _s(10.4, -11.7), _s(5.1, -11.7), _s(5.1, -6.25), _s(10.6, -6.25)]
	var down := climb.duplicate()
	down.reverse()
	var up_all := []
	var down_all := []
	for i in SchoolHall.FLOORS - 1:
		up_all += climb
		down_all += down
	var mouth := [_s(14.65, -9.0), _s(14.65, -13.4)]
	var back_out := [_s(14.65, -13.4), _s(14.65, -9.0)]
	var hall := func(z: float) -> Vector2:      # down the middle of the left corridor
		var at := SchoolHall._bend() * Vector3(1.45, 0, z)
		return _s(at.x, at.z)
	var room := func(k: int, x: float, z: float) -> Vector2:
		var at := SchoolInside.room_at(k) * Vector3(x, 0, z)
		return _s(at.x, at.z)
	var it := SchoolInside.IT
	var to_it := mouth + [hall.call(SchoolHall.bay(0))]
	var to_servers := mouth + [hall.call(SchoolHall.bay(1))]
	var it_door := current_scene.find_child("SchoolIt", true, false) as Door
	var servers := current_scene.find_child("SchoolServers", true, false) as Door
	var admin: Node3D = _story._it_people[0]
	_check(await _follow([_s(23.6, -12.2), _s(23.6, -6.6), _s(17.6, -6.6), _s(15.6, -7.6)] + up_all + to_it), "up to the third floor, left, the first door on the right")
	_story._it_switch.interact(_player)
	_story._wires.interact(_player)
	_check(not _story._inv.has_item("switch") and not HandGame.running(_story), "no switch and no fire yet")
	_check(await _use(_middle(it_door), it_door) and it_door.is_open(), "IT's door")
	_check(admin.find_children("*", "AudioStreamPlayer3D", true, false).size() == 1, "they scream the moment it opens")
	for i in 600:
		if _story._dialogue_busy:
			break
		await process_frame
	_check(_story._dialogue_busy and SchoolInside.in_room(_player.global_position) and _player.is_physics_processing(), "two steps in")
	for who in _story._it_people:
		var sight := PhysicsRayQueryParameters3D.create(_player.camera.global_position, who.head_position())
		sight.exclude = [_player.get_rid()]
		var seen: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(sight)
		_check(seen.is_empty() or who.is_ancestor_of(seen["collider"]), "you can see " + who.display_name)
	_check(admin.find_children("Vr", "Node3D", true, false).size() == 3 and _story._it_people[1]._idle_mode == "sit", "one in VR, one watching: nobody working")
	await _talk_until(func() -> bool: return bool(_story._side.get("it_asked", false)))
	await create_timer(1.0).timeout
	_check(bool(_story._side.get("it_asked", false)) and not _story._player_locked, "told to fuck off: " + _story._brief_text)
	_check(await _follow([room.call(it, 12.4, -22.6), room.call(it, 12.0, -22.6)]), "into IT")
	_check(SchoolInside.contains(_player.global_position) and MapZones.outside(_player) and _player.global_position.y > 5.0, "in the school, up high (%.1f)" % _player.global_position.y)
	_check(await _use(admin.global_position + Vector3(0, 1.4, 0), admin), "the admin is within reach")
	await _talk_until(func() -> bool: return not _story._dialogue_busy)
	await create_timer(0.5).timeout
	_story._it_switch.interact(_player)
	_check(not _story._inv.has_item("switch"), "still not with them watching")

	_check(await _follow([room.call(it, 12.4, -22.6), hall.call(SchoolHall.bay(0))] + back_out + down_all + to_servers), "down to the ground floor, left, the second door on the right")
	_check(await _use(_middle(servers), servers) and servers.is_open(), "the server room's door")
	await create_timer(1.0).timeout
	_check(await _follow([room.call(0, 10.3, -22.6)]), "in with the servers")
	_check(await _use(_story._wires.global_position, _story._wires), "the wires are within reach")
	await HANDS.solve(self)
	_check(bool(_story._side.get("servers_burnt", false)) and _story._fire != null and not admin.visible, "burning, and IT has run: " + _story._brief_text)
	var saved: Dictionary = sg.read()
	_check(await _follow([hall.call(SchoolHall.bay(1))] + back_out + up_all + to_it + [room.call(it, 12.3, -22.5), room.call(it, 10.6, -22.2), room.call(it, 9.1, -21.6)]), "back up to IT")
	_check(await _use(_story._it_switch.global_position, _story._it_switch) and _story._inv.has_item("switch"), "a switch off the shelf: " + _story._brief_text)
	_check(_story._side_step()[1][0] == -1, "the map sends you to the basement")
	_check(await _follow([room.call(it, 10.6, -22.2), room.call(it, 12.3, -22.6), hall.call(SchoolHall.bay(0))] + back_out + down_all + [_s(12.8, -7.6), _s(11.42, -6.4)]), "down through the hall")
	var glass := current_scene.find_child("SchoolGlass", true, false) as Door
	_check(await _use(_middle(glass), glass) and glass.is_open(), "the glass doors")
	await create_timer(1.0).timeout
	_check(await _follow([_s(11.42, -1.6)]), "down to the front door")
	_check(await _use(_middle(front), front) and front.is_open(), "unbolted from inside")
	await create_timer(1.0).timeout
	_check(await _follow([_s(11.42, 1.7), _s(16.0, 2.2), _s(60.0, 2.2), Vector2(-48.0, 31.5), Vector2(-41.6, 45.6), Vector2(-34.0, 49.0), Vector2(9.0, 49.8), Vector2(13.585, 50.4)]), "out, and home along the row")
	_check(not _story._main_door.is_open(), "the house door shut itself")
	_story._main_door.interact(_player)
	await create_timer(1.5).timeout
	_check(await _follow([Vector2(13.585, 45.0)]), "inside again")
	_story.on_prop_interact("net_box", _story._level.get_node("NetBox"))
	await HANDS.solve(self)
	_check(bool(_story._side.get("net_fixed")) and not _story._inv.has_item("switch") and _story._fire == null, "the switch is in: " + _story._brief_text)
	_story.on_npc_interact("petr", _story._petr, _player)
	for i in 900:
		if _story._quests.state("internet") == "done":
			break
		if i % 6 == 0:
			_story._dialogue.emit_signal("line_finished")
		await process_frame
	_check(_story._quests.state("internet") == "done", "petr's back online")
	await create_timer(1.5).timeout
	_story._main_door.interact(_player)
	_check(not _story._main_door.is_open(), "and the house door won't budge any more")

	Engine.time_scale = 1.0
	await _boot(saved)
	_check(not _story._school_doors["school_back"].locked and _story._school_doors["school_front"].locked, "restored: back door picked, front still bolted")
	_check(str(_story._brief_text).contains("take a switch") and _story._fire != null and not _story._it_people[0].visible, "restored: still burning, nobody in IT, " + _story._brief_text)
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
