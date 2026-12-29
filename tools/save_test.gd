extends SceneTree

## Dev test: write a checkpoint save, boot Main through it, check the restore,
## then save again from the restored game and compare. Leaves the real
## user://save.json as it was.
##   godot --headless --path . --script tools/save_test.gd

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

	# Phase 7 = HAS_SCREWDRIVER, player in the floor-2 corridor.
	var data := {
		"chapter": 1, "phase": 7, "label": "Screwdriver", "seed": 1234,
		"brief": "your office — select screwdriver, E on the door, then kick",
		"inventory": ["", "screwdriver", "", ""], "selected": 1,
		"player": {"pos": [10.0, 9.7, 20.0], "yaw": 1.2},
		"flags": {"cutter_taken": true, "thinkhome_hint_done": true},
		"quests": {"quests": {"vacuum": {"title": "Vacuum", "giver": "Petr",
				"step": "find it", "state": "active", "order": 1}},
				"marks": ["2:room_5"], "order": 1},
	}
	_check(sg.write(data, false), "write save")
	_check(sg.has_save(), "has_save after write")
	_check(str(sg.describe()).begins_with("Chapter 1  —  Screwdriver"), "describe: " + str(sg.describe()))

	sg.pending = sg.read()
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 40:
		await process_frame
	var story = current_scene.find_child("StoryDirector", true, false)
	if story == null:
		for n in get_nodes_in_group("story_director"):
			story = n
	_check(story != null, "story director found")
	if story:
		_check(int(story.phase) == 7, "phase restored (%d)" % int(story.phase))
		_check(bool(story._office_handle_broken), "office handle broken")
		_check(story._office_door != null and story._office_door.locked, "office door sealed")
		_check(story._cutter_pickup == null, "cutter pickup removed")
		var inv = story._inv
		_check(inv.get_items()[1] == "screwdriver", "screwdriver in slot 2")
		_check(not inv.has_item("keys"), "no keys")
		_check(inv.get_selected_id() == "screwdriver", "screwdriver selected")
		var p: Vector3 = story._player.global_position
		_check(absf(p.x - 10.0) < 0.3 and absf(p.z - 20.0) < 0.3, "player position %s" % p)
		_check(absf(story._player.rotation.y - 1.2) < 0.01, "player yaw")
		_check(story._rng.seed == 1234, "seed reused")
		var ql = story._quests
		_check(ql != null, "quest log exists")
		_check(ql.state("vacuum") == "active", "side quest restored")
		_check("2:room_5" in ql.marks, "map mark kept after restore")
		_check(ql.main_step.begins_with("your office"), "journal main step = brief")
		# Stuck long enough → both hint levels fire, the second rings the office.
		story._stuck_t = 200.0
		for i in 4:
			await process_frame
		_check(story._hint_level == 2, "hint ladder reached level 2 (%d)" % story._hint_level)
		_check("3:room_1" in ql.marks, "hint 2 rings the office on the map")
		# New objective clears stale rings and the ladder.
		story._set_brief("something new")
		_check(ql.marks.is_empty() and story._hint_level == 0, "new objective resets hints")
		ql.complete("vacuum")
		_check(ql.done_count() == 1, "complete side quest")
		# Save again from the restored state: round trip.
		_check(story._checkpoint(), "checkpoint from restored game")
		var again: Dictionary = sg.read()
		_check(int(again.get("phase", -1)) == 7, "round-trip phase")
		_check(Array(again.get("inventory", [])) == ["", "screwdriver", "", ""], "round-trip inventory")
		_check(str(again["quests"]["quests"]["vacuum"]["state"]) == "done", "round-trip quest state")
		# Non-checkpoint phases must not save.
		story.phase = story.Phase.CONFRONTATION
		_check(not story._checkpoint(), "no save during the confrontation")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
