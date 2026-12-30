extends SceneTree

## Screenshot of the opening-cutscene MacBook in first person.
##   godot --path . --script tools/laptop_shot.gd -- <out_dir>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 150:
		await process_frame
	var story = get_first_node_in_group("story_director")
	var player = story._player
	var c: Vector3 = story._room_center(3, "room_1")
	player.global_position = c
	player.set_physics_process(false)
	var cut := OfficeWorkCutscene.new()
	root.add_child(cut)
	cut.set("_player", player)
	var props := Node3D.new()
	player.camera.add_child(props)
	var lap: Node3D = cut._build_open_macbook(props)
	for n in current_scene.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	lap.position = Vector3(0.0, -0.16, -0.38)
	lap.rotation_degrees = Vector3(28.0, -8.0, 0.0)
	(lap.get_node("Lid") as Node3D).rotation.x = deg_to_rad(-110.0)
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png(out + "/laptop_open.png")
	(lap.get_node("Lid") as Node3D).rotation.x = deg_to_rad(-25.0)
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(out + "/laptop_half.png")
	print("saved")
	quit()
