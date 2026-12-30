extends SceneTree

## Dev test: with the screwdriver, on the stairs to the 3rd floor, Honza runs up from
## behind, shoves you, lets you go again and shuts himself in the shower. Once.
##   godot --headless --path . --script tools/honza_test.gd

var _fails := 0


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
	sg.pending = {"chapter": 1, "phase": 7, "label": "t", "seed": 77, "brief": "", "inventory": ["screwdriver", "", "", ""], "selected": 0,
		"player": {"pos": [13.6, 9.65, 34.1], "yaw": 0.0}, "flags": {}, "quests": {}}
	change_scene_to_file("res://scenes/Main.tscn")
	await create_timer(3.0).timeout
	var st = get_nodes_in_group("story_director").filter(func(n): return n.is_inside_tree())[0]
	var hz = st.get_node("Honza")
	var p = st._player
	_check(st.phase == st.Phase.HAS_SCREWDRIVER and hz.npc == null, "not in the corridor")
	p.global_position = Vector3(12.3, 11.0, 28.5)
	await create_timer(0.3).timeout
	_check(hz.npc != null, "on the stairs: here he comes")
	var from: Vector3 = p.global_position
	var t := 0.0
	while not hz._shoved and t < 8.0:
		await create_timer(0.05).timeout
		t += 0.05
	_check(hz._shoved and t > 0.7, "shoved after %.1f s" % t)
	var past: Vector3 = hz.npc.global_position
	await create_timer(0.6).timeout
	_check(hz._mouth.playing and hz.npc.global_position.distance_to(past) > 2.5, "laughing, and still running")
	await create_timer(1.0).timeout
	var moved: Vector3 = p.global_position - from
	_check(absf(moved.x) > 0.15 and p.global_position.x > 11.1 and absf(moved.y) < 0.5, "pushed aside, still on the stairs %s" % moved)
	_check(not st._player_locked and not p._look_locked, "free to go")
	t = 0.0
	while hz._next > 0 and t < 15.0:
		await create_timer(0.1).timeout
		t += 0.1
	_check(hz._next == 0 and not hz.npc.visible, "gone")
	_check(hz._shower_door != null and hz._shower_door.locked and st._door_world_pos(hz._shower_door).distance_to(Vector3(3.64, 14.4, 26.26)) < 2.0, "the shower is occupied")
	await create_timer(0.5).timeout
	_check(hz._next == 0 and bool(st._side.get("honza", false)), "only once")
	_check(st.phase == st.Phase.HAS_SCREWDRIVER, "the quest goes on")
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit(_fails)
