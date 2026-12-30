extends SceneTree

## Screenshots of the basement figure and clock-room slam (chapter-2 scares).
##   godot --path . --script tools/scare_shot.gd -- <out_dir>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 150:
		await process_frame
	var story = get_first_node_in_group("story_director")
	var player = story._player
	for n in current_scene.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	story.chapter = 2
	story._torch_cd = 999.0
	var fy: float = story._floor_y_at(-1)
	player.global_position = Vector3(22.2, fy + 0.1, 29.0)
	player.look_toward(Vector3(22.2, fy + 1.4, 5.0), 0.01, 0.0)
	if not player.is_flashlight_on():
		player.flashlight.visible = true
	for i in 30:
		await process_frame
	print("ghost scared=", story._scared)
	root.get_texture().get_image().save_png(out + "/dark.png")
	await create_timer(2.3).timeout
	var g = story._cellar_ghost
	print("lights in ghost:", g.find_children("*", "Light3D", true, false) if g else [], " cam=", player.get_viewport().get_camera_3d().global_position, " fwd=", -player.get_viewport().get_camera_3d().global_transform.basis.z)
	print("torch=", player.flashlight.visible, " energy=", player.flashlight.light_energy, " player=", player.global_position, " ghost=", g.global_position if g else null)
	if g:
		print("ghost visible=", g.is_visible_in_tree(), " scale=", g.scale)
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			print("  ", mi.name, " vis=", mi.is_visible_in_tree(), " aabb=", mi.get_aabb(), " gpos=", mi.global_position, " gs=", mi.global_transform.basis.get_scale())
	root.get_texture().get_image().save_png(out + "/figure.png")
	for k in 3:
		await create_timer(0.25).timeout
		root.get_texture().get_image().save_png(out + "/figure%d.png" % k)
	await create_timer(4.0).timeout
	player.global_position = Vector3(22.5, fy + 0.1, 5.5)
	player.look_toward(Vector3(22.5, fy + 1.2, 9.0), 0.01, 0.0)
	await create_timer(1.2).timeout
	print("slam scared=", story._scared)
	root.get_texture().get_image().save_png(out + "/slam.png")
	quit()
