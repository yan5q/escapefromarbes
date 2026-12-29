extends SceneTree

## Screenshot of the hotbar with the chapter 2 items (3D icons + held model).
##   godot --path . --script tools/item_shots.gd -- <out_dir>

var out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	await process_frame
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	sg.pending = {
		"chapter": 2, "phase": 16, "label": "x", "seed": 4242, "brief": "help petr out — journal (J)",
		"inventory": ["keys", "energy", "vacuum", "cutter"], "selected": 1,
		"player": {"pos": [18.0, 14.45, 34.5], "yaw": 0.0}, "flags": {}, "quests": {},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _wait(150)
	for sel in [1, 2]:
		var story = get_first_node_in_group("story_director")
		story._inv.select_slot(sel)
		await _wait(60)
		RenderingServer.force_draw()
		await process_frame
		root.get_texture().get_image().save_png(out + "/hotbar_%d.png" % sel)
		print("saved ", sel)
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	quit()
