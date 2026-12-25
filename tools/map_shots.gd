extends SceneTree

## Screenshots of the M map on several floors.
## godot --path . --script tools/map_shots.gd -- <out_dir>

var out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	_run.call_deferred()


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 90:
		await process_frame
	var p := get_first_node_in_group("player") as Node3D
	var map := current_scene.get_node("BuildingMap")
	map.visible = true
	# [floor, x, z, yaw]
	for s in [[0, 22.0, 14.0, 0.0], [2, 23.0, 40.0, 1.6], [3, 18.0, 27.0, 3.1]]:
		p.global_position = Vector3(s[1], s[0] * 4.8 + 0.1, s[2])
		p.rotation.y = s[3]
		for i in 4:
			await process_frame
		RenderingServer.force_draw()
		await process_frame
		root.get_texture().get_image().save_png(out + "/map_%d.png" % s[0])
		print("saved ", s[0])
	quit()
