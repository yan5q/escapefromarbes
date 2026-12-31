extends SceneTree

## Dev test: walk from the house door to the school door and round into
## V Botanice (real physics + input), through the switch between the two maps.
##   godot --headless --path . --script tools/street_test.gd

var _fails := 0
var _player: CharacterBody3D


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


## Walks towards each point in turn; false when stuck.
func _follow(points: Array, patience := 3600) -> bool:
	Input.action_press("move_forward")
	for q: Vector2 in points:
		var ticks := 0
		while Vector2(_player.global_position.x, _player.global_position.z).distance_to(q) > 0.8:
			var d := q - Vector2(_player.global_position.x, _player.global_position.z)
			if not paused:
				_player.rotation.y = atan2(-d.x, -d.y)
			await physics_frame
			ticks += 1
			if ticks > patience:
				print("stuck at ", _player.global_position, " on the way to ", q)
				Input.action_release("move_forward")
				return false
	Input.action_release("move_forward")
	return true


func _door(id: String) -> Door:
	for d: Door in get_nodes_in_group("level_doors"):
		if d.story_id == id:
			return d
	return null


func _in_the_road() -> Array:
	var out: Array = []
	var things := current_scene.find_children("StreetLamp*", "Node3D", true, false)
	things.append_array(current_scene.find_child("StreetFurniture", true, false).get_children())
	for n: Node3D in things:
		var at := Vector2(n.global_position.x, n.global_position.z)
		for lane in Traffic.LANES:
			for i in lane["way"].size() - 1:
				if Geometry2D.get_closest_point_to_segment(at, lane["way"][i], lane["way"][i + 1]).distance_to(at) < Traffic.HALF_WIDTH + 0.9:
					out.append(at)
	return out


func _way_in() -> Array:
	return SchoolCourt.WAY_IN.map(SchoolCourt._world)


func _back_rooms_visible() -> bool:
	return (get_first_node_in_group("house_back_rooms") as Node3D).visible


func _run() -> void:
	for i in 3:
		await process_frame
	root.get_node("GameSession").set("free_roam", true)
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 150:
		await process_frame
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 64
	_player = current_scene.find_child("Player", true, false) as CharacterBody3D
	_player.call("set_story_locked", false)
	var front: Door
	for d in current_scene.find_children("*", "Door", true, false):
		if (d as Door).get_anchor_position().distance_to(MapZones.DOOR) < 3.0:
			front = d
	front.force_open()
	for i in 60:
		await process_frame

	var in_road := _in_the_road()
	_check(in_road.is_empty(), "no lamp, sign or bin stands where the cars go %s" % str(in_road))
	_player.global_position = Vector3(13.585, -1.6, 44.5)
	_check(_back_rooms_visible(), "indoors the whole house is there")
	_check(await _follow([Vector2(13.585, 50.6)]), "out of the front door")
	for i in 400:
		await physics_frame
	_check(MapZones.outside(_player) and _back_rooms_visible(), "the house stays on while the door is open and near")
	_check(await _follow([Vector2(9.0, 49.8), Vector2(-34.0, 49.0), Vector2(-41.6, 45.6), Vector2(-48.0, 31.5)]), "along the row, round the corner")
	_check(await _follow([Vector2(-72.9, -29.8)]), "down Preslova to the school door")
	_check(_door("school_front").get_anchor_position().distance_to(_player.global_position) < 3.5, "school door within reach")
	_check(MapZones.outside(_player) and not front.is_open() and not _back_rooms_visible(), "door shut itself, house map off")
	_check(not await _follow([Vector2(-78.2, -42.0)], 600), "V Botanice is closed off")
	_door("next_zone").force_open()
	_check(await _follow([Vector2(-72.9, -29.8), Vector2(-49.8, 30.1), ] + _way_in()), "through the school gate")
	var court: Array = []
	for q: Vector2 in SchoolCourt.LOOP:
		var w := ArbesStreets._school_frame(0.0) * Vector3(q.x, 0, q.y)
		court.append(Vector2(w.x, w.z))
	_check(await _follow(court), "round the school court")
	var out := _way_in()
	out.reverse()
	_check(_player.global_position.y < -2.3 and _back_rooms_visible(), "the court lies below the Arbes yard, back of the house showing")
	_check(await _follow(out), "and out again")
	_check(await _follow([Vector2(-48.0, 31.5),
		Vector2(-41.6, 45.6), Vector2(-34.0, 49.0), Vector2(9.0, 48.9), Vector2(13.585, 51.0)]), "back to the house on foot")
	front.force_open()
	for i in 5:
		await physics_frame
	_check(_back_rooms_visible(), "house map on as soon as the door opens")
	_check(await _follow([Vector2(13.585, 45.6)]), "inside again")
	for i in 400:
		await physics_frame
	_check(not MapZones.outside(_player) and _back_rooms_visible() and not paused, "back on the house map")
	_player.global_position = Vector3(-16.0, -2.7, 57.3)
	_check(await _follow([Vector2(-17.0, 61.5), Vector2(-23.5, 62.0), Vector2(-17.5, 70.0), Vector2(-9.3, 71.5), Vector2(23.0, 84.8), Vector2(30.0, 78.6), Vector2(41.5, 78.6), Vector2(47.0, 88.0),
		Vector2(43.0, 96.5), Vector2(32.4, 99.0), Vector2(24.0, 91.0), Vector2(25.5, 81.0), Vector2(33.0, 76.8), Vector2(42.5, 79.6), Vector2(54.0, 62.0)]), "through the park, round the fountain, out by the other path")
	_check(not await _follow([Vector2(76.0, 56.5)], 600), "the street is closed off towards Štefánikova")
	# Stand in the road: a car comes and that's the end of it.
	_player.global_position = Vector3(20.0, -2.7, 55.5)
	for i in 240 * 30:
		await physics_frame
		if paused:
			break
	_check(bool(current_scene.get_node("EndingScreen").call("is_active")), "standing in the road gets you killed")
	print("DONE fails=%d" % _fails)
	quit()
