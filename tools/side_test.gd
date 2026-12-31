extends SceneTree

## Dev test: chapter 2 side quests end to end + save round trip.
##   godot --headless --path . --script tools/side_test.gd

const HANDS := preload("res://tools/hand_solver.gd")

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
			["startup", "Energy drinks", "Patrik"], ["patrik", "Wake Patrik", "Patrik"]]:
		order += 1
		qs[q[0]] = {"title": q[1], "giver": q[2], "step": "-", "state": "active", "order": order}
	# Mario's roof quest has its own test (mario_test); here it's already done.
	order += 1
	qs["mario"] = {"title": "Roof pics", "giver": "Mario", "step": "-", "state": "done", "order": order}
	sg.pending = {
		"chapter": 2, "phase": 16, "label": "Sablík do senátu", "seed": 4242,
		"brief": "nobody can stay stuck — journal (J)",
		"inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [3.0, 4.85, 34.5], "yaw": 0.0},
		"flags": {"side": {"mario": "done"}}, "quests": {"quests": qs, "marks": [], "order": order},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	var story := _story()
	_check(story != null and int(story.phase) == story.Phase.CH2_MET_PETR, "booted with petr's list (%d)" % int(story.phase))
	await create_timer(1.5).timeout
	_check(get_nodes_in_group("story_reserve").is_empty(), "reserve colliders removed")
	var net = story._level.get_node_or_null("NetBox")
	_check(net != null, "net box in the basement")
	_check(story._vac_pickup != null, "vacuum spawned at " + str(story._vac_spot))
	_check(story._startup_door != null and story._startup_door.locked, "startup door locked")
	_check(story._can_box != null, "box of cans built")
	print("advice: ", story._side_advice())

	_check(net.get_node_or_null("QuestHighlight") == null and story._vac_pickup.get_node_or_null("QuestHighlight") != null, "vacuum highlighted, the net box only once you have a switch")
	_check(story._can_box.get_node_or_null("QuestHighlight") == null, "the box of cans is not, yet")
	var vb: Dictionary = story._room_bounds(int(story._vac_spot[0]), str(story._vac_spot[1]))
	var vp: Vector3 = story._vac_pickup.global_position
	var edge: float = minf(minf(vp.x - vb["min_x"], vb["max_x"] - vp.x), minf(vp.z - vb["min_z"], vb["max_z"] - vp.z))
	_check(edge > 0.3 and edge < 0.8, "the vacuum stands by a wall (%.2f m)" % edge)

	# Internet (getting the switch out of the school: school_test)
	story.on_prop_interact("net_box", net)
	await _frames(3)
	_check(not HandGame.running(story), "nothing to plug in without a switch")
	_check(net.global_position.y < -1.0, "the box is in the basement (%.1f)" % net.global_position.y)
	story._inv.give_item("switch", true)
	await create_timer(0.6).timeout
	_check(net.get_node_or_null("QuestHighlight") != null and str(story._school_step()).contains("basement"), "with the switch: " + story._school_step())
	story.on_prop_interact("net_box", net)
	_check(await HANDS.leave(self) and not bool(story._side.get("net_fixed", false)) and not story._player_locked, "Q walks away from the cable")
	story.on_prop_interact("net_box", net)
	await HANDS.solve(self)
	_check(bool(story._side.get("net_fixed", false)) and not story._inv.has_item("switch"), "the switch is in")
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return story._quests.state("internet") == "done")
	_check(story._quests.state("internet") == "done", "internet done")
	await _frames(5)

	# Vacuum
	story._vac_pickup.interact(story._player)
	await HANDS.solve(self)
	await create_timer(0.8).timeout
	_check(story._inv.has_item("vacuum"), "vacuum in inventory")
	print("advice: ", story._side_advice())
	story.on_npc_interact("petr", story._petr, story._player)
	await _advance_until(story, func(): return story._quests.state("vacuum") == "done")
	_check(story._quests.state("vacuum") == "done" and not story._inv.has_item("vacuum"), "vacuum handed in")
	await _frames(5)

	# Startup
	story._startup_door.interact(story._player)
	await HANDS.solve(self)
	_check(not story._startup_door.locked, "keypad 0447 opened the startup")
	await _frames(30)
	_check(story._can_box.get_node_or_null("QuestHighlight") != null, "the box of cans is highlighted")
	story.on_prop_interact("startup_box", story._can_spot)
	await HANDS.solve(self, true)   # with the keyboard
	_check(story._can_box.has_meta("open"), "the box is cut open")
	_check(story._inv.has_item("energy"), "energy drink taken")
	_check(story._quests.state("startup") == "done", "startup done")
	_check(str(story._brief_text).begins_with("wake patrik"), "brief moved on from GRINDSET: " + str(story._brief_text))
	await _frames(5)

	# Patrik
	# The can doesn't have to be the selected item.
	story._inv.select_slot(story._inv.get_items().find(""))
	_check(story._inv.get_selected_id() != "energy", "can not in hand")
	story.on_npc_interact("patrik", story._patrik, story._player)
	await _advance_until(story, func(): return story._quests.state("patrik") == "done")
	_check(story._quests.state("patrik") == "done" and not story._inv.has_item("energy"), "patrik awake")
	_check(story._quests.done_count() == 5, "5/5")
	await create_timer(2.8).timeout
	_check(str(story._brief_text).contains("mario"), "brief: " + str(story._brief_text))
	_check(int(story.phase) == story.Phase.CH2_MET_PETR, "clock not yet")
	_check(str(sg.read().get("label", "")) == "Petr's list 5/5", "save label " + str(sg.read().get("label", "")))
	_check(not story._petr_hand_in() and str(story._side_advice()[0]).contains("ask mario"), "petr sends you to mario about the clocks")
	story.on_npc_interact("mario", story._mario.npc, story._player)
	await _advance_until(story, func(): return int(story.phase) == story.Phase.CH2_CLOCK_FOUND)
	_check(int(story.phase) == story.Phase.CH2_CLOCK_FOUND, "mario: the master clock is last")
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
	_check(story._quests.done_count() == 5, "restored 5/5")
	_check(not story._startup_door.locked, "restored startup open")
	_check(story._can_box.has_meta("open"), "restored box still open")
	_check(story._vac_pickup == null, "restored vacuum gone")
	_check(bool(story._side.get("patrik_awake", false)), "restored patrik awake")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
