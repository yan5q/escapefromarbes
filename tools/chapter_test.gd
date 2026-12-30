extends SceneTree

## Dev test: chapter 1 ending → the 4:47 loop → chapter 2 up to the master
## clock, then a chapter 2 save round trip. Leaves user://save.json as it was.
##   godot --headless --path . --script tools/chapter_test.gd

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


## Click through dialogue until `done` says so (or give up).
func _advance_until(story: Node, done: Callable, max_frames := 2400) -> void:
	for i in max_frames:
		if done.call():
			return
		var dlg = story._dialogue
		if dlg and i % 6 == 0:
			dlg.emit_signal("line_finished")
		await process_frame


func _run() -> void:
	await _frames(3)
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()

	# --- Chapter 1, screwdriver in hand, outside the office -------------------
	sg.pending = {
		"chapter": 1, "phase": 7, "label": "Screwdriver", "seed": 77,
		"brief": "your office — select screwdriver, E on the door, then kick",
		"inventory": ["", "screwdriver", "", ""], "selected": 0,   # screwdriver carried, not in hand
		"player": {"pos": [18.0, 14.45, 34.5], "yaw": 0.0},
		"flags": {"cutter_taken": false}, "quests": {},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	var story := _story()
	_check(story != null and int(story.chapter) == 1, "chapter 1 booted")
	var door = story._office_door
	_check(door != null and door.locked, "office door sealed")
	_check(story.try_use_item_on_door(door, "screwdriver", story._player), "screwdriver tried")
	await preload("res://tools/hand_solver.gd").solve(self)
	_check(door.is_screwdriver_lodged(), "screwdriver lodged")
	_check(story._main_door.interact_hint() == "open", "other doors: open")
	door.interact(story._player)
	await _frames(10)
	_check(int(story.phase) == story.Phase.KEYS_INSIDE, "kick → keys inside (%d)" % int(story.phase))
	_check(door.interact_hint() == "" and story._main_door.interact_hint() == "", "no door hints after the kick (%s | %s)" % [door.interact_hint(), story._main_door.interact_hint()])
	_check(story._mr_t == null, "no Mr. T in chapter 1")
	var keys = story._level.get_node_or_null("OfficeKeys")
	_check(keys != null, "keys pickup in the office")
	await create_timer(0.6).timeout   # the highlight follows the story twice a second
	if keys:
		var kp: Vector3 = keys.global_position
		_check(absf(kp.y - 14.825) < 0.02, "keys on the table, not the floor (%s)" % str(kp))
		_check(keys.get_node_or_null("QuestHighlight") != null, "the keys are highlighted")
		var room_b: Dictionary = story._room_bounds(3, "room_1")
		_check(kp.x > float(room_b["min_x"]) and kp.x < float(room_b["max_x"]) and kp.z > float(room_b["min_z"]) and kp.z < float(room_b["max_z"]),
			"keys inside the office footprint")
	if keys:
		keys.interact(story._player)
		await create_timer(0.8).timeout
	_check(int(story.phase) == story.Phase.HAS_KEYS, "picked keys → HAS_KEYS")
	_check(story._inv.has_item("keys"), "keys in inventory")
	_check(str(sg.read().get("label", "")) == "Keys", "checkpoint 'Keys' written")

	# --- Main door → 4:47 → chapter 2 ----------------------------------------
	var main_door = story._main_door
	_check(main_door != null, "main door found")
	story._inv.select_slot(story._inv.get_items().find(""))
	main_door.interact(story._player)
	_check(int(story.phase) == story.Phase.LOOP_RESET, "loop reset started")
	await _advance_until(story, func(): return not is_instance_valid(story) or not story.is_inside_tree(), 900)
	var loading = root.get_node("Loading")
	for i in 1200:
		if not loading.is_busy():
			break
		await process_frame
	await _frames(30)
	story = _story()
	_check(story != null and int(story.chapter) == 2, "chapter 2 booted")
	_check(int(story.phase) == story.Phase.CH2_WAKE, "phase CH2_WAKE")
	var pp: Vector3 = story._player.global_position
	_check(story._player_in_room(3, "room_1"), "woke in the office (%s)" % str(pp))
	_check(story._inv.has_item("keys") and not story._inv.has_item("screwdriver"), "only the keys")
	_check(story._main_door != null and story._main_door.locked, "main door won't open")
	_check(not story._office_handle_broken, "office door works again")
	await create_timer(6.5).timeout
	var saved: Dictionary = sg.read()
	_check(int(saved.get("chapter", 0)) == 2 and not bool(saved.get("fresh", false)), "chapter 2 checkpoint written")
	_check(str(sg.describe()).begins_with("Chapter 2"), "describe: " + str(sg.describe()))

	# --- Petr doesn't know you ------------------------------------------------
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.CH2_MET_PETR)
	_check(int(story.phase) == story.Phase.CH2_MET_PETR, "Petr → CH2_MET_PETR")
	_check(story._quests.quests.size() == 2, "petr handed out net + vacuum")
	story.on_npc_interact("patrik", story._patrik, story._player)
	await _advance_until(story, func(): return story._quests.quests.size() == 4)
	_check(story._quests.quests.size() == 4 and story._quests.quests["startup"]["giver"] == "Patrik", "patrik asked for the energy drink")
	await _frames(10)
	_check(story._master_clock != null, "master clock built")
	story.on_prop_interact("master_clock", story._master_clock)
	await _frames(5)
	_check(int(story.phase) == story.Phase.CH2_MET_PETR, "clock is just a cabinet until petr mentions it")
	_check(str(sg.read().get("label", "")) == "Sablík do senátu", "checkpoint after petr")

	# --- Restore the chapter 2 save -------------------------------------------
	sg.pending = sg.read()
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	story = _story()
	_check(story != null and int(story.chapter) == 2, "restored chapter 2")
	_check(int(story.phase) == story.Phase.CH2_MET_PETR, "restored phase")
	_check(story._quests.quests.size() == 4, "restored quests")
	_check(not story._office_handle_broken, "restored office door not sealed")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
