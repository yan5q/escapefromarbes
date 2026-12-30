extends SceneTree

## Screenshots of the podkroví: corridor, the půda inside, the roof deck view,
## and the roof from the square.
##   godot --path . --script tools/attic_shot.gd -- <out_dir>

func _initialize() -> void:
	_run.call_deferred()


func _shot(out: String, name: String) -> void:
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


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
	story._torch_cd = 999.0
	player.flashlight.visible = true
	var fy := 4 * 4.8
	player.global_position = Vector3(13.6, fy + 0.1, 33.6)
	player.look_toward(Vector3(13.6, fy + 1.5, 40.0), 0.01, 0.0)
	await _shot(out, "attic_corridor")
	player.global_position = Vector3(16.4, fy + 0.1, 46.0)
	player.look_toward(Vector3(12.0, fy + 6.5, 39.0), 0.01, 0.75)
	await _shot(out, "attic_inside")
	player.global_position = Vector3(16.6, fy + 0.1, 38.0)
	player.look_toward(Vector3(11.0, fy + 3.0, 44.0), 0.01, 0.0)
	await _shot(out, "attic_inside2")
	var ladder = current_scene.find_child("RoofLadder", true, false)
	print("ladder=", ladder)
	if ladder:
		ladder.interact(player)
		await create_timer(5.5).timeout
		print("player after climb=", player.global_position)
		player.look_toward(Vector3(13.6, fy + 4.0, 90.0), 0.01, -0.25)
		await _shot(out, "attic_deck")
	var cam := Camera3D.new()
	player.get_viewport().add_child(cam)
	cam.global_position = Vector3(24.0, 7.0, 82.0)
	cam.look_at(Vector3(13.0, 21.0, 42.0), Vector3.UP)
	cam.fov = 55.0
	cam.current = true
	await _shot(out, "attic_roof_ext")
	cam.global_position = Vector3(20.0, 27.0, 60.0)
	cam.look_at(Vector3(13.6, 25.0, 42.0), Vector3.UP)
	await _shot(out, "attic_roof_close")
	cam.global_position = Vector3(-6.0, 36.0, 56.0)
	cam.look_at(Vector3(11.0, 25.5, 40.0), Vector3.UP)
	await _shot(out, "attic_walkways")
	# On the west walkway, looking back at the pavilion and its ladder.
	cam.current = false
	player.global_position = Vector3(4.8, 25.3, 45.0)
	player.look_toward(Vector3(11.0, 27.0, 40.7), 0.01)
	await _shot(out, "attic_walk_fp")
	print("ok")
	quit()
