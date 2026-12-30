extends SceneTree

## Dev test: the view moves smoothly. Even steps between drawn frames, no snap
## when you stop, no standing up into a ceiling.
##   godot --headless --path . --script tools/movement_test.gd

## Runs after everything else in the frame: what will really be drawn.
class Probe extends Node:
	signal drawn(dt: float)
	func _process(delta: float) -> void:
		drawn.emit(delta)

var _fails := 0
var _probe := Probe.new()


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	root.add_child(b)
	b.global_position = at
	return b


## Biggest and total camera movement over `sec`, frame by frame.
func _watch(p: PlayerController, sec: float) -> Dictionary:
	var last := p.camera.global_position
	var out := {"jump_y": 0.0, "fast": 0.0, "still": 0, "frames": 0}
	var t := 0.0
	while t < sec:
		var dt: float = await _probe.drawn
		t += dt
		var now := p.camera.global_position
		out["jump_y"] = maxf(out["jump_y"], absf(now.y - last.y))
		out["fast"] = maxf(out["fast"], Vector2(now.x - last.x, now.z - last.z).length() / dt)
		out["still"] += 1 if now.is_equal_approx(last) else 0
		out["frames"] += 1
		last = now
	return out


func _run() -> void:
	Engine.max_fps = 144
	_probe.process_priority = 1000
	root.add_child(_probe)
	await process_frame
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_box(Vector3(0, 0.1, -9), Vector3(6, 0.2, 6))        # a 20 cm ledge
	var p := (load("res://scenes/Player.tscn") as PackedScene).instantiate() as PlayerController
	root.add_child(p)
	p.global_position = Vector3(0, 0.02, 0)
	await create_timer(0.5).timeout

	Input.action_press("move_forward")
	await create_timer(0.4).timeout
	var w := await _watch(p, 1.0)
	_check(w["still"] <= w["frames"] / 20, "the view moves on every drawn frame (%d of %d stood still)" % [w["still"], w["frames"]])
	_check(w["fast"] < p.walk_speed * 1.6, "walking is even (%.1f m/s at most)" % w["fast"])
	Input.action_release("move_forward")
	w = await _watch(p, 0.6)
	_check(w["jump_y"] < 0.008, "stopping doesn't snap the head (%.4f m)" % w["jump_y"])

	Input.action_press("move_forward")
	Input.action_press("sprint")
	w = await _watch(p, 2.2)
	_check(p.global_position.y > 0.15, "sprinted up the ledge (y %.2f)" % p.global_position.y)
	_check(w["jump_y"] < 0.05, "the ledge is a glide, not a jump (%.3f m)" % w["jump_y"])
	Input.action_release("move_forward")
	Input.action_release("sprint")

	Input.action_press("crouch")
	await create_timer(0.6).timeout
	var roof := _box(p.global_position + Vector3(0, 1.35, 0), Vector3(3, 0.2, 3))
	await create_timer(0.1).timeout
	Input.action_release("crouch")
	await create_timer(0.6).timeout
	_check(p._get_capsule_height() < 1.3, "no standing up into a ceiling")
	roof.queue_free()
	await create_timer(0.8).timeout
	_check(p._get_capsule_height() > 1.65 and absf(p.head.position.y - 1.7 * 0.92) < 0.05, "stands up once there is room")
	print("DONE fails=%d" % _fails)
	quit(_fails)
