extends SceneTree

## Screenshots of phase 2: journal (J), map ring for a known place, the
## "ask Petr" choice. Boots Main from a fake save; restores the real save after.
##   godot --path . --script tools/quest_shots.gd -- <out_dir>

var out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	_run.call_deferred()


func _snap(name: String) -> void:
	RenderingServer.force_draw()
	await process_frame
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("saved ", name)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	await process_frame
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	sg.pending = {
		"version": 1, "chapter": 1, "phase": 6, "label": "Thinkhome", "seed": 5,
		"brief": "Patrik — floor 2, room 5 — ask for a screwdriver",
		"inventory": ["", "", "cutter", ""], "selected": 2,
		"player": {"pos": [0, 0, 0], "yaw": 0.0},
		"flags": {"cutter_taken": true},
		"quests": {"order": 3, "marks": ["2:room_5"], "quests": {
			"internet": {"title": "No signal", "giver": "Petr", "step": "find the router in the basement", "state": "active", "order": 1},
			"vacuum": {"title": "2 a.m. vacuum", "giver": "Petr", "step": "the vacuum is somewhere in the building", "state": "active", "order": 2},
			"startup": {"title": "Fridge raid", "giver": "", "step": "", "state": "done", "order": 3},
		}},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _wait(120)
	var story = get_first_node_in_group("story_director")
	var c: Vector3 = story._room_center(2, "room_6b")
	story._player.global_position = c + Vector3(0, 0.1, 1.5)
	await _wait(60)

	var ql = get_first_node_in_group("quest_log")
	var pm = get_first_node_in_group("pause_menu")
	pm.pause(pm._tab_index("journal"))
	await _wait(10)
	await _snap("journal")
	pm.resume()

	var map = get_first_node_in_group("building_map")
	map.visible = true
	map._canvas.queue_redraw()
	await _wait(10)
	await _snap("map_ring")
	map.visible = false

	story._ask_petr()
	await _wait(120)
	await _snap("ask_petr")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	quit()
