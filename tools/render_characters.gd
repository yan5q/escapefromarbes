extends SceneTree

## Dev preview of the NPC looks (not part of the game).
## godot --path . --script tools/render_characters.gd -- <out_dir> [full|close] [yaw]

const CHARS := [
	["petr", "res://assets/characters/models/casual.glb", 1.9],
	["patrik", "res://assets/characters/models/suit.glb", 1.55],
	["mr_t", "res://assets/characters/models/suit.glb", 1.8],
	["mario", "res://assets/characters/models/casual.glb", 1.84],
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var close: bool = args.size() > 1 and args[1] == "close"
	var yaw: float = float(args[2]) if args.size() > 2 else 0.0
	var vps: Array[SubViewport] = []
	for i in CHARS.size():
		var c: Array = CHARS[i]
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 400) if close else Vector2i(300, 620)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.own_world_3d = true
		root.add_child(vp)
		_stage(vp)
		var cam := Camera3D.new()
		vp.add_child(cam)
		var h: float = c[2]
		if close:
			cam.fov = 24
			cam.look_at_from_position(Vector3(0, h * 0.92, 1.5), Vector3(0, h * 0.89, 0))
		else:
			cam.fov = 40
			cam.look_at_from_position(Vector3(0, 1.0, 3.6), Vector3(0, 0.95, 0))
		var npc := NpcSilhouette.new()
		vp.add_child(npc)
		npc.setup(c[0], c[1], c[2], c[0])
		npc.rotation_degrees.y = yaw
		if args.size() > 3 and args[3] == "poses":
			npc.set_idle_mode(["sit", "sleep", "stalk", "sit"][i])
		if args.size() > 3 and args[3] == "acts":
			# walk / wave / talk gesture side by side.
			match i:
				0:
					npc.play_locomotion(1.5)
				1:
					npc.react("greet")
				2:
					npc.react("talk")
		vps.append(vp)
	for i in 30:
		await process_frame
	var first := vps[0].get_texture().get_image()
	var out := Image.create(first.get_width() * vps.size(), first.get_height(), false, first.get_format())
	for i in vps.size():
		var img := vps[i].get_texture().get_image()
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i * first.get_width(), 0))
	var path := out_dir.path_join("characters_%s_%d.png" % ["close" if close else "full", int(yaw)])
	out.save_png(path)
	print("saved ", path)
	quit()


func _stage(vp: SubViewport) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.45, 0.5)
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
