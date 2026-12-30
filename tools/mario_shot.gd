extends SceneTree

## Screenshots of Mario: his party office, on the roof deck, up the turret,
## hanging off the railing, and the phone viewfinder.
##   godot --path . --script tools/mario_shot.gd -- <out_dir>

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
	var mq = story._mario
	var m: Node3D = mq.npc
	for n in current_scene.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	story._torch_cd = 999.0
	player.flashlight.visible = false
	# Office
	player.global_position = m.global_position + Vector3(0.6, 0.05, -3.4)
	player.look_toward(m.global_position + Vector3(0, 1.2, 0), 0.01)
	await _shot(out, "mario_office")
	# Deck
	var d: Vector3 = mq._deck
	player.global_position = d + mq.PHOTO_SPOT
	m.global_position = d + mq.MARIO_DECK
	m.call("set_idle_mode", "pose")
	m.call("face_toward", player.global_position)
	player.look_toward(m.global_position + Vector3(0, 1.3, 0), 0.01)
	await _shot(out, "mario_deck")
	var layer := CanvasLayer.new()
	layer.layer = 65
	story.add_child(layer)
	layer.add_child(mq._viewfinder())
	(layer.get_child(0).get_node("Count") as Label).text = "2"
	await _shot(out, "mario_phone")
	layer.queue_free()
	# Up the turret
	m.global_position = d + mq.CLIMB_TOP
	m.call("face_toward", player.global_position)
	player.look_toward(m.global_position + Vector3(0, 1.0, 0), 0.01)
	await _shot(out, "mario_tower")
	# Hanging: run the real slip.
	player.global_position = d + Vector3(-1.1, 0.05, -0.4)
	await mq._slip()
	await _shot(out, "mario_hang")
	var cam := Camera3D.new()
	player.get_viewport().add_child(cam)
	cam.global_position = d + Vector3(-5.5, 0.5, 4.5)
	cam.look_at(d + Vector3(-1.8, -0.6, 0.2), Vector3.UP)
	cam.fov = 55.0
	cam.current = true
	await _shot(out, "mario_hang_ext")
	print("ok")
	quit()
