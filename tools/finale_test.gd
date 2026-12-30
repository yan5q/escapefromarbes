extends SceneTree

## Dev test: the finale. All four quests → clock holds → Mr. T → boss → true
## ending text; then 2/4 forced → good ending text; then the 4:48 save restores.
##   godot --headless --path . --script tools/finale_test.gd

var _fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _story() -> Node:
	for n in get_nodes_in_group("story_director"):
		if is_instance_valid(n) and n.is_inside_tree():
			return n
	return null


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _advance_until(story: Node, done: Callable, max_frames := 1800) -> void:
	for i in max_frames:
		if done.call():
			return
		if story._dialogue and i % 6 == 0:
			story._dialogue.emit_signal("line_finished")
		await process_frame


func _boot(done_ids: Array) -> Node:
	var sg = root.get_node("SaveGame")
	var qs := {}
	var order := 0
	for id in ["internet", "vacuum", "startup", "patrik", "mario"]:
		order += 1
		qs[id] = {"title": id, "giver": "", "step": "-", "state": "done" if id in done_ids else "active", "order": order}
	sg.pending = {
		"chapter": 2, "phase": 17, "label": "x", "seed": 4242, "brief": "",
		"inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [21.0, -3.55, 2.6], "yaw": 0.0},
		"flags": {"side": {"net_fixed": true, "vac_taken": true, "startup_open": true,
			"energy_taken": true, "patrik_awake": "patrik" in done_ids}},
		"quests": {"quests": qs, "marks": [], "order": order},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	return _story()


func _run() -> void:
	await _frames(3)
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()

	# --- True route ---------------------------------------------------------
	var story := await _boot(["internet", "vacuum", "startup", "patrik", "mario"])
	_check(story != null and int(story.phase) == story.Phase.CH2_CLOCK_FOUND, "booted 5/5")
	story.on_prop_interact("master_clock", story._master_clock)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.MR_T_PRESSURE)
	_check(int(story.phase) == story.Phase.MR_T_PRESSURE, "clock held → morning")
	_check(str(story._side.get("clock", "")) == "held", "clock state held")
	_check(story._mr_t != null and is_instance_valid(story._mr_t), "Mr. T came in")
	_check(story._flicker.is_empty(), "lights steady")
	var mp := story._mclock_hands[1] as Node3D
	_check(absf(mp.rotation.z + deg_to_rad(288.0)) < 0.01, "master clock on 4:48")
	await _frames(5)
	_check(str(sg.read().get("label", "")) == "4:48", "checkpoint 4:48")
	var morning_save: Dictionary = sg.read()

	# Walk up to the door → confrontation.
	story._player.global_position = story._mr_t.global_position + Vector3(0, 0.1, -2.0)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.CONFRONTATION, 300)
	_check(int(story.phase) == story.Phase.CONFRONTATION, "confrontation at the door")
	story._dialogue_queue.clear()
	if story._dialogue:
		story._dialogue.close()
	story._run_attack_boss()
	await _advance_until(story, func(): return int(story.phase) == story.Phase.BOSS, 600)
	_check(int(story.phase) == story.Phase.BOSS, "boss fight")
	_check(story._inv.has_item("cutter"), "cutter for the fight")
	_check(is_equal_approx(float(story._mr_t.get("_approach_scale")), 1.0), "Mr. T full size")
	story._finish_boss()
	await _advance_until(story, func(): return int(story.phase) == story.Phase.ENDING and not story._player_locked, 900)
	_check(int(story.phase) == story.Phase.ENDING, "boss down")
	_check(story._level.get_node_or_null("BossKeys") == null, "no second keys")
	var lines: PackedStringArray = story._escape_lines()
	_check("\n".join(lines).contains("true ending") and "\n".join(lines).contains("4:48"), "true ending text")
	story._main_door.interact(story._player)
	await _frames(10)
	_check(int(story.phase) == story.Phase.ENDING and story._player_locked, "walked out")

	# --- Good ending: run past Mr. T ---------------------------------------
	story = await _boot(["internet", "vacuum", "startup", "patrik", "mario"])
	story.phase = story.Phase.CH2_CLOCK_FOUND
	story.on_prop_interact("master_clock", story._master_clock)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.MR_T_PRESSURE)
	story._player.global_position = story._mr_t.global_position + Vector3(0, 0.1, -2.0)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.CONFRONTATION, 300)
	story._dialogue_queue.clear()
	story._on_choice_made("run")
	await _advance_until(story, func(): return story._ran_past and story._player_locked and not story._scene_lock, 600)
	_check(int(story.phase) == story.Phase.ENDING and story._ran_past, "ran past Mr. T")
	var rl := "\n".join(story._escape_lines())
	_check(rl.contains("good ending") and rl.contains("card doesn't open"), "good ending: written up, thrown out")

	# --- Clock before petr mentions it ---------------------------------------
	story = await _boot(["internet", "startup"])
	story.phase = story.Phase.CH2_MET_PETR
	story.on_prop_interact("master_clock", story._master_clock)
	await _frames(5)
	_check(int(story.phase) == story.Phase.CH2_MET_PETR and not story._player_locked, "clock does nothing mid-list")

	# --- Restore the morning -------------------------------------------------
	sg.pending = morning_save
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	story = _story()
	_check(int(story.phase) == story.Phase.MR_T_PRESSURE, "restored at 4:48")
	_check(story._mr_t != null, "restored Mr. T")
	var mp2 := story._mclock_hands[1] as Node3D
	_check(absf(mp2.rotation.z + deg_to_rad(288.0)) < 0.01, "restored clock on 4:48")

	Engine.time_scale = 1.0
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
