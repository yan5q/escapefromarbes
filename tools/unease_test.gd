extends SceneTree

## Dev test: every "something is wrong" event runs and leaves no trace.
##   godot --headless --path . --script tools/unease_test.gd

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
	var hall := {"pos": [10.0, 9.65, 34.1], "yaw": -PI / 2.0}
	root.get_node("SaveGame").pending = {
		"chapter": 1, "phase": 5, "label": "x", "seed": 77, "brief": "x", "inventory": ["", "", "", ""],
		"selected": 0, "player": hall, "flags": {}, "quests": {},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await create_timer(3.0).timeout
	var st = get_first_node_in_group("story_director")
	var u = st._unease
	_check(u != null and u._calm(), "runs in the quiet parts")
	var energy := func() -> float:
		var sum := 0.0
		for l in st._level.find_children("*", "OmniLight3D", true, false):
			if l.get_script() == null and not l.get_parent() is QuestHighlight:
				sum += l.light_energy
		return sum
	var before: float = energy.call()
	for kind in ["knock", "lamps", "glimpse"]:
		_check(await u.run(kind), kind)
		_check(st._creature.position == st.CREATURE_PARKED, "%s: the creature is gone after" % kind)
		_check(absf(energy.call() - before) < 0.01, "%s: the lamps are back" % kind)
	var found := 0
	for at in [[10.0, 9.65, 34.1], [16.0, 9.65, 34.1], [22.0, 9.65, 34.1], [14.0, 6.45, 34.1], [16.0, 0.05, 34.1], [13.0, -0.9, 20.0]]:
		st._player.global_position = Vector3(at[0], at[1], at[2])
		await create_timer(0.3).timeout
		var c: Dictionary = u._corner()
		print("corner from ", at, ": ", c)
		if not c.is_empty():
			found += 1
			if found == 1:
				_check((c["at"] as Vector3).distance_to(st._player.global_position) > 9.0, "peek: far away")
				_check(await u.run("peek"), "peek")
				_check(u._peeker.position == u.PEEKER_PARKED, "peek: nobody there after")
	_check(found >= 2, "corners to peek from: %d of 6 places" % found)
	st._player.global_position = Vector3(10.0, 9.65, 34.1)
	await create_timer(0.3).timeout
	Input.action_press("move_forward")
	await create_timer(0.4).timeout
	var steps := [false]
	var walk := func() -> void: steps[0] = await u.run("steps")
	walk.call()
	await create_timer(1.0).timeout
	Input.action_release("move_forward")
	await create_timer(3.0).timeout
	_check(steps[0], "steps")
	st._smoking = true
	_check(not u._calm(), "never over a scene")
	print("DONE fails=%d" % _fails)
	quit(_fails)
