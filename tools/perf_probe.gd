extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _measure(tag: String) -> void:
	for i in 60:
		await process_frame
	var t0 := Time.get_ticks_usec()
	var worst := 0
	var last := t0
	for i in 300:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
	var avg := float(Time.get_ticks_usec() - t0) / 300.0
	print("PERF %s avg_ms=%.2f worst_ms=%.2f draws=%d objs=%d prims=%d nodes=%d vmem=%dMB" % [tag, avg / 1000.0, worst / 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
func _run() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mode := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "direct"
	if mode == "direct":
		change_scene_to_file("res://scenes/Main.tscn")
		await _measure("direct")
	else:
		change_scene_to_file("res://scenes/MainMenu.tscn")
		for i in 30:
			await process_frame
		await _measure("menu")
		root.get_node("GameSession").call("start_story")
		for i in 20:
			await process_frame
		await _measure("loading")
		var n := 0
		while root.get_node("Loading").call("is_busy") and n < 4000:
			await process_frame
			n += 1
		await _measure("after_loading")
	quit()
