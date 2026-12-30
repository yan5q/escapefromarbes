extends SceneTree

## Dev test: walk the player (real physics + input) through the routes that
## must stay open: courtyard ↔ stairwell, ground floor ↔ cellar.
##   godot --headless --path . --script tools/walk_test.gd

var _fails := 0
var _player: CharacterBody3D


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _walk(from: Vector3, dir: Vector3, seconds: float) -> Vector3:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-dir.x, -dir.z)
	if _player.has_method("_cache_spawn"):
		_player.call("_cache_spawn")
	for i in 5:
		await physics_frame
	Input.action_press("move_forward")
	var t := 0.0
	while t < seconds:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
	Input.action_release("move_forward")
	for i in 10:
		await physics_frame
	return _player.global_position


## Walk forward and keep jumping.
func _jump_walk(from: Vector3, dir: Vector3, seconds: float) -> Vector3:
	var done := false
	var hop := func() -> void:
		while not done:
			Input.action_press("jump")
			await physics_frame
			Input.action_release("jump")
			for i in 8:
				await physics_frame
	hop.call()
	var p := await _walk(from, dir, seconds)
	done = true
	return p


func _run() -> void:
	for i in 3:
		await process_frame
	root.get_node("GameSession").set("free_roam", true)
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 150:
		await process_frame
	_player = current_scene.find_child("Player", true, false) as CharacterBody3D
	if _player.has_method("set_story_locked"):
		_player.call("set_story_locked", false)
	for d in current_scene.find_children("*", "Door", true, false):
		if d.has_method("force_open"):
			d.call("force_open")
	for i in 60:
		await process_frame

	var p := await _walk(Vector3(13.6, -0.9, 21.0), Vector3(0, 0, 1), 3.5)
	print("courtyard -> stairwell: ", p)
	_check(p.z > 25.0 and p.y > -0.3, "courtyard door into the stairwell")

	p = await _walk(Vector3(13.6, 0.1, 30.5), Vector3(0, 0, -1), 4.0)
	print("stairwell -> courtyard: ", p)
	_check(p.z < 23.5 and p.y < -0.2, "stairwell out to the courtyard")

	p = await _walk(Vector3(12.2, 0.1, 24.6), Vector3(0, 0, 1), 5.0)
	print("down the cellar flight: ", p)
	_check(p.y < -3.4 and p.z > 30.0, "down into the cellar")

	p = await _walk(Vector3(12.2, -3.5, 31.9), Vector3(0, 0, -1), 5.0)
	print("up the cellar flight: ", p)
	_check(p.y > -0.2 and p.z < 26.0, "back up from the cellar")

	p = await _walk(Vector3(12.3, -3.5, 31.9), Vector3(0, 0, 1), 2.0)
	print("cellar door south: ", p)
	_check(p.z > 33.0 and p.y < -3.4, "through the cellar stair door into the corridor")

	# The garden beside the annex is scenery: its fence holds, jumping too.
	for to in [Vector3(-0.15, 0, -1), Vector3(-1, 0, -0.6)]:
		p = await _walk(Vector3(8.0, -0.9, 20.5), to, 3.0)
		print("courtyard -> garden: ", p)
		_check(p.z > 17.0 and p.x > 6.3 and p.y > -1.2, "the garden fence holds")
		p = await _jump_walk(Vector3(8.0, -0.9, 20.5), to, 3.0)
		print("courtyard -> jump the garden fence: ", p)
		_check(p.z > 17.0 and p.x > 6.3 and p.y > -1.2, "the garden fence can't be jumped")

	# Nothing from outside hangs in the cellar corridors, and there is somewhere to eat.
	for g in root.find_children("Vnitroblok", "MeshInstance3D", true, false):
		var inside := 0
		for v: Vector3 in g.mesh.get_faces():
			if v.y < -1.1 and v.x > 16.5 and v.x < 25.5 and v.z > 0.5 and v.z < 46.0:
				inside += 1
		_check(inside == 0, "the yard's edge stays out of the cellar")
	for f in ["Floor_1", "Floor_2", "Floor_3"]:
		var lit := root.find_children("KitchenLight", "OmniLight3D", true, false).filter(func(l): return str(l.get_path()).contains(f))
		_check(lit.size() == 1, "%s has a kitchen" % f)

	var pl = get_first_node_in_group("player")
	_check(InputMap.has_action("sprint") and pl.sprint_speed > pl.walk_speed and pl.sprint_speed < 5.2, "sprint: faster than walking, slower than it was")
	print("DONE fails=%d" % _fails)
	quit()
