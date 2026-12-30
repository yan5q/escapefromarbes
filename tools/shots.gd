extends SceneTree

## Dev tool: boots Main.tscn, turns every light on, takes screenshots from
## fixed viewpoints.  godot --path . --script tools/shots.gd -- <out_dir> [names,...] [flash]

const VIEWS := {
	# name: [player feet pos, look-at point]
	"entrance": [Vector3(13.6, -1.6, 45.5), Vector3(13.6, 0.5, 36.0)],
	"corridor": [Vector3(1.2, 9.6, 34.8), Vector3(26.0, 10.6, 34.8)],
	"hall_end": [Vector3(19.5, 9.6, 34.6), Vector3(26.0, 10.9, 34.7)],
	"hall_door": [Vector3(9.5, 9.6, 34.0), Vector3(6.5, 10.6, 37.0)],
	"hall_w": [Vector3(4.0, 14.4, 34.8), Vector3(26.0, 15.4, 34.8)],
	"petr": [Vector3(21.6, 9.6, 46.2), Vector3(24.5, 10.3, 39.0)],
	"patrik": [Vector3(17.0, 9.6, 6.8), Vector3(22.0, 9.8, 2.5)],
	"office": [Vector3(18.4, 14.4, 32.0), Vector3(18.4, 15.6, 24.5)],
	"courtyard": [Vector3(7.5, 0.3, 20.5), Vector3(20.0, 2.0, 20.0)],
	"street": [Vector3(2.0, -1.6, 53.0), Vector3(16.0, 2.0, 44.0)],
	"stairs": [Vector3(13.0, 9.6, 34.5), Vector3(13.6, 11.0, 26.0)],
	"petr_close": [Vector3(23.2, 9.6, 43.2), Vector3(25.2, 10.1, 41.2)],
	"patrik_close": [Vector3(20.6, 9.6, 6.4), Vector3(19.5, 9.6, 4.0)],
	"yard_w": [Vector3(12.0, 0.7, 21.0), Vector3(-20.0, 3.0, 10.0)],
	"yard_nw": [Vector3(5.0, 0.7, 12.0), Vector3(-15.0, 3.0, -12.0)],
	"end0": [Vector3(17.5, 1.6, 35.0), Vector3(24.5, 1.4, 29.5)],
	"end0b": [Vector3(21.6, 1.6, 20.0), Vector3(21.6, 1.4, 33.0)],
	"end2": [Vector3(17.5, 11.2, 35.0), Vector3(24.5, 11.0, 29.5)],
	"vert0": [Vector3(22.2, 1.6, 31.5), Vector3(22.2, 1.4, 12.0)],
	"hall0": [Vector3(23.4, 1.6, 19.5), Vector3(19.0, 1.4, 9.0)],
	"vert2": [Vector3(22.2, 11.2, 31.5), Vector3(22.2, 11.0, 12.0)],
	"school": [Vector3(4.0, 0.7, -1.0), Vector3(-20.0, 4.0, -25.0)],
	"yard_out": [Vector3(4.5, -0.95, 2.0), Vector3(-6.0, 4.0, -14.0)],
	"yard_up": [Vector3(13.0, -0.95, 20.5), Vector3(13.0, 14.0, 5.0)],
	"front": [Vector3(13.0, -1.0, 62.0), Vector3(13.0, 8.0, 40.0)],
	"yard_e": [Vector3(9.0, -0.95, 21.0), Vector3(20.8, 0.5, 21.0)],
	"yard_e2": [Vector3(14.0, -0.95, 18.2), Vector3(20.8, 0.3, 22.0)],
	"vert_in": [Vector3(22.6, 0.0, 30.5), Vector3(21.0, 1.2, 21.0)],
	"cellar_top": [Vector3(12.2, 0.0, 24.4), Vector3(12.2, -2.6, 30.5)],
	"mclock": [Vector3(21.0, -3.6, 2.8), Vector3(21.0, -2.1, 0.4)],
	"office_clock": [Vector3(19.2, 14.4, 27.2), Vector3(16.2, 16.6, 27.2)],
	"yard_door": [Vector3(13.6, -0.95, 19.0), Vector3(13.6, 0.6, 25.0)],
	"stair_ground": [Vector3(15.2, 0.0, 31.6), Vector3(12.5, 0.3, 24.5)],
	"cellar_yard": [Vector3(14.6, 0.0, 31.6), Vector3(14.0, 0.9, 23.0)],
	"cellar_foot": [Vector3(12.2, -3.6, 32.0), Vector3(12.2, -1.2, 25.0)],
	"cellar_well": [Vector3(12.0, -3.6, 31.8), Vector3(13.0, -2.6, 24.5)],
	"cellar_junk": [Vector3(9.0, -3.6, 34.8), Vector3(16.0, -3.4, 34.8)],
	"cellar_room": [Vector3(15.0, -3.6, 33.6), Vector3(15.0, -3.0, 28.0)],
	"cellar_corr": [Vector3(3.0, -3.6, 34.8), Vector3(24.0, -3.2, 34.8)],
	"cellar_west": [Vector3(23.2, -3.6, 9.0), Vector3(23.2, -3.3, 20.0)],
	"vert_up": [Vector3(22.2, 0.0, 27.0), Vector3(22.25, 9.0, 27.3)],
	"hall_up": [Vector3(23.4, 0.0, 14.0), Vector3(23.45, 9.0, 14.3)],
	"steps": [Vector3(18.5, -2.77, 52.0), Vector3(13.6, -2.0, 46.8)],
	"steps_side": [Vector3(5.0, -2.77, 49.5), Vector3(14.0, -2.2, 47.5)],
	"front_l": [Vector3(45.0, -1.0, 52.0), Vector3(10.0, 5.0, 46.0)],
	"grate2": [Vector3(13.0, 1.2, 31.6), Vector3(13.4, 1.0, 33.0)],
	"steps3": [Vector3(13.0, -0.2, 21.8), Vector3(13.4, -0.9, 23.6)],
	"grate1": [Vector3(13.6, 1.2, 29.0), Vector3(13.6, 1.4, 33.5)],
	"steps1": [Vector3(13.6, -0.6, 20.5), Vector3(13.6, -0.6, 23.9)],
	"steps2": [Vector3(17.5, -0.4, 21.5), Vector3(20.8, -0.6, 18.5)],
	"gap1": [Vector3(10.0, -0.95, 21.0), Vector3(6.0, 1.5, 17.6)],
	"gap2": [Vector3(8.0, -0.95, 21.5), Vector3(7.0, 3.0, 15.0)],
	"st1": [Vector3(15.6, 1.2, 28.5), Vector3(12.0, 0.0, 23.95)],
	"st2": [Vector3(11.6, 1.2, 28.5), Vector3(15.0, 0.0, 23.95)],
	"in_e": [Vector3(21.6, 0.6, 20.5), Vector3(19.0, 0.4, 18.9)],
	"in_s": [Vector3(13.6, 0.6, 26.5), Vector3(13.6, 0.4, 22.0)],
	"in_n": [Vector3(17.1, 0.6, 14.5), Vector3(17.1, 0.4, 19.0)],
	"in_e2": [Vector3(21.6, 0.6, 16.0), Vector3(20.6, 0.8, 22.0)],
	"ne1": [Vector3(17.5, -0.95, 20.5), Vector3(20.0, 0.3, 17.0)],
	"ne2": [Vector3(19.8, -0.95, 21.5), Vector3(20.8, 0.3, 17.5)],
	"se1": [Vector3(17.0, -0.95, 20.0), Vector3(20.8, 0.0, 23.9)],
	"sw7": [Vector3(10.0, -0.95, 20.0), Vector3(6.4, 0.0, 23.9)],
	"sw1": [Vector3(8.0, -0.95, 22.5), Vector3(18.0, 1.5, 18.0)],
	"sw2": [Vector3(19.5, -0.95, 22.5), Vector3(8.0, 1.5, 18.0)],
	"sw3": [Vector3(19.5, -0.95, 18.0), Vector3(8.0, 1.5, 23.0)],
	"sw4": [Vector3(8.0, -0.95, 18.0), Vector3(19.5, 1.5, 23.5)],
	"sw5": [Vector3(4.5, -0.95, 12.0), Vector3(4.5, 1.5, 22.0)],
	"sw6": [Vector3(4.5, -0.95, 4.0), Vector3(4.5, 1.5, -3.0)],
	"cyd_s": [Vector3(13.5, -0.95, 21.6), Vector3(13.5, 0.4, 24.0)],
	"cyd_e": [Vector3(18.0, -0.95, 19.2), Vector3(21.0, 0.4, 18.9)],
	"cyd_n": [Vector3(13.5, -0.95, 19.4), Vector3(13.5, 0.4, 16.8)],
	"cyd_in": [Vector3(13.6, 0.0, 25.6), Vector3(13.6, 0.4, 21.0)],
	"cy_n": [Vector3(13.5, -0.95, 21.5), Vector3(13.5, 0.6, 16.5)],
	"cy_e": [Vector3(15.0, -0.95, 20.5), Vector3(21.0, 0.6, 19.0)],
	"cy_s": [Vector3(13.5, -0.95, 19.0), Vector3(13.5, 0.6, 24.5)],
	"cy_w": [Vector3(14.0, -0.95, 20.5), Vector3(6.0, 0.6, 20.5)],
	"thinkhome": [Vector3(15.3, 0.0, 16.4), Vector3(10.0, 0.6, 9.5)],
	"room_5": [Vector3(16.72, 9.6, 0.6), Vector3(25.5, 10.0, 7.04)],
	"room_2": [Vector3(16.72, 9.6, 14.46), Vector3(20.3, 10.0, 16.53)],
	"kitchen": [Vector3(5.6, 9.6, 23.3), Vector3(0.8, 10.0, 19.3)],
	"shower": [Vector3(0.6, 9.6, 24.52), Vector3(3.14, 10.0, 28.1)],
	"wc3": [Vector3(0.6, 9.6, 29.2), Vector3(3.14, 10.0, 32.13)],
	"room_10": [Vector3(6.97, 9.6, 24.52), Vector3(10.55, 10.0, 32.13)],
	"wc1": [Vector3(24.0, 9.6, 23.87), Vector3(25.5, 10.0, 26.54)],
	"room_8": [Vector3(6.06, 9.6, 37.52), Vector3(10.55, 10.0, 46.3)],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var names: Array = VIEWS.keys()
	if args.size() > 1 and args[1] != "all":
		names = Array(args[1].split(","))
	var flash: bool = args.size() > 2 and args[2].contains("flash")
	var game_lights: bool = args.size() > 2 and args[2].contains("gamelights")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var perf: String = args[3] if args.size() > 3 else ""
	if perf.contains("ch2"):
		# Chapter 2 world with a fixed seed (side-quest props in known places).
		root.get_node("SaveGame").set("pending", {"chapter": 2, "phase": 17, "seed": 4242,
			"label": "", "inventory": ["keys", "", "", ""], "selected": 0, "flags": {}, "quests": {}})
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 90:
		await process_frame
	var main := current_scene
	for n in main.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	if not game_lights:
		_lights_on(main)
	_perf_toggle(main, perf)
	if perf.contains("census"):
		for i in 10:
			await process_frame
		var acc := {}
		_census(main, acc)
		var keys := acc.keys()
		keys.sort_custom(func(x, y): return acc[x] > acc[y])
		for k in keys.slice(0, 30):
			print("census ", acc[k], " ", k)
	var player := main.get_node("SubViewportContainer/GameViewport/World/Player") as Node3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var head := player.get_node("Head") as Node3D
	var fl := player.get_node("Head/Camera3D/Flashlight") as Node3D
	fl.visible = flash
	for name in names:
		var feet: Vector3
		var target: Vector3
		if str(name).begins_with("@"):
			# "@Node" or "@Node:dist": stand in front of a level node, look at it.
			var parts := str(name).substr(1).split(":")
			var n := main.find_child(parts[0], true, false) as Node3D
			if n == null:
				print("no node ", parts[0])
				continue
			var dist := float(parts[1]) if parts.size() > 1 else 2.2
			var fwd := n.global_basis.z.normalized()
			target = n.global_position
			feet = target + fwd * dist
			var fy := float(floori((target.y + 0.5) / 4.8)) * 4.8 if target.y > -1.0 else -3.6
			feet.y = fy
			name = parts[0]
		else:
			var v: Array = VIEWS[name]
			feet = v[0]
			target = v[1]
		player.global_position = feet
		var eye := feet + Vector3(0, 1.56, 0)
		var to := target - eye
		player.rotation.y = atan2(-to.x, -to.z)
		head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		for i in 120:
			await process_frame
		RenderingServer.force_draw()
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := out_dir.path_join("shot_%s.png" % name)
		img.save_png(path)
		var vp_rid := (main.get_node("SubViewportContainer/GameViewport") as SubViewport).get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp_rid, true)
		var gpu := 0.0
		var cpu := 0.0
		for k in 30:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu()
		print("perf ", path.get_file(), " gpu_ms=", snappedf(gpu / 30.0, 0.01), " cpu_ms=", snappedf(cpu / 30.0, 0.01))
		print("saved ", path, " fps=", Engine.get_frames_per_second(),
			" draws=", RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" shadow_draws=", RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" objs=", RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			" prims=", RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	quit()


func _census(n: Node, acc: Dictionary) -> void:
	if n is GeometryInstance3D and (n as Node3D).is_visible_in_tree() and not (n is MeshInstance3D and (n as MeshInstance3D).mesh == null):
		var why := "plain"
		var p := n.get_parent()
		while p != null and p.name != "Level":
			if p.get_script() != null:
				why = "script:" + String(p.get_script().resource_path.get_file())
				break
			p = p.get_parent()
		var mi := n as MeshInstance3D
		var extra := ""
		if mi and why == "plain" and n.name != "Batched":
			var m: Material = mi.material_override if mi.material_override else (mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null)
			extra = "%s surf=%d mat=%s shared=%s parent=%s" % [mi.mesh.get_class() if mi.mesh else "-", mi.mesh.get_surface_count() if mi.mesh else 0, m.get_class() if m else "none",
				str(m.get_reference_count() > 2) if m else "-", String(n.get_parent().name).rstrip("0123456789@")]
		var k := "%s %s %s %s" % [n.get_class(), why, n.name.rstrip("0123456789@"), extra]
		acc[k] = int(acc.get(k, 0)) + 1
	for c in n.get_children():
		_census(c, acc)


func _perf_toggle(main: Node, what: String) -> void:
	## Profiling: disable one feature at a time (comma list).
	var vp := main.get_node("SubViewportContainer/GameViewport") as SubViewport
	var env: Environment = null
	var we := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we:
		env = we.environment
	for w in what.split(","):
		match w:
			"nofog":
				env.volumetric_fog_enabled = false
			"nossil":
				env.ssil_enabled = false
			"nossao":
				env.ssao_enabled = false
			"nossr":
				env.ssr_enabled = false
			"noglow":
				env.glow_enabled = false
			"nomsaa":
				vp.msaa_3d = Viewport.MSAA_DISABLED
			"nosnow":
				var sd := main.find_child("SetDressing", true, false)
				if sd:
					for c in sd.get_children():
						if c is GPUParticles3D or c is GPUParticlesCollisionHeightField3D:
							c.queue_free()
			"nofield":
				var sd2 := main.find_child("SetDressing", true, false)
				if sd2:
					for c in sd2.get_children():
						if c is GPUParticlesCollisionHeightField3D:
							c.queue_free()
			"nodress":
				for dn in main.find_children("Dressing", "", true, false):
					(dn as Node3D).visible = false
			"nodecal":
				for dn in main.find_children("*", "Decal", true, false):
					(dn as Node3D).visible = false
			"nomoon":
				for l in main.find_children("*", "DirectionalLight3D", true, false):
					(l as DirectionalLight3D).shadow_enabled = false
			"noshadow":
				_no_shadows(main)
			"bright":
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.ambient_light_color = Color(1, 1, 1)
				env.ambient_light_energy = 1.2
				env.volumetric_fog_enabled = false
				env.background_mode = Environment.BG_COLOR
				env.background_color = Color(1, 0, 1)


func _no_shadows(n: Node) -> void:
	if n is OmniLight3D or n is SpotLight3D:
		(n as Light3D).shadow_enabled = false
	for c in n.get_children():
		_no_shadows(c)


func _lights_on(n: Node) -> void:
	if n is LightSwitch and n.has_method("_set_powered"):
		n.call("_set_powered", true, false)
	for c in n.get_children():
		_lights_on(c)
