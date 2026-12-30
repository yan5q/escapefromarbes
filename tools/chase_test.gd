extends SceneTree

## Dev test: the clock lever starts the chase; standing still gets you caught and
## put back at the clock; running to the office ends it and the finale goes on.
##   godot --headless --path . --script tools/chase_test.gd

var _fails := 0
const WAY := [Vector3(23.4, -3.55, 5.5), Vector3(22.3, -3.55, 9.0), Vector3(22.2, -3.55, 34.7), Vector3(12.3, -3.55, 34.7), Vector3(12.3, -3.55, 31.8),
	Vector3(12.2, 0.05, 24.6), Vector3(14.9, 0.05, 24.6), Vector3(14.9, 0.05, 31.9)]


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _run() -> void:
	for i in 3:
		await process_frame
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	sg.pending = {"chapter": 2, "phase": 8, "label": "4:48", "seed": 4242, "brief": "", "inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [21.0, -3.55, 2.1], "yaw": 0.0}, "flags": {"side": {"clock": "held"}, "scared": ["ghost", "slam"]}, "quests": {}}
	change_scene_to_file("res://scenes/Main.tscn")
	await create_timer(3.0).timeout
	var st = get_nodes_in_group("story_director").filter(func(n): return n.is_inside_tree())[0]
	_check(st.phase == st.Phase.MR_T_PRESSURE, "phase 8 is 4:48")
	var d = st._dread
	for i in 600:
		if d.chasing:
			break
		await process_frame
		await create_timer(0.01).timeout
	_check(d.chasing, "the chase starts in the clock room")
	_check(st._guide_target() == [3, "room_1"], "the notebook says: office")
	# Stand still.
	var t := 0.0
	while d.chasing and t < 8.0:
		await create_timer(0.1).timeout
		t += 0.1
	_check(not d.chasing and t > 2.0, "standing still: caught after %.1f s" % t)
	t = 0.0
	while not d.chasing and t < 8.0:
		await create_timer(0.1).timeout
		t += 0.1
	_check(d.chasing and st._player.global_position.distance_to(Vector3(21.05, -3.5, 2.05)) < 0.6, "back at the clock, chased again")
	# Run at sprint speed, straight up the real way.
	var way := WAY.duplicate()
	for f in 3:
		var y: float = f * 4.8 + 0.05
		way.append_array([Vector3(12.2, y, 31.9), Vector3(12.2, y + 2.4, 24.6), Vector3(14.9, y + 2.4, 24.6), Vector3(14.9, y + 4.8, 31.9)])
	way.append_array([Vector3(13.6, 14.45, 34.1), Vector3(18.46, 14.45, 34.1), Vector3(18.46, 14.45, 29.5)])
	st._player.set_physics_process(false)
	Engine.time_scale = 3.0
	_check(d._lights.size() > 10, "red lights show the way")
	var nearest := 99.0
	var farthest := 0.0
	var i := 0
	while i < way.size() and d.chasing:
		var pl = st._player
		if st._player_locked:      # the scream
			await process_frame
			continue
		var step: float = 3.5 * root.get_process_delta_time()
		pl.global_position = pl.global_position.move_toward(way[i], step)
		if pl.global_position.distance_to(way[i]) < 0.02:
			i += 1
		var gap: float = d._beast.global_position.distance_to(pl.global_position)
		if i > 0 and d.chasing:
			nearest = minf(nearest, gap)
			farthest = maxf(farthest, gap)
		await process_frame
	print("gap ", nearest, " .. ", farthest)
	_check(nearest > 1.3 and farthest < 20.0, "running: it stays behind you, close")
	_check(not d.chasing and st._player_in_room(3, "room_1"), "safe in the office")
	_check(st._office_door.locked and not st._office_door.is_open(), "the door is shut")
	_check(d._beast.position == d.PARKED and d._lights.is_empty() and not d._red.visible, "it is gone")
	await create_timer(9.0).timeout
	_check(not st._office_door.locked, "the door opens again")
	_check(bool(sg.read()["flags"]["side"].get("chased", false)), "saved: no second chase")
	_check(st._guide_target() == [0, "entrance"], "now the main door")
	d.start_chase()
	_check(not d.chasing, "once")
	st._player.global_position = st._mr_t.global_position + Vector3(0, 0.1, -2.0)
	for k in 200:
		await process_frame
	_check(st.phase == st.Phase.CONFRONTATION, "Mr. T still waits at the door")
	Engine.time_scale = 1.0
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit(_fails)
