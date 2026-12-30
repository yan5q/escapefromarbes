extends SceneTree

## Renders the main-menu slideshow stills from the live level.
##   godot --path . --script tools/menu_shots.gd -- <out_dir> [only_index]
## Writes slide_1.png … slide_5.png (raw frames; the menu shader stylizes them).

var story
var player
var cam: Camera3D
var out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var only := int(args[1]) if args.size() > 1 else 0
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 150:
		await process_frame
	story = get_first_node_in_group("story_director")
	player = story._player
	for n in current_scene.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	story.set_process(false)
	player.set_physics_process(false)
	player.set_process(false)
	cam = player.get_viewport().get_camera_3d()
	var shots := [_vacuum, _mr_t, _clock, _cellar_figure, _yard]
	for i in shots.size():
		if only == 0 or only == i + 1:
			await shots[i].call()
			await _settle(40)
			root.get_texture().get_image().save_png("%s/slide_%d.png" % [out, i + 1])
			print("slide ", i + 1)
			_cleanup()
	quit()


var _temp: Array[Node] = []


func _cleanup() -> void:
	for n in _temp:
		if is_instance_valid(n):
			n.queue_free()
	_temp.clear()


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _place(eye: Vector3, target: Vector3, torch: bool) -> void:
	player.global_position = eye - Vector3(0, 1.6, 0)
	await _settle(2)
	var off: Vector3 = cam.global_position - player.global_position
	player.global_position = eye - off
	player.look_toward(target, 0.01, 0.0)
	await _settle(4)
	cam.look_at(target)
	player.flashlight.visible = torch


func _light(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = true
	story._level.add_child(l)
	l.global_position = pos
	_temp.append(l)


func _silhouette(n: Node3D, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m
	for l in n.find_children("*", "Label3D", true, false):
		(l as Node3D).visible = false


# 1. The yellow vacuum alone in an empty 2nd-floor corridor.
func _vacuum() -> void:
	var y: float = 2.0 * story.FLOOR_H
	var v := ItemModels.build("vacuum", "world", false)
	v.scale = Vector3.ONE * 3.0
	story._level.add_child(v)
	v.global_position = Vector3(15.0, y + 0.22, 34.9)
	v.rotation.y = 2.3
	_temp.append(v)
	_light(Vector3(15.6, y + 2.2, 34.6), Color(1.0, 0.85, 0.6), 0.9, 4.0)
	await _place(Vector3(12.4, y + 1.25, 34.2), Vector3(15.0, y + 0.45, 34.9), false)


# 2. Mr. T as a silhouette in the open street doors, the square behind him.
func _mr_t() -> void:
	story._spawn_mr_t_at_entrance()
	var t: Node3D = story._mr_t
	_temp.append(t)
	await _settle(5)
	_silhouette(t, Color(0.12, 0.12, 0.13))
	var door = story._find_entrance_door()
	if door:
		door.force_open()
	var p: Vector3 = t.global_position
	# Arbesovo náměstí behind him: a cold street lamp outside rims him.
	_light(p + Vector3(1.2, 3.2, 4.5), Color(0.75, 0.82, 1.0), 4.0, 9.0)
	# Rim lights just behind his shoulders so the outline reads against the night.
	_light(p + Vector3(0.9, 1.7, 0.9), Color(0.7, 0.8, 1.0), 5.0, 3.0)
	_light(p + Vector3(-0.9, 1.5, 0.9), Color(1.0, 0.8, 0.55), 3.0, 3.0)

	var c: Vector3 = story._room_center(0, "entrance")
	if t.has_method("face_toward"):
		t.face_toward(Vector3(c.x, p.y, c.z - 6.0))
	await _place(Vector3(p.x + 0.25, p.y + 0.75, p.z - 2.9), p + Vector3(0, 1.55, 0), false)


# 3. The master clock in the basement, stuck at 4:47, under the flashlight.
func _clock() -> void:
	var mc: Node3D = story._master_clock
	var b: Vector3 = mc.global_position
	await _place(b + Vector3(0.7, 1.5, 2.7), b + Vector3(0, 1.35, 0), true)


# 4. The basement corridor, a figure at the end of the beam.
func _cellar_figure() -> void:
	var fy: float = story._floor_y_at(-1)
	var g: Node3D = story.NPC_SCRIPT.new()
	story._level.add_child(g)
	g.global_position = Vector3(22.2, fy, 22.8)
	g.call("setup", "figure", story.NPC_MR_T, 1.85, "")
	g.call("set_interactable", false)
	g.call("set_idle_mode", "stalk")
	_temp.append(g)
	await _settle(5)
	_silhouette(g, Color(0.2, 0.19, 0.19))
	g.call("face_toward", Vector3(22.2, fy, 30.0))
	await _place(Vector3(22.0, fy + 1.55, 27.6), Vector3(22.2, fy + 1.2, 22.8), true)


# 5. The courtyard at night, looking up at the lit back of the building.
func _yard() -> void:
	var c: Vector3 = story._room_center(0, "courtyard")
	var y: float = c.y
	print("courtyard ", c)
	# A bare bulb over the back door and a cigarette ember's worth of warmth.
	_light(Vector3(c.x - 5.0, y + 2.8, c.z - 2.6), Color(1.0, 0.78, 0.5), 1.6, 7.0)
	await _place(Vector3(c.x + 5.5, y + 1.6, c.z + 2.4), Vector3(c.x - 3.0, y + 6.5, c.z - 3.4), false)
