extends SceneTree

## Screenshots of the save UI: menu with CONTINUE, a restored game with the
## "Saving" badge, and the ending card's way back to the menu.
##   godot --path . --script tools/save_shots.gd -- <out_dir>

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
	sg.write({
		"chapter": 1, "phase": 4, "label": "Locked out", "seed": 77,
		"brief": "go back to your office",
		"inventory": ["", "", "", ""], "selected": 0,
		"player": {"pos": [14.5, -0.9, 19.5], "yaw": 0.0},
		"flags": {}, "quests": {},
	}, false)

	change_scene_to_file("res://scenes/MainMenu.tscn")
	await _wait(240)
	await _snap("menu_continue")

	sg.pending = sg.read()
	change_scene_to_file("res://scenes/Main.tscn")
	await _wait(200)
	sg.call("_flash_badge")
	await _wait(20)
	await _snap("restored_saving")
	await _wait(100)
	await _snap("restored_saved")

	var ending := get_first_node_in_group("ending_screen")
	if ending:
		ending.call("play", false, PackedStringArray(["you said sorry.", "he kept the keys."]))
		await _wait(900)
		await _snap("ending_hint")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	quit()
