extends SceneTree

var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _run() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.05, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.4, 0.55)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.light_color = Color(0.6, 0.7, 1.0)
	sun.light_energy = 0.5
	w.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(800, 800)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.25, 0.26)
	g.material_override = gm
	w.add_child(g)
	var t0 := Time.get_ticks_msec()
	OsmCity.build(w, 0.0)
	print("build ms ", Time.get_ticks_msec() - t0)
	var house := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(26, 20, 46.8)
	house.mesh = bm
	house.position = Vector3(13, 10, 23.4)
	w.add_child(house)
	var cam := Camera3D.new()
	cam.fov = 70
	w.add_child(cam)
	var views := {
		"top": [Vector3(30, 260, 60), Vector3(30, 0, 30)],
		"stop": [Vector3(83, 1.7, 40), Vector3(60, 3, 50)],
		"walk": [Vector3(45, 1.7, 50), Vector3(13, 4, 48)],
		"square": [Vector3(20, 1.7, 90), Vector3(20, 8, 40)],
		"yard": [Vector3(4.5, 1.0, -1.0), Vector3(-5, 10, -30)],
	}
	for k in views:
		cam.position = views[k][0]
		cam.look_at(views[k][1])
		for i in 8:
			await process_frame
		RenderingServer.force_draw()
		await process_frame
		root.get_texture().get_image().save_png(out + "/osm_" + k + ".png")
		print("saved ", k)
	quit()
