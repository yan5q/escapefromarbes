extends SceneTree

## Dev test: chapter 2 side quests end to end + save round trip.
##   godot --headless --path . --script tools/side_test.gd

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


func _run() -> void:
	await _frames(3)
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	var qs := {}
	var order := 0
	for q in [["internet", "Petr's internet", "Petr"], ["vacuum", "The vacuum", "Petr"],
			["patrik", "Wake Patrik", "Petr"]]:
		order += 1
		qs[q[0]] = {"title": q[1], "giver": q[2], "step": "-", "state": "active", "order": order}
	sg.pending = {
		"chapter": 2, "phase": 16, "label": "Sablík do senátu", "seed": 4242,
		"brief": "nobody can stay stuck — journal (J)",
		"inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [3.0, 4.85, 34.5], "yaw": 0.0},
		"flags": {}, "quests": {"quests": qs, "marks": [], "order": order},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	var story := _story()
	_check(story != null and int(story.phase) == story.Phase.CH2_MET_PETR, "booted with petr's list (%d)" % int(story.phase))
	await create_timer(1.5).timeout
	_check(get_nodes_in_group("story_reserve").is_empty(), "reserve colliders removed")
	var net = story._level.get_node_or_null("NetBox")
	_check(net != null, "net box in cellar " + str(story._net_room))
	_check(story._vac_pickup != null, "vacuum spawned at " + str(story._vac_spot))
	_check(story._startup_door != null and story._startup_door.locked, "startup door locked")
	_check(story._fridge != null, "fridge built")
	print("advice: ", story._side_advice())

	# Internet
	story.on_prop_interact("net_box", net)
	_check(bool(story._side.get("net_fixed", false)), "cable plugged")
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return story._quests.state("internet") == "done")
	_check(story._quests.state("internet") == "done", "internet done")
	await _frames(5)

	# Vacuum
	story._vac_pickup.interact(story._player)
	await create_timer(0.8).timeout
	_check(story._inv.has_item("vacuum"), "vacuum in inventory")
	print("advice: ", story._side_advice())
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return story._quests.state("vacuum") == "done")
	_check(story._quests.state("vacuum") == "done" and not story._inv.has_item("vacuum"), "vacuum handed in")
	await _frames(5)

	# Patrik won't wake → Petr knows about the energy drinks
	story._startup_door.interact(story._player)
	await _frames(5)
	_check(story._startup_door.locked, "keypad refuses before anyone mentions it")
	story.on_npc_interact("patrik", story._patrik, story._player)
	_check(bool(story._side.get("patrik_tried", false)), "tried to wake patrik")
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return story._quests.state("startup") == "active")
	_check(story._quests.state("startup") == "active", "petr gave the startup quest")
	await _frames(5)

	# Startup
	story._startup_door.interact(story._player)
	await create_timer(2.6).timeout
	_check(not story._startup_door.locked, "keypad 0447 opened the startup")
	story.on_prop_interact("startup_fridge", story._fridge)
	_check(story._inv.has_item("energy"), "energy drink taken")
	_check(story._quests.state("startup") == "done", "startup done")
	await _frames(5)

	# Patrik
	story.on_npc_interact("patrik", story._patrik, story._player)
	_check(story._quests.state("patrik") == "active", "patrik needs the can selected")
	var items: Array = story._inv.get_items()
	story._inv.select_slot(items.find("energy"))
	story.on_npc_interact("patrik", story._patrik, story._player)
	await _advance_until(story, func(): return story._quests.state("patrik") == "done")
	_check(story._quests.state("patrik") == "done" and not story._inv.has_item("energy"), "patrik awake")
	_check(story._quests.done_count() == 4, "4/4")
	await create_timer(2.8).timeout
	_check(str(story._brief_text).contains("petr"), "brief: " + str(story._brief_text))
	_check(int(story.phase) == story.Phase.CH2_MET_PETR, "clock not yet")
	_check(str(sg.read().get("label", "")) == "Petr's list 4/4", "save label " + str(sg.read().get("label", "")))
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.CH2_CLOCK_FOUND)
	_check(int(story.phase) == story.Phase.CH2_CLOCK_FOUND, "petr: the master clock is last")
	_check(story._quests.marks.has("-1:room_5"), "clock marked on the map")
	await _frames(5)
	_check(not story._player_locked, "player free")
	var saved: Dictionary = sg.read()
	_check(str(saved.get("label", "")) == "The master clock", "save label " + str(saved.get("label", "")))

	# Restore
	sg.pending = saved
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	story = _story()
	_check(story._quests.done_count() == 4, "restored 4/4")
	_check(not story._startup_door.locked, "restored startup open")
	_check(story._vac_pickup == null, "restored vacuum gone")
	_check(bool(story._side.get("patrik_awake", false)), "restored patrik awake")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
